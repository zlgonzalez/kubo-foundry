#!/usr/bin/env bash
set -euo pipefail

MODE="diff"
TARGET_BRANCH="main"
SCOPE_PATH=""

usage() {
  cat <<'EOF'
Usage: run_review.sh [TARGET_BRANCH] [--full] [--scope <path>]

Options:
  TARGET_BRANCH   Base branch for diff mode (default: main)
  --full          Audit the entire codebase instead of git diff TARGET_BRANCH...HEAD
  --scope <path>  Limit --full audit to a specific directory or package path
  -h, --help      Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --full)
      MODE="full"
      shift
      ;;
    --scope)
      if [ "$#" -lt 2 ]; then
        echo "Error: --scope requires a path argument" >&2
        exit 1
      fi
      MODE="full"
      SCOPE_PATH="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "Error: Unknown option '$1'" >&2
      usage >&2
      exit 1
      ;;
    *)
      TARGET_BRANCH="$1"
      shift
      ;;
  esac
done

# Validate user-supplied inputs to prevent option/prompt injection
if [[ "$TARGET_BRANCH" == -* ]] || [[ ! "$TARGET_BRANCH" =~ ^[A-Za-z0-9._/-]+$ ]]; then
  echo "Error: Invalid TARGET_BRANCH '$TARGET_BRANCH' (must match ^[A-Za-z0-9._/-]+$ and not start with '-')" >&2
  exit 1
fi
if [ -n "$SCOPE_PATH" ]; then
  if [[ "$SCOPE_PATH" == -* ]] || [[ "$SCOPE_PATH" == *".."* ]] || [[ ! "$SCOPE_PATH" =~ ^[A-Za-z0-9._/-]+$ ]]; then
    echo "Error: Invalid --scope path '$SCOPE_PATH'" >&2
    exit 1
  fi
fi

TIMESTAMP="$(date +%s)"
BASE_REPORT_DIR=".review-reports"
REPORT_DIR="${BASE_REPORT_DIR}/run-${TIMESTAMP}"

touch .gitignore
grep -qxF '.review-reports/' .gitignore || echo '.review-reports/' >> .gitignore

mkdir -p "$REPORT_DIR"

if [ "$MODE" = "full" ]; then
  if [ -n "$SCOPE_PATH" ]; then
    REVIEW_LABEL="Full Codebase: ${SCOPE_PATH}"
    TARGET_DESC="the entire codebase under '${SCOPE_PATH}' (all source files, not just a git diff)"
  else
    REVIEW_LABEL="Full Codebase"
    TARGET_DESC="the entire codebase (all source files in the repository, not just a git diff)"
  fi
  BLAST_PROMPT="You are the Blast-Radius Cartographer. Query the codegraph MCP server across ${TARGET_DESC} to map core exported interfaces, shared packages, high-fan-in symbols, and cross-package coupling or implicit interface contract risks. Write your structured markdown report directly to ${REPORT_DIR}/2-blast.md."
  echo "==> Starting parallel multi-persona code review (${REVIEW_LABEL})"
else
  REVIEW_LABEL="${TARGET_BRANCH}...HEAD"
  TARGET_DESC="git diff ${TARGET_BRANCH}...HEAD"
  BLAST_PROMPT="You are the Blast-Radius Cartographer. Query the codegraph MCP server to inspect all symbols modified in git diff ${TARGET_BRANCH}...HEAD. Map all inbound callers and interface implementations across unedited files in the repository. Write your structured markdown report directly to ${REPORT_DIR}/2-blast.md."
  echo "==> Starting parallel multi-persona code review against branch: ${TARGET_BRANCH}"
fi

# 1. Spec & Intent Conformance Reviewer
agy --mode auto -p \
  "You are the Spec & Intent Conformance Reviewer. Audit ${TARGET_DESC} against specs/ and AGENTS.md. Verify acceptance criteria alignment, flag scope creep or spec drift, and check architectural boundary violations. Write your structured markdown report directly to ${REPORT_DIR}/1-spec.md." &
PID_SPEC=$!

# 2. Blast-Radius Cartographer
agy --mode auto -p \
  "${BLAST_PROMPT}" &
PID_BLAST=$!

# 3. Adversarial Systems Auditor
agy --mode auto -p \
  "You are the Adversarial Systems Auditor. Inspect ${TARGET_DESC} for concurrency bugs, data races, goroutine/resource leaks, unclosed context cancellations, and missing transaction rollbacks. Execute active tests or linters to verify. Write your structured markdown report directly to ${REPORT_DIR}/3-systems.md." &
PID_SYS=$!

# 4. Security & DBA Reviewer
agy --mode auto -p \
  "You are the Security & DBA Reviewer. Inspect ${TARGET_DESC} for SQL/command injection vectors, authentication middleware bypasses, Broken Object-Level Authorization (BOLA), IDOR risks, and unindexed database queries. Audit secret hygiene: flag static shared secrets, plaintext .env storage, lack of secret rotation mechanisms, and recommend short-lived tokens or KMS/Vault integration for production readiness. Write your structured markdown report directly to ${REPORT_DIR}/4-security.md." &
PID_SEC=$!

echo "==> Background review sessions active (PIDs: $PID_SPEC, $PID_BLAST, $PID_SYS, $PID_SEC). Awaiting completion..."
wait "$PID_SPEC" "$PID_BLAST" "$PID_SYS" "$PID_SEC"
echo "==> All review passes completed."

# Synthesis Phase
cat "${REPORT_DIR}/1-spec.md" \
    "${REPORT_DIR}/2-blast.md" \
    "${REPORT_DIR}/3-systems.md" \
    "${REPORT_DIR}/4-security.md" > "${REPORT_DIR}/combined-raw.md"

echo "==> Synthesizing reports into ${REPORT_DIR}/FINAL_REVIEW.md..."

agy --mode auto -p \
  "Read ${REPORT_DIR}/combined-raw.md and compile an executive summary in ${REPORT_DIR}/FINAL_REVIEW.md using the following structure:

## Code Review Synthesis (${REVIEW_LABEL})

### 1. Critical Blockers (MUST FIX before merge)
- Cite exact file and line numbers.
- Explain the failure mode in 1-2 sentences.
- Provide the suggested code patch or command to fix it.

### 2. Blast Radius & Cross-File Contract Risks
- List unedited callers, high-fan-in symbols, and downstream dependencies affected by interfaces or changes.
- Mark any implicit interface breaches or coupling risks with severity and proposed fix.

### 3. Systems Concurrency, DB & Security Findings
- Combine findings from concurrency, security, and DBA review personas.
- Use bullet points for each distinct issue, including file references and suggested patches.

### 4. Overall Assessment
- Provide a GO/NO-GO verdict with rationale."

cp "${REPORT_DIR}/FINAL_REVIEW.md" "${BASE_REPORT_DIR}/FINAL_REVIEW.md"
echo "==> Review complete. Final output generated at ${REPORT_DIR}/FINAL_REVIEW.md (also copied to ${BASE_REPORT_DIR}/FINAL_REVIEW.md)"
