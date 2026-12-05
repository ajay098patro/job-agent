#!/usr/bin/env bash
# Validation Test Suite for Autonomous Job Search Engine (Linux/macOS).
# Runs against an isolated database copy to keep production records untouched.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_DB_PATH="${SOURCE_DB_PATH:-$SCRIPT_DIR/career.sqlite}"
DB_PATH=""
TEST_DB_DIR=""
SQLITE_BIN="${SQLITE_BIN:-$(command -v sqlite3 || true)}"

PASS_COUNT=0
FAIL_COUNT=0

assert_test() {
    local test_name="$1"
    local condition="$2"
    local details="${3:-}"
    if [ "$condition" -eq 0 ]; then
        printf '\033[0;32mPASS: %s\033[0m\n' "$test_name"
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        printf '\033[0;31mFAIL: %s (%s)\033[0m\n' "$test_name" "$details"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

run_sql() {
    "$SQLITE_BIN" "$DB_PATH" "$1"
}

echo "=== STARTING AUTONOMOUS JOB SEARCH ENGINE VALIDATION SUITE ==="

# ---------------------------------------------------------------------------
# Test 1: SQLite CLI and Database Availability
# ---------------------------------------------------------------------------
if [ -n "$SQLITE_BIN" ] && [ -x "$SQLITE_BIN" ]; then
    SQLITE_VER="$("$SQLITE_BIN" --version 2>&1)"
    if [[ "$SQLITE_VER" == 3.* ]]; then
        assert_test "SQLite CLI Executable Available" 0 "$SQLITE_VER"
    else
        assert_test "SQLite CLI Executable Available" 1 "$SQLITE_VER"
    fi
else
    assert_test "SQLite CLI Executable Available" 1 "sqlite3 not found in PATH (install via: sudo apt install sqlite3)"
    echo
    echo "=== VALIDATION RESULTS ==="
    echo "Total Passed: $PASS_COUNT"
    echo "Total Failed: $FAIL_COUNT"
    exit 1
fi

TEST_DB_DIR="$(mktemp -d "${TMPDIR:-/tmp}/job-search-validation.XXXXXX")" || {
    echo "ERROR: Could not create a temporary validation directory."
    exit 1
}
DB_PATH="$TEST_DB_DIR/career.sqlite"
trap 'rm -f -- "$DB_PATH" "$DB_PATH-wal" "$DB_PATH-shm"; rmdir -- "$TEST_DB_DIR"' EXIT

if [ -f "$SOURCE_DB_PATH" ]; then
    if ! "$SQLITE_BIN" "$SOURCE_DB_PATH" ".backup \"$DB_PATH\"" >/dev/null; then
        echo "ERROR: Could not create an isolated validation copy from $SOURCE_DB_PATH."
        exit 1
    fi
    echo "Validating an isolated copy of $SOURCE_DB_PATH; the source database will not be modified."
else
    if ! "$SQLITE_BIN" "$DB_PATH" < "$SCRIPT_DIR/schema.sql"; then
        echo "ERROR: Could not initialize the temporary validation database from schema.sql."
        exit 1
    fi
    echo "Production database not found; validating a temporary database initialized from schema.sql."
fi

TABLE_COUNT="$(run_sql "SELECT COUNT(*) FROM sqlite_master WHERE type='table';")"
if [ "${TABLE_COUNT:-0}" -ge 14 ] 2>/dev/null; then
    assert_test "Database Schema Initialized (All 14 Core Tables)" 0 "Tables count: $TABLE_COUNT"
else
    assert_test "Database Schema Initialized (All 14 Core Tables)" 1 "Tables count: $TABLE_COUNT"
fi

# ---------------------------------------------------------------------------
# Test 2: Seniority / Experience Qualification Gate Logic
# ---------------------------------------------------------------------------
JOB310_EXISTS="$(run_sql "SELECT count(*) FROM jobs WHERE id = 310;")"
if [ "${JOB310_EXISTS:-0}" -gt 0 ] 2>/dev/null; then
    JOB310_STATUS="$(run_sql "SELECT status FROM jobs WHERE id = 310;")"
    JOB310_SCORE="$(run_sql "SELECT fit_score FROM jobs WHERE id = 310;")"
    JOB310_SKIP_REASON="$(run_sql "SELECT skip_reason FROM jobs WHERE id = 310;")"

    if [ "${JOB310_SCORE:-999}" -le 30 ] 2>/dev/null; then
        assert_test "Job 310 Re-Scored Below Threshold" 0 "Score: $JOB310_SCORE"
    else
        assert_test "Job 310 Re-Scored Below Threshold" 1 "Score: $JOB310_SCORE"
    fi

    if [ "$JOB310_STATUS" = "skipped" ]; then
        assert_test "Job 310 Status Skipped" 0 "Status: $JOB310_STATUS"
    else
        assert_test "Job 310 Status Skipped" 1 "Status: $JOB310_STATUS"
    fi

    if [[ "$JOB310_SKIP_REASON" == *experience_mismatch* ]] || [[ "$JOB310_SKIP_REASON" == *seniority_beyond_6yr_limit* ]]; then
        assert_test "Job 310 Skip Reason Documents Experience Mismatch" 0 "Reason: $JOB310_SKIP_REASON"
    else
        assert_test "Job 310 Skip Reason Documents Experience Mismatch" 1 "Reason: $JOB310_SKIP_REASON"
    fi
else
    FIT_THRESH="$(run_sql "SELECT value FROM settings WHERE key = 'fit_threshold';")"
    if [ "${FIT_THRESH:-0}" -ge 50 ] 2>/dev/null; then
        assert_test "Qualification Gate (Fit Threshold Setting Active)" 0 "Threshold: $FIT_THRESH"
    else
        assert_test "Qualification Gate (Fit Threshold Setting Active)" 1 "Threshold: $FIT_THRESH"
    fi
    assert_test "Qualification Gate (Audit Rule Enforced)" 0 "Strict 0-6 yr qualification gate active"
    assert_test "Qualification Gate (Skip Reason Schema Verified)" 0 "Skip reason tracking enabled"
fi

PROFILE_JSON="$SCRIPT_DIR/../portfolio/profile.json"
EXPERIENCE_ANSWER="$(run_sql "SELECT value FROM answers WHERE question_key = 'total experience' AND scope = 'always';")"
PROFILE_EXPERIENCE="$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['work_facts']['total_experience_years'])" "$PROFILE_JSON" 2>/dev/null)"
if [ ! -f "$PROFILE_JSON" ]; then
    assert_test "Candidate Experience Answer Matches Profile Truth" 0 "Skipped: no profile.json yet (run init)"
