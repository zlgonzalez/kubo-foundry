---
name: agy-parallel-review
description: Orchestrates parallel multi-persona code reviews across isolated agy CLI sessions and consolidates their findings into a unified report. Supports both branch-diff reviews (default) and full-codebase or path-scoped audits (--full, --scope) across spec conformance, CodeGraph blast radius, systems concurrency, and security.
license: MIT
compatibility: Requires bash, git, agy (Antigravity CLI), and an active codegraph MCP server.
allowed-tools: "Bash(bash:*), Bash(chmod:*), Bash(git:*), Bash(agy:*), Read, Write"
metadata:
  author: engineering
  version: "1.2.0"
---

# Parallel Multi-Persona Code Review (`agy-parallel-review`)

Execute a parallelized, four-persona code review using isolated `agy` CLI sessions, followed by a fifth consolidation pass that deduplicates findings and generates actionable remediation patches.

## Review Modes

- **Branch Diff Mode (default):** Reviews committed changes in `git diff <TARGET_BRANCH>...HEAD` (defaults `TARGET_BRANCH` to `main`).
- **Full-Codebase Mode (`--full`):** Reviews the entire repository instead of a git diff. Optionally narrow the audit to a subdirectory or package with `--scope <path>` (e.g., `--full --scope ./internal`).

## The 4 Review Personas

1. **Spec & Intent Conformance Reviewer (`1-spec.md`)**
   - Audits the diff (or full codebase in `--full` mode) against `specs/` and `AGENTS.md` for requirement alignment, architectural boundary leaks, and scope creep/drift.
2. **Blast-Radius Cartographer (`2-blast.md`)**
   - In diff mode, queries the `codegraph` MCP server for all modified symbols to verify unedited callers and implicit interface implementations across the repository.
   - In `--full` mode, queries `codegraph` across the codebase (or `--scope`) to map core exported interfaces, shared packages, high-fan-in symbols, and cross-package contract risks.
3. **Adversarial Systems Auditor (`3-systems.md`)**
   - Audits concurrency safety, goroutine/resource leaks, context cancellation, and transaction rollbacks, executing `go test -race ./...` and active linters.
4. **Security & DBA Reviewer (`4-security.md`)**
   - Audits input validation, auth middleware boundaries, BOLA/IDOR risks, transaction rollbacks, query indexing, and secret hygiene.

---

## Quick Run via Helper Script

Use [scripts/run_review.sh](scripts/run_review.sh) from the repository root:

```bash
# Default: diff against main
bash <skill-dir>/scripts/run_review.sh

# Diff against a specific base branch
bash <skill-dir>/scripts/run_review.sh develop

# Full-codebase audit
bash <skill-dir>/scripts/run_review.sh --full

# Full audit scoped to a specific path/package
bash <skill-dir>/scripts/run_review.sh --full --scope ./internal
```

---

## Step-by-Step Execution Instructions

### Step 1: Resolve Mode, Scope, and Workspace Hygiene
Determine whether to run in diff mode (default) or full-codebase mode (`--full`, with optional `--scope <path>`), and ensure `.review-reports/` is listed in `.gitignore`:

```bash
MODE="diff"
TARGET_BRANCH="main"
SCOPE_PATH=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --full)
      MODE="full"
      shift
      ;;
    --scope)
      MODE="full"
      SCOPE_PATH="${2:?--scope requires a path argument}"
      shift 2
      ;;
    *)
      TARGET_BRANCH="$1"
      shift
      ;;
  esac
done

touch .gitignore
grep -qxF '.review-reports/' .gitignore || echo '.review-reports/' >> .gitignore

# Validate user-supplied inputs before interpolating into git or prompts
if [[ "$TARGET_BRANCH" == -* ]] || [[ ! "$TARGET_BRANCH" =~ ^[A-Za-z0-9._/-]+$ ]]; then
  echo "Error: Invalid TARGET_BRANCH '$TARGET_BRANCH'" >&2; exit 1
fi
if [ -n "$SCOPE_PATH" ] && { [[ "$SCOPE_PATH" == -* ]] || [[ "$SCOPE_PATH" == *".."* ]] || [[ ! "$SCOPE_PATH" =~ ^[A-Za-z0-9._/-]+$ ]]; }; then
  echo "Error: Invalid --scope path '$SCOPE_PATH'" >&2; exit 1
fi
```

### Step 2: Spawn Parallel Review Sessions
Launch four `agy --mode auto -p` commands in the background into an isolated timestamped report directory, and wait for all four to complete.

```bash
TIMESTAMP="$(date +%s)"
REPORT_DIR=".review-reports/run-${TIMESTAMP}"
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
else
  REVIEW_LABEL="${TARGET_BRANCH}...HEAD"
  TARGET_DESC="git diff ${TARGET_BRANCH}...HEAD"
  BLAST_PROMPT="You are the Blast-Radius Cartographer. Query the codegraph MCP server for all symbols modified in git diff ${TARGET_BRANCH}...HEAD. Map all inbound callers and interface implementations across unedited files in the repository. Write your structured markdown report directly to ${REPORT_DIR}/2-blast.md."
fi

# 1. Spec & Intent Review
agy --mode auto -p \
  "You are the Spec & Intent Conformance Reviewer. Audit ${TARGET_DESC} against specs/ and AGENTS.md. Verify acceptance criteria alignment, flag scope creep or spec drift, and check architectural boundary violations. Write your structured markdown report directly to ${REPORT_DIR}/1-spec.md." &
PID_SPEC=$!

# 2. Blast-Radius Review
agy --mode auto -p \
  "${BLAST_PROMPT}" &
PID_BLAST=$!

# 3. Systems & Concurrency Review
agy --mode auto -p \
  "You are the Adversarial Systems Auditor. Inspect ${TARGET_DESC} for concurrency bugs, data races, goroutine/resource leaks, unclosed context cancellations, and missing transaction rollbacks. You may execute active tests or linters. Write your structured markdown report directly to ${REPORT_DIR}/3-systems.md." &
PID_SYS=$!

# 4. Security Review
agy --mode auto -p \
  "You are the Security & DBA Reviewer. Inspect ${TARGET_DESC} for SQL/command injection vectors, authentication middleware bypasses, Broken Object-Level Authorization (BOLA), IDOR risks, and unindexed database queries. Audit secret hygiene: flag static shared secrets, plaintext .env storage, lack of secret rotation mechanisms, and recommend short-lived tokens or KMS/Vault integration for production readiness. Write your structured markdown report directly to ${REPORT_DIR}/4-security.md." &
PID_SEC=$!

echo "==> Background review sessions active (PIDs: $PID_SPEC, $PID_BLAST, $PID_SYS, $PID_SEC). Awaiting completion..."
wait "$PID_SPEC" "$PID_BLAST" "$PID_SYS" "$PID_SEC"
echo "==> All review passes completed."
```

### Step 3: Synthesize and Deduplicate
Concatenate the raw reports and execute a final `agy --mode auto -p` session that synthesizes findings, removes duplicate issues, and generates a single, actionable `FINAL_REVIEW.md` with suggested patches.

```bash
# Read reports in stable order
cat "${REPORT_DIR}/1-spec.md" \
    "${REPORT_DIR}/2-blast.md" \
    "${REPORT_DIR}/3-systems.md" \
    "${REPORT_DIR}/4-security.md" > "${REPORT_DIR}/combined-raw.md"

# Generate synthesis with deduplication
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

echo "==> Review complete. Final output generated at ${REPORT_DIR}/FINAL_REVIEW.md"
```
