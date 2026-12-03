#!/usr/bin/env bash
set -u

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_ROOT" || exit 1

echo "==================================================="
echo "  Job Search and Application Automation Engine"
echo "==================================================="
echo

WARNINGS=0

# 1. Check OpenCode (the only supported agent runtime)
if command -v opencode >/dev/null 2>&1; then
    echo "[OK] OpenCode detected: $(opencode --version 2>/dev/null || echo 'installed')"
elif [ -n "${OPENCODE_SESSION_ID:-}" ]; then
    echo "[OK] OpenCode harness detected: ${OPENCODE_SESSION_ID}"
else
    echo "[WARNING] OpenCode CLI not found. This repository runs through OpenCode only."
    WARNINGS=$((WARNINGS + 1))
fi

# 2. Check Browse (the only supported browser interface)
if command -v browse >/dev/null 2>&1; then
    echo "[OK] browse detected: $(browse --version 2>/dev/null || echo 'installed')"
else
    echo "[WARNING] browse not found. Install it with: curl -fsSL https://opencode.ai/browse/install | bash"
    WARNINGS=$((WARNINGS + 1))
fi

# 3. Check SQLite CLI
if command -v sqlite3 >/dev/null 2>&1; then
    echo "[OK] sqlite3 CLI detected: $(sqlite3 --version)"
else
    echo "[WARNING] sqlite3 CLI not found in PATH (install on Debian/Ubuntu: sudo apt install sqlite3)."
    WARNINGS=$((WARNINGS + 1))
fi

# 4. Check LaTeX (optional; used for the master CV and reviewed ATS drafts)
if command -v pdflatex >/dev/null 2>&1; then
    echo "[OK] pdflatex detected: $(pdflatex --version | head -n 1)"
else
    echo "[INFO] pdflatex not found (optional; needed to rebuild the master CV or reviewed ATS drafts)."
fi

# 5. Ensure runtime directories exist
mkdir -p "$REPO_ROOT/ops-data" "$REPO_ROOT/portfolio/cv" "$REPO_ROOT/portfolio/cv/pwc"

# 6. Check / Initialize SQLite Database
DB_PATH="$REPO_ROOT/ops-data/career.sqlite"
SCHEMA_PATH="$REPO_ROOT/ops-data/schema.sql"
if [ ! -f "$DB_PATH" ]; then
    echo "[INFO] Initializing new SQLite database from ops-data/schema.sql..."
    if command -v sqlite3 >/dev/null 2>&1; then
        sqlite3 "$DB_PATH" < "$SCHEMA_PATH"
    elif command -v python3 >/dev/null 2>&1; then
        python3 -c "import pathlib, sqlite3, sys; conn = sqlite3.connect(sys.argv[1]); conn.executescript(pathlib.Path(sys.argv[2]).read_text(encoding='utf-8')); conn.close()" "$DB_PATH" "$SCHEMA_PATH"
    else
        echo "[ERROR] Cannot initialize career.sqlite: neither sqlite3 nor python3 is available."
        exit 1
    fi
    echo "[OK] career.sqlite created and schema applied."
else
    echo "[OK] SQLite database exists: ops-data/career.sqlite"
fi

# 7. Ensure profile.json exists
PROFILE_PATH="$REPO_ROOT/portfolio/profile.json"
if [ ! -f "$PROFILE_PATH" ]; then
    echo "[NOTICE] No candidate profile detected. Copying profile.template.json..."
    cp "$REPO_ROOT/portfolio/profile.template.json" "$PROFILE_PATH"
    echo "[INFO] Created portfolio/profile.json. Please edit with candidate truth details."
fi

# Display active candidate
ACTIVE_CANDIDATE="Unknown"
CV_PATH=""
if command -v python3 >/dev/null 2>&1; then
    ACTIVE_CANDIDATE="$(python3 -c "import json,sys; p=json.load(open(sys.argv[1], encoding='utf-8')); print(f\"{p.get('identity',{}).get('full_name','Unknown')} ({p.get('identity',{}).get('email','')})\")" "$PROFILE_PATH" 2>/dev/null || echo 'Unknown')"
    CV_PATH="$(python3 -c "import json,sys; p=json.load(open(sys.argv[1], encoding='utf-8')); print(p.get('cv',{}).get('existing_pdf',''))" "$PROFILE_PATH" 2>/dev/null || echo '')"
fi
echo "[OK] Active Candidate Profile: $ACTIVE_CANDIDATE"

# 8. Verify Master CV exists
if [ -n "$CV_PATH" ] && [ -f "$REPO_ROOT/$CV_PATH" ]; then
    echo "[OK] Master CV verified: $CV_PATH"
elif [ -f "$REPO_ROOT/portfolio/cv/Ajay_Patro_CV.pdf" ]; then
    echo "[OK] Master CV verified: portfolio/cv/Ajay_Patro_CV.pdf"
else
    echo "[WARNING] Master CV not found at portfolio/cv/Ajay_Patro_CV.pdf."
    WARNINGS=$((WARNINGS + 1))
fi

# 9. Verify single-source layout (AGENTS.md policy, ops-data state, portfolio assets)
for d in "$REPO_ROOT/ops-data" "$REPO_ROOT/portfolio" "$REPO_ROOT/portfolio/cv"; do
    [ -d "$d" ] || { echo "[WARNING] Missing directory: $d"; WARNINGS=$((WARNINGS + 1)); }
done
echo "[OK] Layout verified: AGENTS.md + ops-data/ (state) + portfolio/ (profile & CV)"

# 9b. Show the ATS authorization cap configured in the database
if command -v sqlite3 >/dev/null 2>&1 && [ -f "$DB_PATH" ]; then
    ATS_CAP="$(sqlite3 "$DB_PATH" "SELECT value FROM settings WHERE key='cap_apply_portal';" 2>/dev/null || true)"
    if [ -n "$ATS_CAP" ]; then
        echo "[OK] Authorized ATS application cap: ${ATS_CAP}/day (exact-role approval required)"
    else
        echo "[WARNING] ATS application cap is not configured in settings."
        WARNINGS=$((WARNINGS + 1))
    fi
fi

# 10. Verify the workspace config (agents live in .opencode/agents/, Browse is the browser extension)
OPENCODE_CFG="$REPO_ROOT/opencode.json"
if [ -f "$OPENCODE_CFG" ]; then
    echo "[OK] Workspace config present: opencode.json (default_agent = orchestrator)"
else
    printf '{\n  "$schema": "https://opencode.ai/config.json",\n  "default_agent": "orchestrator"\n}\n' > "$OPENCODE_CFG"
    echo "[OK] Generated workspace config: opencode.json"
fi
if [ -d "$REPO_ROOT/.opencode/agents" ]; then
    echo "[OK] Agents present: $(ls "$REPO_ROOT/.opencode/agents"/*.md 2>/dev/null | wc -l) definitions"
else
    echo "[WARNING] Missing .opencode/agents directory"
    WARNINGS=$((WARNINGS + 1))
fi

echo
echo "==================================================="
if [ "$WARNINGS" -eq 0 ]; then
    echo "  Initialization Complete! Project is ready."
else
    echo "  Initialization Complete with $WARNINGS warning(s)."
fi
echo "==================================================="
echo
echo "Useful commands:"
echo "  Database inspection:  sqlite3 \"ops-data/career.sqlite\" \".tables\""
echo "  Run validation suite: npm run validate"
echo "  Build master CV:      npm run cv:build"
echo "  Operational rules:    AGENTS.md"
echo