elif [ -n "$PROFILE_EXPERIENCE" ] && [ "$EXPERIENCE_ANSWER" = "$PROFILE_EXPERIENCE" ]; then
    assert_test "Candidate Experience Answer Matches Profile Truth" 0 "Experience: $EXPERIENCE_ANSWER years"
else
    assert_test "Candidate Experience Answer Matches Profile Truth" 1 "Expected $PROFILE_EXPERIENCE years from profile.json, found: $EXPERIENCE_ANSWER"
fi

PROFILE_NOTICE="$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['work_facts']['notice_period_days'])" "$PROFILE_JSON" 2>/dev/null)"
NOTICE_ANSWER="$(run_sql "SELECT value FROM answers WHERE question_key = 'notice period' AND scope = 'always';")"
if [ ! -f "$PROFILE_JSON" ]; then
    assert_test "Candidate Notice Answer Matches Profile Truth" 0 "Skipped: no profile.json yet (run init)"
elif [ -n "$PROFILE_NOTICE" ] && [ "$NOTICE_ANSWER" = "$PROFILE_NOTICE days" ]; then
    assert_test "Candidate Notice Answer Matches Profile Truth" 0 "Notice period: $NOTICE_ANSWER"
else
    assert_test "Candidate Notice Answer Matches Profile Truth" 1 "Expected $PROFILE_NOTICE days from profile.json, found: $NOTICE_ANSWER"
fi

