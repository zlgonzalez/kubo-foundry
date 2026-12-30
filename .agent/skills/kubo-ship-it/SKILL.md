---
name: kubo-ship-it
description: End-to-end multi-repository shipping workflow for a project. For every repository in the project, mirrors and runs the GitHub Actions workflow verification tests locally, runs speckit-canonical-sync to update .specify/memory/blueprint.md and specs/000-product-baseline/spec.md while archiving all other specs to specs/_legacy/, creates PRs once local checks pass, monitors and fixes GitHub workflow runs until all repositories pass, and finally merges all PRs and syncs local main (git checkout main && git pull origin main). Use when ready to ship, verify, PR, monitor CI, and merge changes across one or more repositories in a project.
compatibility: Requires git, GitHub CLI (gh) authenticated to GitHub, and local toolchains needed to run each repository's GitHub workflow verification steps.
---

# Kubo Ship It (`kubo-ship-it`)

Ship verified, spec-synchronized changes safely across **all repositories within the project**:

1. Run each repository's GitHub Actions verification checks locally.
2. Run `speckit-canonical-sync` so `.specify/memory/blueprint.md` and `specs/000-product-baseline/spec.md` reflect the full source of truth, and move every other spec directory/file under `specs/` into `specs/_legacy/`.
3. Once local verification and canonical sync pass, create a Pull Request for each in-scope repository.
4. Monitor all GitHub workflows across all PRs and fix any failures until every repository passes CI.
5. **All-repos barrier:** Only after **every** repository passes its GitHub workflow checks, merge all PRs and sync every local repository to `main` (`git checkout main && git pull origin main`).

---

## Hard Rules (NON-NEGOTIABLE)

1. **All-repos merge barrier:** Never merge *any* PR while another in-scope repository still has pending or failing GitHub workflow checks. Merge only once **all** repositories pass CI.
2. **Never bypass CI or weaken tests:** Do not use `--admin` to force-merge past failing checks, do not disable/delete GitHub workflow jobs, and do not skip failing tests to force green status.
3. **Never push directly to `main`:** All changes must go through a feature branch and Pull Request targeting `main`.
4. **Canonical spec cleanliness:** After Phase 2, `specs/` in every Spec Kit repository MUST contain **only** `000-product-baseline/` and `_legacy/` (when archived specs exist) — no other spec directories or loose spec files outside `000-product-baseline/`.
5. **Escalate external blockers cleanly:** If a repository is blocked by missing external secrets, GitHub outages, or branch protection rules requiring human review approval, stop before merging and report the exact blocker.

---

## Phase 0: Pre-Flight & Repository Discovery

### 0.1 Verify Tooling & Auth

Confirm `git` and `gh` are available and authenticated:

```bash
git --version
gh auth status
```

If `gh` is missing or unauthenticated, stop and instruct the user to authenticate (`gh auth login`) before continuing.

### 0.2 Discover All Repositories in the Project

Find every Git repository belonging to the project (the workspace root itself if it is a git repo, plus any nested/sibling git repositories or submodules under the project root, excluding build/dependency directories like `node_modules`, `.venv`, `vendor`, `target`, `dist`, `build`):

```bash
find . -maxdepth 3 \( -name node_modules -o -name .venv -o -name vendor -o -name target -o -name dist -o -name build \) -prune \
  -o \( -name .git -a \( -type d -o -type f \) \) -print
```

For each discovered repository, record an inventory entry:
- **Repo path** and **origin remote** (`git remote get-url origin`)
- **Current branch** (`git branch --show-current`)
- **Working tree state** (`git status --porcelain`)
- **Unmerged commits ahead of `origin/main`** (after `git fetch origin main`: `git rev-list --count origin/main..HEAD`)
- **Scope classification:**
  - **In-scope (to ship):** Has uncommitted changes, untracked files, or commits ahead of `origin/main` on a feature branch (or an existing open PR for the current branch).
  - **Clean / unchanged:** Already clean on `main` with `0` commits ahead of `origin/main` and no open PR for the branch — mark `Skipped (no changes)` in Phases 1–4, and still verify `git checkout main && git pull origin main` in Phase 5.
- **Branch safety:** If an in-scope repository has uncommitted changes directly on `main`, create a descriptive feature branch (`git checkout -b <branch-name>`) before proceeding.

---

## Phase 1: Run GitHub Workflow Verification Tests Locally (Per In-Scope Repo)

For each in-scope repository:

### 1.1 Parse `.github/workflows/`

