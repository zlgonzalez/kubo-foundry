# Adversarial Mutation Testing Catalog & Polyglot Framework Reference

Reference for Stage 0 (Test Framework Profile) and Stage 3 (Adversarial Mutation Tests) of `kubo-quality-gate`.

---

## 1. Polyglot Test Framework & Mutation Tooling Detection Matrix

Inspect existing manifests and configs before writing any test. **Never install a tool that is not already in the repository without explicit user approval.**

| Ecosystem | Manifest / Config Signals | Common Native Test Runners | Common Existing Mutation Tools (Use Only If Already Installed) |
|---|---|---|---|
| **Go** | `go.mod`, `*_test.go`, `Makefile` | `go test ./...`, `go test -race ./...`, `go test -tags=integration ./...` | `gremlins`, `go-mutesting` |
| **TypeScript / JS** | `package.json`, `vitest.config.*`, `jest.config.*`, `playwright.config.*` | `vitest run`, `jest`, `node --test`, `playwright test` | `@stryker-mutator/core` (`npx stryker run`) |
| **Python** | `pyproject.toml`, `pytest.ini`, `setup.cfg`, `tox.ini` | `pytest`, `python -m unittest` | `mutmut`, `cosmic-ray` |
| **Rust** | `Cargo.toml`, `tests/*.rs` | `cargo test`, `cargo nextest run` | `cargo-mutants` |
| **Java / Kotlin** | `pom.xml`, `build.gradle*` | `mvn test`, `./gradlew test` | PITest (`pitest-maven`, `gradle-pitest-plugin`) |
| **Swift / iOS** | `Package.swift`, `*.xcodeproj` | `swift test`, `xcodebuild test` | `muter` |
| **Ruby** | `Gemfile`, `.rspec` | `bundle exec rspec`, `bundle exec rails test` | `mutant` |

When no mutation CLI is installed, execute the **Framework-Native Targeted Adversarial Mutation Audit** in Stage 3.2 using the native test runner directly.

---

## 2. Standard Mutation Operator Taxonomy

Prioritize mutants in high-risk code paths (auth, validation, state transitions, persistence, calculations, error handling, concurrency).

| Category | Mutation Operators | Example Fault Injected | What a Killing Test Must Prove |
|---|---|---|---|
| **Relational / Boundary** | `<` ↔ `<=`, `>` ↔ `>=`, `==` ↔ `!=`, `n` ↔ `n ± 1` | `len(x) <= max` → `len(x) < max` | Exact boundary values (`max - 1`, `max`, `max + 1`) produce distinct, exact outcomes |
| **Boolean / Logical** | `&&` ↔ `\|\|`, `!cond` ↔ `cond`, force `true`/`false` | `isAdmin && isActive` → `isAdmin \|\| isActive` | Truth-table combinations where operands differ (`(T, F)` and `(F, T)`) |
| **Return / Error Swallowing** | Return zero/nil/empty early; ignore `err != nil`; flip error/success branch | `if err != nil { return err }` → `if err != nil { return nil }` | Dependency failure propagates the expected error and does not silently succeed |
| **Arithmetic / Value** | `+` ↔ `-`, `*` ↔ `/`, constant `0`/`1` swap, default value change | `total + fee` → `total - fee` | Non-degenerate inputs (avoid `0` or `1` where `+`/`-` or `*`/`/` collide) |
| **Security / Auth / Guard** | Remove auth/RBAC/tenant check; skip input validation; drop CSRF/signature check | Comment out `if ownerID != callerID { return ErrForbidden }` | Unauthorized / cross-tenant caller is deterministically rejected |
| **State / Persistence / Side-Effect** | Skip DB write/commit; skip rollback on error; reorder transitions; remove idempotency check | Remove `tx.Rollback()` or remove duplicate-key guard | Persisted state after both success and failure matches invariants; retries are idempotent |
| **Concurrency / Ordering** | Remove lock/mutex; ignore context cancellation; drop ordering/tie-breaker | Ignore `ctx.Done()` or remove optimistic lock version check | Stale/concurrent update is rejected or serialized cleanly without corruption |

---

## 3. High-Value Adversarial Test Vectors

Beyond killing specific single-point mutants, add persistent adversarial tests (using the repo's existing test framework) for every attack/failure surface relevant to the feature:

1. **Input Hostility:**
   - Empty strings, whitespace-only strings, null bytes (`\x00`), invalid UTF-8, oversized payloads exceeding spec limits
   - Injection payloads (SQL, command, template, header/CRLF, path traversal `../`) when the feature parses or forwards user input
   - Type confusion, missing required fields, extra unknown fields, duplicate keys, NaN/Infinity/negative numbers
2. **Authorization & Scope Abuse:**
   - Unauthenticated access, expired/malformed credentials, insufficient role
   - Broken Object-Level Authorization (BOLA/IDOR): valid user A attempting to read/modify/delete user B's or tenant B's resource
3. **State Machine & Protocol Abuse:**
   - Illegal state transitions (e.g., skipping required steps, operating on archived/deleted/cancelled records)
   - Replay / duplicate requests (verifying idempotency keys and duplicate rejection)
   - Out-of-order events or stale timestamps/versions
4. **Failure & Partial-Execution Resilience:**
   - Mid-operation dependency failure (verifying atomicity/rollback and no partial state leak)
   - Timeout / context cancellation mid-request (verifying clean abort and no resource leak)

---

## 4. Equivalent Mutant Rule

A mutant is **EQUIVALENT** if no valid external input can produce a different observable result (for example, changing `i < n` to `i != n` when `i` starts at `0` and increments by `1` for non-negative `n`).
- Do **not** write artificial tests coupled to private internals just to kill an equivalent mutant.
- Mark it `EQUIVALENT` in the mutation table and exclude it from the mutation score denominator:

```text
Mutation Score = Killed / (Total Mutants - Equivalent Mutants)
```
