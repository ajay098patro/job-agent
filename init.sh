#!/usr/bin/env bash
# Environment check for the job-search workspace.
# This script never edits your profile or CV. Profile setup is an interview:
# run this once, then type `init` in OpenCode.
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

# 4. Check python3 (used for JSON handling and the CV builder)
if command -v python3 >/dev/null 2>&1; then
    echo "[OK] python3 detected: $(python3 --version 2>&1)"
else
    echo "[WARNING] python3 not found. The profile and CV builder need it."
    WARNINGS=$((WARNINGS + 1))
fi

# 5. Check LaTeX (optional; used to build the master CV)
if command -v pdflatex >/dev/null 2>&1; then
    echo "[OK] pdflatex detected: $(pdflatex --version | head -n 1)"
else
    echo "[INFO] pdflatex not found (optional; needed to build the master CV)."
fi

# 6. Ensure runtime directories exist
mkdir -p "$REPO_ROOT/ops-data" "$REPO_ROOT/portfolio/cv"

# 7. Check / Initialize SQLite Database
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

# 8. Report candidate asset state without modifying anything
PROFILE_PATH="$REPO_ROOT/portfolio/profile.json"
if [ -f "$PROFILE_PATH" ] && command -v python3 >/dev/null 2>&1; then
    ACTIVE_CANDIDATE="$(python3 -c "import json,sys; p=json.load(open(sys.argv[1], encoding='utf-8')); i=p.get('identity') or {}; print(i.get('full_name') or 'Incomplete profile')" "$PROFILE_PATH" 2>/dev/null || echo 'Unreadable profile')"
    echo "[OK] Candidate profile present: $ACTIVE_CANDIDATE"

    MASTER_PDF="$(python3 -c "import json,sys; p=json.load(open(sys.argv[1], encoding='utf-8')); c=p.get('cv') or {}; print(c.get('master_pdf') or c.get('existing_pdf') or '')" "$PROFILE_PATH" 2>/dev/null || echo '')"
    if [ -n "$MASTER_PDF" ] && { [ -f "$REPO_ROOT/$MASTER_PDF" ] || [ -f "$REPO_ROOT/portfolio/$MASTER_PDF" ]; }; then
        echo "[OK] Master CV present: $MASTER_PDF"
    else
        echo "[NOTICE] No master CV built yet. It is generated during init."
    fi
else
    echo "[NOTICE] No candidate profile yet. Type \`init\` in OpenCode to set one up."
fi

# 9. Verify single-source layout (AGENTS.md policy, ops-data state, portfolio assets)
for d in "$REPO_ROOT/ops-data" "$REPO_ROOT/portfolio" "$REPO_ROOT/portfolio/cv"; do
    [ -d "$d" ] || { echo "[WARNING] Missing directory: $d"; WARNINGS=$((WARNINGS + 1)); }
done
echo "[OK] Layout verified: AGENTS.md + ops-data/ (state) + portfolio/ (profile & CV)"

# 10. Show the ATS authorization cap configured in the database
if command -v sqlite3 >/dev/null 2>&1 && [ -f "$DB_PATH" ]; then
    ATS_CAP="$(sqlite3 "$DB_PATH" "SELECT value FROM settings WHERE key='cap_apply_portal';" 2>/dev/null || true)"
    if [ -n "$ATS_CAP" ]; then
        echo "[OK] Authorized ATS application cap: ${ATS_CAP}/day (exact-role approval required)"
    else
        echo "[WARNING] ATS application cap is not configured in settings."
        WARNINGS=$((WARNINGS + 1))
    fi
fi

# 11. Verify the workspace config (agents live in .opencode/agents/, Browse is the browser extension)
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
    echo "  Environment ready."
else
    echo "  Environment ready with $WARNINGS warning(s)."
fi
echo "==================================================="
echo
echo "Next step:"
echo "  Type \`init\` in OpenCode. The agent asks a short set of questions,"
echo "  then writes portfolio/profile.json and builds your master CV."
echo
echo "Useful commands:"
echo "  Database inspection:  sqlite3 \"ops-data/career.sqlite\" \".tables\""
echo "  Run validation suite: bash ./ops-data/test_validation.sh"
echo "  Build master CV:      python3 portfolio/cv/build_cv.py"
echo "  Operational rules:    AGENTS.md"