Inspect all workflow files under `.github/workflows/*.yml` and `.github/workflows/*.yaml` (plus any local composite actions in `.github/actions/`):
- Identify every verification job triggered on `pull_request` or `push` to `main` (linting, formatting, type-checking, build/compile, unit tests, integration tests, race/security/vet checks, spec/schema validation).
- Exclude deploy-only, publish/release-only, or scheduled-only workflows unless the user explicitly asked to run them.
- Extract the exact `run:` commands, `working-directory`, non-secret `env:` variables, and relevant matrix combinations.

### 1.2 Execute Verification Commands Locally

Run the extracted verification commands locally in the same sequence as the GitHub workflow:
- If a workflow job declares `services:` (e.g., Postgres, Redis, RisingWave), start the repository's local equivalent (such as `docker compose`) or use the repo's documented local test harness so the same tests execute cleanly.
- If a step strictly requires a GitHub-only secret or hosted runner token that cannot exist locally, log it explicitly as `Deferred to GitHub Actions (requires CI secret)` while running every other verification step locally.
- If a repository has no `.github/workflows/` directory, run its standard local verification commands (`Makefile`, `package.json`, `pyproject.toml`, `go test ./...`, `cargo test`, etc.) and note the absence of workflow files.

### 1.3 Fix & Re-Run Until Green

If any local verification check fails:
1. Diagnose and fix the root cause in the repository.
2. Re-run the failing check and confirm the complete local verification suite passes with exit code `0`.

---

## Phase 2: Canonical Spec Synchronization & Legacy Archival (Per In-Scope Repo)

For each in-scope repository that uses Spec Kit (has `.specify/` or `specs/`):

### 2.1 Run `speckit-canonical-sync`

Locate and read the installed `speckit-canonical-sync` skill (`SKILL.md` in `.agent/skills/speckit-canonical-sync/SKILL.md`, `.agents/skills/speckit-canonical-sync/SKILL.md`, `.claude/skills/speckit-canonical-sync/SKILL.md`, or `skills/speckit-canonical-sync/SKILL.md`) and execute its canonical rollup workflow:

1. **Update `.specify/memory/blueprint.md`:**
   - Distill/sync active feature specs (e.g., `/speckit.blueprint-index.distill` or `sync`) so `.specify/memory/blueprint.md` (and root `blueprint.md` if `blueprint-config.yml` places it there) accurately reflects the current architecture, module ownership, dependency edges, and git state.
2. **Update `specs/000-product-baseline/spec.md`:**
   - Fold every added, modified, or removed behavioral requirement (`FR-###`), user role, business invariant, validation rule, error contract, and `Given / When / Then` acceptance scenario from all active feature specs and code changes into `specs/000-product-baseline/spec.md`.
   - Ensure `specs/000-product-baseline/spec.md` is strictly behavioral ("What") and reflects the **full, complete source of truth** for the repository.

### 2.2 Archive All Non-Baseline Specs to `specs/_legacy/`

Move **every** directory and file inside `specs/` other than `000-product-baseline` and `_legacy` into `specs/_legacy/`:

```bash
if [ -d "specs" ]; then
  mkdir -p specs/_legacy
  for entry in specs/*; do
    [ -e "$entry" ] || continue
    base="$(basename "$entry")"
    case "$base" in
      000-product-baseline|_legacy) continue ;;
    esac
    dest="specs/_legacy/$base"
    if [ -e "$dest" ]; then
      dest="specs/_legacy/${base}-$(date +%Y%m%d%H%M%S)"
    fi
    if git ls-files --error-unmatch "$entry" >/dev/null 2>&1; then
      git mv "$entry" "$dest"
    else
      mv "$entry" "$dest"
    fi
  done
fi
```

Verify the resulting directory layout:
- `specs/000-product-baseline/spec.md` exists and is up to date.
- No spec folders or files remain in `specs/` outside `000-product-baseline` and `_legacy`.

### 2.3 Verify Zero Drift & Re-Check Local CI

- If the `blueprint-index` state checker exists (`.specify/extensions/blueprint-index/scripts/blueprint-state.sh check` or `.specify/scripts/blueprint-state.sh check`), run it and confirm exit code `0` (zero drift).
- If Phase 2 modified tracked files and the repo's GitHub workflow runs markdown/doc/spec linters or checks, re-run those local checks to confirm everything stays green.

---

## Phase 3: Commit, Push & Create Pull Requests (Per In-Scope Repo)

Proceed for a repository **only** after Phase 1 and Phase 2 pass.

1. **Stage & Commit:**
   - Review `git status` and `git diff --stat` to ensure no unintended temporary or untracked artifacts are staged.
   - Commit changes with a clear, descriptive message covering both implementation/fixes and canonical spec synchronization.
