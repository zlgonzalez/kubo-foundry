---
name: kubo-quality-gate
description: Post-implementation quality gate invoked by the speckit-implement after_implement hook (or standalone) that uses the repository's existing test framework to (1) create spec-only black-box integration tests strictly from the feature specification, (2) create comprehensive unit tests for implemented code, and (3) perform adversarial mutation testing and author persistent mutant-killing tests. Use after /speckit.implement or whenever running a rigorous spec-conformance, unit, and mutation testing gate.
compatibility: Requires a repository with an existing test framework; integrates with GitHub Spec Kit (.specify/ and specs/<feature>/) when present.
---

# Kubo Quality Gate (`kubo-quality-gate`)

Run a three-stage, framework-native verification gate after `/speckit.implement` completes:

1. **Spec-Only Integration Tests** — black-box integration tests derived **exclusively** from the feature specification (`spec.md` and spec-level contracts), never from production implementation internals.
2. **Unit Tests** — white-box unit tests covering branches, boundaries, error paths, and invariants of all new or modified production units.
3. **Adversarial Mutation Tests** — targeted fault-injection / mutation analysis against the implemented feature code, paired with persistent adversarial tests that kill surviving mutants and defend against hostile inputs and broken invariants.

Every test authored in all three stages **MUST** use the test framework, runners, assertion libraries, fixtures, and conventions already in place in the repository.

---

## Hard Rules (NON-NEGOTIABLE)

1. **Use the existing test framework only:** Reuse the repository's configured test runner, assertion library, mocking/faking utilities, fixtures, and directory layout. Do **not** install new test frameworks or unapproved dependencies unless the user explicitly approves them.
2. **Strict black-box firewall in Stage 1:** When designing and writing Stage 1 integration tests, derive test cases and assertions **only** from `spec.md`, `contracts/`, `data-model.md`, `quickstart.md`, and `.specify/memory/constitution.md`. Never read production implementation internals to shape or weaken Stage 1 assertions.
3. **Never weaken a failing spec-only test to fit buggy code:** If a Stage 1 integration test fails against the implementation, treat it as a **Spec Conformance Defect** (implementation bug or spec ambiguity) and report `FAIL`. Do not rewrite the assertion to match the defective implementation.
4. **Never leave mutations in production code:** Any temporary mutant applied during Stage 3 **MUST** be reverted immediately after its test run. Before finishing, verify with `git diff` that zero temporary mutations remain in production files.
5. **Preserve existing tests:** Never delete, skip (`skip`/`xit`/`xfail`/`t.Skip`), or break unrelated tests. Extend existing feature test files idempotently when they already exist (for example, integration tests created by the `before_implement` hook).

---

## Stage 0: Pre-Flight — Resolve Spec Context & Test Framework Profile

### 0.1 Resolve Feature Artifacts

From the repository root, resolve Spec Kit paths:

- **Bash:** `.specify/scripts/bash/check-prerequisites.sh --paths-only --json`
- **PowerShell:** `.specify/scripts/powershell/check-prerequisites.ps1 -PathsOnly -Json`

Parse `REPO_ROOT`, `FEATURE_DIR`, `FEATURE_SPEC` (`spec.md`), `IMPL_PLAN` (`plan.md`), and `TASKS` (`tasks.md`). If running outside an active Spec Kit branch, accept an explicit spec path from user input (`$ARGUMENTS`).

Inventory spec-level artifacts:
- **REQUIRED:** `FEATURE_SPEC` (`spec.md`). If missing, stop and instruct the user to run `/speckit.specify` first.
- **IF PRESENT:** `contracts/`, `data-model.md`, `quickstart.md`, `.specify/memory/constitution.md`, and `specs/000-product-baseline/spec.md`.
- **DEFER UNTIL STAGE 2:** Do **not** inspect production implementation files yet. (`plan.md` and `tasks.md` may only be consulted in Stage 0 for test runner / integration test path conventions, not implementation logic.)

### 0.2 Build the Test Framework Profile

Inspect the repository's test configuration (use `codegraph_explore` / `codegraph` first if `.codegraph/` exists, otherwise inspect manifests, test config files, and existing test directories) and record:

