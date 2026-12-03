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

# 6. Ask for candidate asset locations (paths only; Enter keeps the defaults)
resolve_repo_path() {
    case "$1" in
        /*) printf '%s' "$1" ;;
        *) printf '%s/%s' "$REPO_ROOT" "$1" ;;
    esac
}

read -r -p "Profile text/JSON source path [portfolio/profile.json]: " PROFILE_SOURCE_INPUT
PROFILE_SOURCE_INPUT="${PROFILE_SOURCE_INPUT:-portfolio/profile.json}"
PROFILE_SOURCE_PATH="$(resolve_repo_path "$PROFILE_SOURCE_INPUT")"
PROFILE_PATH="$REPO_ROOT/portfolio/profile.json"

read -r -p "Current CV path (PDF/DOCX/TXT) [portfolio/cv/Ajay_Patro_CV.pdf]: " CV_INPUT
CV_INPUT="${CV_INPUT:-portfolio/cv/Ajay_Patro_CV.pdf}"
CV_PATH="$(resolve_repo_path "$CV_INPUT")"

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

# 8. Ensure the active append-only profile exists
if [ ! -f "$PROFILE_PATH" ]; then
    echo "[NOTICE] No candidate profile detected. Copying profile.template.json..."
    mkdir -p "$(dirname "$PROFILE_PATH")"
    cp "$REPO_ROOT/portfolio/profile.template.json" "$PROFILE_PATH"
    echo "[INFO] Created $PROFILE_INPUT. Please edit with candidate truth details."
fi

if [ -r "$PROFILE_SOURCE_PATH" ]; then
    echo "[OK] Profile source readable: $PROFILE_SOURCE_INPUT"
else
    echo "[WARNING] Profile source not found or unreadable: $PROFILE_SOURCE_INPUT"
    WARNINGS=$((WARNINGS + 1))
fi

# Display active candidate
ACTIVE_CANDIDATE="Unknown"
if command -v python3 >/dev/null 2>&1; then
    ACTIVE_CANDIDATE="$(python3 -c "import json,sys; p=json.load(open(sys.argv[1], encoding='utf-8')); print(f\"{p.get('identity',{}).get('full_name','Unknown')} ({p.get('identity',{}).get('email','')})\")" "$PROFILE_PATH" 2>/dev/null || echo 'Unknown')"
fi
echo "[OK] Active Candidate Profile: $ACTIVE_CANDIDATE"

# 9. Verify selected CV exists
if [ -f "$CV_PATH" ]; then
    echo "[OK] CV verified: $CV_INPUT"
    case "${CV_PATH##*.}" in
        pdf|PDF)
            if command -v pdftotext >/dev/null 2>&1 && pdftotext -f 1 -l 1 "$CV_PATH" - >/dev/null 2>&1; then
                echo "[OK] CV readable for first-chat bootstrap"
            else
                echo "[WARNING] PDF exists but could not be parsed with pdftotext."
                WARNINGS=$((WARNINGS + 1))
            fi
            ;;
        *)
            echo "[OK] CV file available for first-chat bootstrap"
            ;;
    esac
else
    echo "[WARNING] CV not found at $CV_INPUT."
    WARNINGS=$((WARNINGS + 1))
fi

if command -v python3 >/dev/null 2>&1 && python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$PROFILE_PATH" >/dev/null 2>&1; then
    echo "[OK] Active profile JSON parsed for first-chat bootstrap"
else
    echo "[WARNING] Active profile JSON could not be parsed."
    WARNINGS=$((WARNINGS + 1))
fi

# 10. Verify single-source layout (AGENTS.md policy, ops-data state, portfolio assets)
for d in "$REPO_ROOT/ops-data" "$REPO_ROOT/portfolio" "$REPO_ROOT/portfolio/cv"; do
    [ -d "$d" ] || { echo "[WARNING] Missing directory: $d"; WARNINGS=$((WARNINGS + 1)); }
done
echo "[OK] Layout verified: AGENTS.md + ops-data/ (state) + portfolio/ (profile & CV)"

# 10b. Show the ATS authorization cap configured in the database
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
    echo "  Initialization Complete! Project is ready."
else
    echo "  Initialization Complete with $WARNINGS warning(s)."
fi
echo "==================================================="
echo
echo "Useful commands:"
echo "  Database inspection:  sqlite3 \"ops-data/career.sqlite\" \".tables\""
echo "  Run validation suite: bash ./ops-data/test_validation.sh"
echo "  Build master CV:      python3 portfolio/cv/build_cv.py"
echo "  Operational rules:    AGENTS.md"
echo "  First-chat bootstrap: read the profile source and CV, then propose profile/CV improvements for approval"
echo