2. **Push Branch:**
   ```bash
   git push -u origin "$(git branch --show-current)"
   ```
3. **Create (or Reuse) Pull Request Targeting `main`:**
   - Check for an existing open PR on the branch:
     ```bash
     gh pr list --head "$(git branch --show-current)" --base main --state open --json number,url
     ```
   - If none exists, create one:
     ```bash
     gh pr create --base main --head "$(git branch --show-current)" \
       --title "<concise PR title>" \
       --body "<summary of changes, local CI verification results, and canonical spec sync>"
     ```
   - Record each repository's PR number and URL in the tracking table.

---

## Phase 4: Monitor GitHub Workflows & Fix Until All Pass

Monitor GitHub Actions checks for **every** open PR across all in-scope repositories until all checks complete:

1. **Watch CI status:**
   ```bash
   gh pr checks <pr-number> --watch
   ```
   (When monitoring multiple repositories, inspect each PR's checks and failed runs systematically until every PR finishes.)
2. **On any failure:**
   - Fetch the failed run logs:
     ```bash
     gh run list --branch "$(git branch --show-current)" --limit 5
     gh run view <run-id> --log-failed
     ```
   - Diagnose and fix the issue locally in that repository.
   - Re-run the affected local verification commands (Phase 1).
   - If the fix alters observable behavior, contracts, or architecture, re-sync `.specify/memory/blueprint.md` and `specs/000-product-baseline/spec.md` (Phase 2) and ensure no non-baseline specs remain outside `specs/_legacy/`.
   - Commit and push the fix to the PR branch, then resume monitoring `gh pr checks <pr-number> --watch`.
3. **Repeat** until **every** in-scope repository reports all GitHub workflow checks passing.

---

## Phase 5: Merge All PRs & Sync Local `main`

### 5.1 Verify the All-Repos Barrier

Before merging **any** PR, confirm that **100% of in-scope repositories** have:
- All GitHub workflow checks in `PASS` / `SUCCESS` state
- Mergeable PR status (`gh pr view <pr-number> --json mergeable,mergeStateStatus,reviewDecision`)

If any repository is still failing, pending, or blocked (e.g., merge conflict or required human approval), resolve it (or stop and report external blockers) before merging any PR.

### 5.2 Merge All PRs

For each in-scope repository (ordered by dependency if cross-repo dependencies exist):
1. Detect the repository's allowed merge method (`gh repo view --json mergeCommitAllowed,squashMergeAllowed,rebaseMergeAllowed`) and merge using the allowed strategy (defaulting to `--merge`, or `--squash` / `--rebase` if required by repo settings):
   ```bash
   gh pr merge <pr-number> --merge
   ```
2. Verify the PR is `MERGED`:
   ```bash
   gh pr view <pr-number> --json state,mergedAt
   ```

### 5.3 Sync Local `main` Across All Repositories

For **every** repository in the project, switch to `main` and pull the latest merged commits:

```bash
git checkout main
git pull origin main
```

Confirm each repository is on `main`, has a clean working tree (`git status --short` is empty), and `HEAD` matches `origin/main`.

---

## Phase 6: Final Ship Summary

Output a concise ship report covering every repository in the project:

```markdown
# Kubo Ship-It Report

| Repository | Branch | Local CI | Canonical Sync & `_legacy` | PR | GitHub Workflows | Merge & Local `main` |
|---|---|---|---|---|---|---|
| `<repo-a>` | `<branch>` | PASS | Synced (`000-product-baseline` + `blueprint.md`), archived `<n>` specs | `#12` (<url>) | PASS (`<n>` fixes pushed) | Merged; local `main` @ `<sha>` |
| `<repo-b>` | `main` | Skipped (no changes) | — | — | — | Local `main` @ `<sha>` |
```

---

## Gotchas

- **Do not merge early in multi-repo projects:** Merging Repo A before Repo B passes CI leaves the workspace inconsistent if Repo B requires a cross-repo fix. Always enforce the Phase 5.1 barrier.
- **Hidden/untracked specs in `specs/`:** Check both tracked and untracked files when archiving to `specs/_legacy/` so leftover draft spec folders never remain outside `specs/000-product-baseline/`.
- **Blueprint path conventions:** Check `.specify/memory/blueprint.md` first (and verify `blueprint-config.yml` if a repo also maintains a root `blueprint.md`) so `blueprint-state.sh check` passes with zero drift.
- **Workflow fixes that change behavior:** If a Phase 4 CI fix changes behavior or interfaces, re-run Phase 2 (`speckit-canonical-sync`) before pushing so `specs/000-product-baseline/spec.md` and `.specify/memory/blueprint.md` never drift from the merged code.