- **Language & runtime** (e.g., Go, TypeScript/JS, Python, Rust, Java/Kotlin, Swift)
- **Test runner & exact commands** (e.g., `go test ./...`, `npm test` / `vitest run` / `jest`, `pytest`, `cargo test`, `playwright test`, `Makefile` targets)
- **Assertion, mocking, and harness libraries already installed** (e.g., `testify`, `httptest`, `vitest`/`vi.fn`, `supertest`, `pytest` fixtures, `testcontainers`)
- **Directory & naming conventions** for integration tests vs. unit tests (e.g., `tests/integration/`, `*_integration_test.go`, `*.spec.ts`, `tests/unit/`)
- **Reusable test helpers** (shared DB/server harnesses, seed factories, auth helpers, fakes for external third-party dependencies)
- **Existing mutation testing CLI (if already installed/configured)** (e.g., Stryker, `mutmut`, `gremlins`, `cargo-mutants`, PITest, `cosmic-ray`) — see [references/mutation-catalog.md](references/mutation-catalog.md)

If the repository has no test framework configured at all, stop and report the gap instead of inventing an unapproved stack.

---

## Stage 1: Spec-Only Integration Tests (Black-Box)

Generate or complete executable integration tests derived **strictly** from the feature specification.

### 1.1 Enforce the Spec-Only Firewall

- **Preferred (when subagents are available):** Delegate Stage 1 test authoring to a clean subagent whose prompt provides **only**:
  - `FEATURE_SPEC` (`spec.md`) and spec-level artifacts (`contracts/`, `data-model.md`, `quickstart.md`, `.specify/memory/constitution.md`)
  - The Stage 0 **Test Framework Profile** and existing test harness/helper file paths
  - Public interface entrypoints (API routes, RPC/proto methods, CLI commands, exported contracts) needed to invoke the system boundary
  - An explicit prohibition against reading production implementation files (`src/`, `internal/`, `pkg/`, `app/`, etc.)
- **Fallback (single-context execution):** Do not read production implementation files before completing Stage 1. If implementation occurred earlier in the same session, ignore internal implementation details and justify every assertion directly from a quoted `spec.md` or `contracts/` requirement.

### 1.2 Audit Existing Integration Tests (Idempotency with `before_implement`)

Because `before_implement` may have already generated initial integration tests from `spec.md`:
1. Locate any existing integration tests for this feature.
2. Check their coverage against every requirement in `spec.md` and `contracts/`.
3. Add missing scenarios and tighten underspecified assertions without weakening or deleting valid existing spec assertions.

### 1.3 Map Every Spec Requirement to Integration Tests

Ensure complete, traceable coverage across:
1. **User Stories & Acceptance Scenarios (`P1`, `P2`, ...):** Every `Given / When / Then` scenario and `Independent Test`.
2. **Functional Requirements (`FR-###`):** Every observable behavior, state transition, persistence guarantee, and output contract.
3. **Contracts & Data Model:** Request/response schemas, status codes, error envelopes, CLI exit codes/stdout/stderr, and persistence constraints defined in `contracts/` and `data-model.md`.
4. **Edge Cases & Error Handling:** Every boundary condition, invalid input, missing resource, authorization/permission denial, and failure recovery listed in `spec.md`.
5. **Measurable Success Criteria (`SC-###`):** Every deterministically testable criterion.
6. **Traceability:** Tag each test case name or comment with its spec IDs (e.g., `US1/AC1`, `FR-003`, `SC-002`).

### 1.4 Author & Execute Spec-Only Integration Tests

- Exercise real system boundaries using the repository's existing integration harness (real router/handler, real test DB/store or container, real CLI invocation). Never mock the system under test; only stub external third-party services via the repo's established fakes.
- Run the integration tests with the existing test runner.
- Record pass/fail results. Any failure against the implementation is logged as a **Spec Conformance Defect** (do **not** weaken the test).

---

## Stage 2: Unit Tests (White-Box Implementation Coverage)

Only **after** Stage 1 is complete and executed, inspect the implemented feature code.

### 2.1 Identify Feature Code in Scope

Determine all new and modified production files for the feature:
- Use `git diff --name-only <base-branch>...HEAD` (plus untracked/unstaged files in the working tree) and cross-reference `plan.md` / `tasks.md`.
- Use `codegraph_explore` / `codegraph` (when `.codegraph/` exists) to inspect modified symbols, call paths, and dependents efficiently.