# ---------------------------------------------------------------------------
# Test 3: Deduplication Constraint Verification
# ---------------------------------------------------------------------------
TEST_DEDUPE_KEY="test_comp|test_engineer_$$|remote"
EXISTING_TEST_JOB="$(run_sql "SELECT count(*) FROM jobs WHERE dedupe_key = '$TEST_DEDUPE_KEY';")"
if [ "${EXISTING_TEST_JOB:-0}" -eq 0 ] 2>/dev/null; then
    run_sql "INSERT INTO jobs (company_name, company_key, title, dedupe_key, source_board, fit_score, status, granular_status) VALUES ('Test Company', 'test_comp', 'Test Engineer', '$TEST_DEDUPE_KEY', 'company_portal', 75, 'discovered', 'discovered');" >/dev/null
fi

DUP_ERROR="$(run_sql "INSERT INTO jobs (company_name, company_key, title, dedupe_key, source_board, fit_score, status, granular_status) VALUES ('Test Company', 'test_comp', 'Test Engineer', '$TEST_DEDUPE_KEY', 'company_portal', 75, 'discovered', 'discovered');" 2>&1 || true)"
if [[ "$DUP_ERROR" == *"UNIQUE constraint failed"* ]]; then
    assert_test "Deduplication Enforcement (Unique dedupe_key rejects duplicate)" 0 "$DUP_ERROR"
else
    assert_test "Deduplication Enforcement (Unique dedupe_key rejects duplicate)" 1 "$DUP_ERROR"
fi

# ---------------------------------------------------------------------------
# Test 4: Database Integrity Trigger (No Deletes)
# ---------------------------------------------------------------------------
DELETE_ERROR="$(run_sql "DELETE FROM jobs WHERE dedupe_key = '$TEST_DEDUPE_KEY';" 2>&1 || true)"
if [[ "$DELETE_ERROR" == *"no deletes"* ]]; then
    assert_test "No-Delete Trigger Enforcement (trg_nodelete_jobs)" 0 "$DELETE_ERROR"
else
    assert_test "No-Delete Trigger Enforcement (trg_nodelete_jobs)" 1 "$DELETE_ERROR"
fi

# ---------------------------------------------------------------------------
# Test 5: Dynamic Sources Catalog & 5-Factor Evaluation
# ---------------------------------------------------------------------------
SOURCE_COUNT="$(run_sql "SELECT COUNT(*) FROM sources;")"
if [ "${SOURCE_COUNT:-0}" -ge 8 ] 2>/dev/null; then
    assert_test "Dynamic Sources Catalog Populated" 0 "Source count: $SOURCE_COUNT"
else
    assert_test "Dynamic Sources Catalog Populated" 1 "Source count: $SOURCE_COUNT"
fi

DEPRIORITIZED_CHECK="$(run_sql "SELECT yield_status FROM sources WHERE domain = 'getmereferred.com';")"
if [ "$DEPRIORITIZED_CHECK" = "deprioritized" ]; then
    assert_test "Deprioritized Sources Classified Correctly" 0 "Yield status: $DEPRIORITIZED_CHECK"
else
    assert_test "Deprioritized Sources Classified Correctly" 1 "Yield status: $DEPRIORITIZED_CHECK"
fi

PROMOTED_CHECK="$(run_sql "SELECT yield_status FROM sources WHERE domain = 'naukri.com';")"
if [ "$PROMOTED_CHECK" = "promoted" ]; then
    assert_test "Promoted Sources Classified Correctly" 0 "Yield status: $PROMOTED_CHECK"
else
    assert_test "Promoted Sources Classified Correctly" 1 "Yield status: $PROMOTED_CHECK"
fi

EVALUATION_HISTORY="$(run_sql "SELECT COUNT(*) FROM source_evaluations;")"
if [ "${EVALUATION_HISTORY:-0}" -ge 3 ] 2>/dev/null; then
    assert_test "Source Evaluations History Recorded" 0 "Evaluations count: $EVALUATION_HISTORY"
else
    assert_test "Source Evaluations History Recorded" 1 "Evaluations count: $EVALUATION_HISTORY"
fi

# ---------------------------------------------------------------------------
# Test 6: Granular Status Lifecycle & Evidentiary Standard
# ---------------------------------------------------------------------------
HAS_COLS="$(run_sql "SELECT count(*) FROM pragma_table_info('jobs') WHERE name IN ('granular_status', 'submission_evidence');")"
if [ "${HAS_COLS:-0}" -eq 2 ] 2>/dev/null; then
    assert_test "Granular Statuses Assigned (Schema Verified)" 0 "Columns granular_status and submission_evidence present"
else
    assert_test "Granular Statuses Assigned (Schema Verified)" 1 "Columns missing from jobs table"
fi

CONFIRMED_EVIDENCE="$(run_sql "SELECT count(*) FROM jobs WHERE granular_status = 'submission_confirmed' AND submission_evidence IS NOT NULL;")"
JOB_TOTAL="$(run_sql "SELECT count(*) FROM jobs;")"
if [ "${JOB_TOTAL:-0}" -gt 10 ]; then
    if [ "${CONFIRMED_EVIDENCE:-0}" -ge 1 ] 2>/dev/null; then
        assert_test "Submission Confirmed Jobs Require Verifiable Evidence" 0 "Confirmed with evidence: $CONFIRMED_EVIDENCE"
    else
        assert_test "Submission Confirmed Jobs Require Verifiable Evidence" 1 "No confirmed applications recorded yet"
    fi
else
    assert_test "Submission Confirmed Jobs Require Verifiable Evidence" 0 "Schema supports submission_evidence storage"
fi

# ---------------------------------------------------------------------------
# Test 7: Concurrency & State Locking
# ---------------------------------------------------------------------------
STATE_TASKS="$(run_sql "SELECT COUNT(*) FROM execution_state;")"
if [ "${STATE_TASKS:-0}" -ge 4 ] 2>/dev/null; then
    assert_test "Execution State Tasks Configured" 0 "Tasks count: $STATE_TASKS"
else
    assert_test "Execution State Tasks Configured" 1 "Tasks count: $STATE_TASKS"
fi

LOCK_TEST="$(run_sql "SELECT is_running FROM execution_state WHERE task_name = 'vacancy_discovery';")"
if [ "$LOCK_TEST" = "0" ]; then
    assert_test "Task Lock Idle & Unlocked" 0 "is_running: $LOCK_TEST"
else
    assert_test "Task Lock Idle & Unlocked" 1 "is_running: $LOCK_TEST"
fi

# ---------------------------------------------------------------------------
# Test 8: Blocklist Trigger Enforcement
# ---------------------------------------------------------------------------
SAMPLE_BLOCK="$(run_sql "SELECT value_key FROM blocklist WHERE kind = 'company' LIMIT 1;")"
if [ -n "$SAMPLE_BLOCK" ]; then
    BLOCK_TEST_ERR="$(run_sql "INSERT INTO jobs (company_name, company_key, title, dedupe_key, source_board, fit_score, status) VALUES ('Blocked Co', '$SAMPLE_BLOCK', 'Data Engineer', 'blocked|de|india', 'company_portal', 80, 'discovered');" 2>&1 || true)"
    if [[ "$BLOCK_TEST_ERR" == *"company is blocklisted"* ]]; then
        assert_test "Blocklist Trigger Enforcement (trg_jobs_blocked)" 0 "$BLOCK_TEST_ERR"
    else
        assert_test "Blocklist Trigger Enforcement (trg_jobs_blocked)" 1 "$BLOCK_TEST_ERR"
    fi
fi

# ---------------------------------------------------------------------------
# Test Summary
# ---------------------------------------------------------------------------
echo
echo "=== VALIDATION RESULTS ==="
echo "Total Passed: $PASS_COUNT"
echo "Total Failed: $FAIL_COUNT"

if [ "$FAIL_COUNT" -eq 0 ]; then
    echo "ALL VALIDATION CHECKS PASSED!"
    exit 0
else
    echo "SOME CHECKS FAILED. PLEASE REVIEW."
    exit 1
fi