### 2.2 Design & Author Unit Tests Using the Existing Framework

For every new or modified production unit (functions, methods, classes, validators, parsers, state machines, middleware, query builders, error mappers):
1. Follow the repository's exact unit test location, naming convention, assertion style, table-driven / parametrized patterns, and mock/stub helpers.
2. Cover:
   - **Core behavior & happy paths** of each isolated unit.
   - **Branch & decision coverage:** every `if`/`else`, `switch`/`case`, guard clause, early return, and default/fallback path.
   - **Boundary & edge values:** empty/null/nil, zero, negative, min/max lengths, off-by-one limits, Unicode/special characters, timezone/clock boundaries.
   - **Error & failure propagation:** injected dependency failures, malformed inputs, invalid state transitions, timeouts/context cancellation, cleanup/rollback behavior.
   - **Determinism & isolation:** fast, no live network/external DB calls, no flaky wall-clock sleeps; use the repo's existing fakes/mocks/clocks.
3. Avoid duplicating tests that already exist; fill genuine coverage gaps cleanly.

### 2.3 Execute Unit Tests

- Run the unit tests (and race/coverage flags if supported by the existing test setup, e.g., `go test -race`, `vitest --coverage`, `pytest`).
- Verify all new and existing unit tests pass cleanly.

---

## Stage 3: Adversarial Mutation Tests

Stress-test both the implementation and the Stage 1 + Stage 2 test suites by verifying they actually catch realistic bugs, logic inversions, and hostile inputs. Consult [references/mutation-catalog.md](references/mutation-catalog.md) for detailed mutation operators, adversarial vectors, and language-specific tooling.

### 3.1 Run Native Mutation Tooling (If Already Configured)

If Stage 0 detected an installed mutation testing tool already configured in the repository (e.g., Stryker, `mutmut`, `gremlins`, `cargo-mutants`, PITest, `cosmic-ray`):
- Run it scoped to the feature's modified production files.
- Collect the mutation score and the list of **surviving mutants**.

### 3.2 Targeted Adversarial Mutation Audit (Framework-Native Protocol)

Whether or not a standalone mutation CLI is installed, perform a targeted mutation audit on the highest-risk logic in the feature's production code (authorization/ownership checks, boundary comparisons, state transitions, validation guards, error handling, calculations, persistence/transaction integrity, concurrency/idempotency guards):

1. **Select 8–20 high-impact mutants** (scaled to the size of the feature diff) across the operator classes in [references/mutation-catalog.md](references/mutation-catalog.md):
   - **Boundary / Relational:** `<` ↔ `<=`, `>` ↔ `>=`, `==` ↔ `!=`, off-by-one (`+1`/`-1`)
   - **Boolean / Branch:** `&&` ↔ `||`, negated condition, forced `true`/`false`
   - **Error / Return:** swallowed error, early zero/nil/empty return, inverted error branch
   - **Arithmetic / Value:** `+` ↔ `-`, `*` ↔ `/`, constant/default swap
   - **Security / Guard:** bypassed auth/tenant/ownership check, skipped input validation, removed rollback/cleanup
   - **State / Side-Effect:** skipped write/persistence call, reordered transition, removed deduplication/idempotency check
2. **Test each mutant safely against the existing test suite:**
   - Apply **one** temporary single-point mutation to the target production file.
   - Run the targeted test command using the existing test runner.
   - Record whether the mutant was **KILLED** (at least one test failed) or **SURVIVED** (all tests still passed).
   - **Immediately revert** the temporary mutation before moving to the next mutant.
   - Mark provably unobservable mutations as **EQUIVALENT** (exclude from the denominator).

### 3.3 Author Persistent Adversarial & Mutant-Killing Tests

Using the repository's existing test framework (following repo conventions, e.g., dedicated adversarial test files or clearly labeled adversarial/mutation-resistance test blocks):
1. **Kill every surviving non-equivalent mutant:** Write targeted tests that assert the exact behavioral invariant broken by each surviving mutant.
2. **Add adversarial input & invariant tests** for applicable risk surfaces:
   - Hostile/malformed inputs (injection payloads, oversized payloads, unexpected types, duplicate keys, null bytes, path traversal)
   - Authorization & boundary abuse (cross-tenant access, privilege escalation, expired/tampered tokens, replay/duplicate submissions)
   - Concurrency / ordering / partial failure (out-of-order events, concurrent mutations, mid-flight dependency failure, idempotency under retry)
3. **Re-verify:** Confirm every previously surviving mutant is now **KILLED**, revert any temporary test mutation, and confirm the full adversarial test suite **PASSES** against the unmodified production code.

---

## Stage 4: Verification, Cleanliness Check & Quality Gate Report

1. **Production Cleanliness Check (MANDATORY):**
   Run `git status` and `git diff` to confirm:
   - Zero temporary mutants remain in production files.
   - Only intended test files (and test-only fixtures/helpers) were created or modified.
2. **Full Affected Test Run:**
   Run all affected integration, unit, and adversarial tests via the repository's existing test runner (use `codegraph affected <files...>` when `.codegraph/` exists to include impacted suites).
3. **Determine Gate Verdict:**
   - **`PASS`**: All Stage 1 spec-only integration tests pass, all Stage 2 unit tests pass, all Stage 3 adversarial tests pass, zero critical/security/invariant mutants survive (and overall non-equivalent mutation kill rate ≥ 80% for audited critical paths), and zero leftover mutations exist in production code.
   - **`FAIL`**: Any spec-only integration test fails against the implementation, any unit/adversarial test fails, or any critical security/auth/data-integrity mutant survives unkilled.
4. **Emit the Quality Gate Report:**

```markdown
# Kubo Quality Gate Report: <feature-name>

**Verdict:** PASS | FAIL
**Feature Spec:** `<FEATURE_SPEC>`
**Test Framework:** `<runner / assertion / harness detected in Stage 0>`

## 1. Spec-Only Integration Tests (Black-Box)
- **Files Created/Updated:** `<paths>`
- **Spec Coverage:** `<X/Y>` User Stories, `<X/Y>` `FR-*`, `<X/Y>` `SC-*`, `<X/Y>` Edge Cases
- **Result:** `<passed>/<total>` passed
- **Spec Conformance Defects:** None | `<list failing spec IDs and observed vs expected behavior>`

## 2. Unit Tests
- **Files Created/Updated:** `<paths>`
- **Units & Paths Covered:** `<summary of units, branches, boundary & error paths>`
- **Result:** `<passed>/<total>` passed

## 3. Adversarial Mutation Tests
- **Adversarial Test Files Created/Updated:** `<paths>`
- **Mutation Tooling:** `<installed tool name or Framework-Native Targeted Audit>`
- **Mutation Score:** `<killed>/<non-equivalent>` (`<pct>%`) | Equivalent mutants: `<n>`

| ID | Target (`file:line`) | Mutation / Vector | Initial | Adversarial Test Added | Final |
|---|---|---|---|---|---|
| M1 | `path/to/file:42` | `>=` → `>` (boundary) | SURVIVED | `test_exact_limit_boundary` | KILLED |
| M2 | `path/to/file:78` | Bypass tenant check | KILLED | — | KILLED |

## 4. Cleanliness & Next Actions
- **Production Diff Check:** Confirmed zero leftover mutations in production files.
- **Next Actions:** `<If PASS: ready for review/merge. If FAIL: list exact production bugs or spec ambiguities to resolve before re-running kubo-quality-gate.>`
```

---

## Gotchas

- **Confirmation bias in Stage 1:** Reading implementation files before writing integration tests quietly turns spec tests into tautologies that rubber-stamp bugs. Always finish Stage 1 before reading production internals.
- **Forgetting to revert a mutant:** Never batch multiple mutants at once; mutate one line, run the targeted test, immediately revert, and verify `git diff` at the end.
- **Introducing a foreign test stack:** Never add Jest to a Vitest repo, Pytest to a unittest-only repo, or a global mutation CLI without user approval. Always work natively inside the repository's existing test framework.
- **Testing implementation trivia instead of behavior:** Avoid brittle tests coupled to private helper names or exact log wording; kill mutants through observable outputs, state changes, and error contracts.
