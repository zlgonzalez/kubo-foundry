---
name: speckit-canonical-sync
description: Bootstrap and maintain a living canonical specification baseline (`blueprint.md` for architectural How + `specs/000-product-baseline/spec.md` for behavioral What) across brownfield and greenfield Spec Kit repositories. Use when bootstrapping an existing codebase into Spec Kit, installing and initializing `blueprint-index`, archiving drifted specs into `specs/_legacy/`, reverse-engineering a canonical behavioral `spec.md`, keeping active feature specs synchronized during surgical ad-hoc code edits, or rolling completed feature specs into the canonical baseline before merge.
---

# Spec Kit Canonical Sync

Maintain a synchronized, two-layer canonical specification baseline alongside standard `/speckit.specify` feature workflows without replacing Spec Kit's core commands:

- **Canonical How (`blueprint.md`):** Living architectural map, module ownership, dependency edges, and git-SHA drift oracle managed by `blueprint-index`.
- **Canonical What (`specs/000-product-baseline/spec.md`):** Living behavioral product specification (`FR-###` requirements, authorization rules, and `Given/When/Then` scenarios) reflecting current shipped code.
- **Active Feature Deltas (`specs/001-<feature>/`):** Standard Spec Kit feature folders created via `/speckit.specify` that stay synced during ad-hoc surgical edits and roll up into the canonical baseline before merge.

## When to Use

- Bootstrapping an existing or drifted repository into a canonical Spec Kit baseline (`blueprint.md` + `specs/000-product-baseline/spec.md`).
- Archiving stale or drifted historical feature specs to `specs/_legacy/` before regenerating ground-truth specs from live code.
- Configuring `AGENTS.md` and `.specify/memory/constitution.md` so surgical ad-hoc code edits update active feature specs in the same turn.
- Auditing drift (`blueprint-state.sh check`) or rolling completed feature specs into the canonical baseline (`distill` + `specs/000-product-baseline/spec.md`) prior to merge.

## Phase 1: Bootstrap Canonical Baseline from Live Code

Run this one-time setup when onboarding a brownfield repository or resetting a drifted Spec Kit setup:

1. **Archive Drifted Specs:**
   Move outdated `specs/00*` feature folders out of the active `specs/` tree so reverse-engineered specs do not inherit stale requirements or collide with future feature numbering:

   ```bash
   mkdir -p specs/_legacy
   git mv specs/[0-9][0-9][0-9]-* specs/_legacy/ 2>/dev/null || true
   ```

2. **Install & Initialize `blueprint-index` (Canonical How):**
   Ensure the `blueprint-index` extension is installed in `.specify/extensions/` (discover via `specify extension info blueprint-index` and install with `specify extension add blueprint-index --from <url>` if missing), then reverse-map the live codebase:

   ```text
   /speckit.blueprint-index.init --from-code
   ```

   Inspect the generated `blueprint.md` to confirm top-level modules, services, contracts, and subsystem dependency edges match the actual filesystem. If a coarse directory bundles multiple distinct business domains, split those domain slices in `blueprint-config.yml` and re-derive.

3. **Generate Canonical Behavioral Baseline (Canonical What):**
   Create `specs/000-product-baseline/spec.md` by inspecting the live implementation, API/RPC contracts (`.proto`, OpenAPI), authorization policies, and integration tests:
   - Document ONLY implemented behavior found in live code and tests; never invent unbuilt features. Flag ambiguous logic with `[NEEDS CLARIFICATION: ...]`.
   - Keep `specs/000-product-baseline/spec.md` strictly behavioral ("What"): user roles, domain workflows, business invariants, validation rules, error states, and observable outcomes. Keep file paths, frameworks, and router/ORM internals in `blueprint.md` and `plan.md`.
   - Assign stable, unique requirement IDs (`FR-001`, `FR-002`, ...) grouped by domain using normative `MUST` / `MUST NOT` language and concrete `Given / When / Then` acceptance scenarios.

4. **Link Behavioral Baseline & Verify Zero Drift:**
   Run `/speckit.blueprint-index.distill` (or `sync`) on `specs/000-product-baseline` so `.specify/memory/blueprint.md` references it as the settled behavioral owner, commit your changes, and verify the deterministic strict state gate on a clean working tree:

   ```bash
   git diff --quiet && git diff --cached --quiet && \
     bash .specify/extensions/blueprint-index/scripts/bash/blueprint-state.sh check --strict
   ```

## Phase 2: Enforce Governance in `AGENTS.md` and `constitution.md`

Append the following synchronization rules to both `AGENTS.md` (governs ad-hoc chat edits) and `.specify/memory/constitution.md` (governs `/speckit.*` pipeline gates) if not already present:

```markdown
## Canonical Spec-Code Synchronization (Mandatory)

1. **Canonical Sources of Truth:** `.specify/memory/blueprint.md` is the canonical architectural map ("How") and `specs/000-product-baseline/spec.md` is the canonical behavioral baseline ("What"). Consult both before designing new features or modifying existing domains.
2. **Standard Feature Entry:** Start new features with `/speckit.specify` in `specs/<###-feature>/` so existing Spec Kit workflows remain intact.
3. **Surgical Edit Lockstep:** Whenever a prompt requests a behavioral, contract, data-model, or architectural change outside `/speckit.implement`, locate the active branch's `specs/<###-feature>/` folder (or `specs/000-product-baseline/` if patching a baseline domain directly) and update `spec.md`, `plan.md`, and `contracts/` in the **same turn** as the code change. Preserve existing `FR-###` IDs.
4. **Pre-Merge Canonical Rollup:** Before merging any feature branch, run `/speckit.blueprint-index.distill` on the active feature folder, fold added/modified behavioral requirements into `specs/000-product-baseline/spec.md`, commit all changes, and confirm `git diff --quiet && git diff --cached --quiet && bash .specify/extensions/blueprint-index/scripts/bash/blueprint-state.sh check --strict` exits 0 with zero drift.
```

## Phase 3: Ongoing Feature & Surgical-Edit Workflow

1. **Start Feature:** Run `/speckit.specify` → `/speckit.plan` → `/speckit.tasks` → `/speckit.implement` in `specs/<###-feature>/`.
2. **Surgical Prompts:** When making manual ad-hoc code tweaks on the branch, update `specs/<###-feature>/spec.md` and `plan.md` in the same turn so feature specs never lag behind code.
3. **Pre-Merge Rollup:** When the feature is complete:
   - Update `specs/000-product-baseline/spec.md` with any new or modified `FR-###` behavioral rules and `Given/When/Then` scenarios so the canonical "What" reflects post-merge reality.
   - Run `/speckit.blueprint-index.distill specs/<###-feature>` to update `.specify/memory/blueprint.md` git SHAs and settled pointers.
   - Commit all changes and run `git diff --quiet && git diff --cached --quiet && bash .specify/extensions/blueprint-index/scripts/bash/blueprint-state.sh check --strict` to confirm zero drift before merging.

## Gotchas

- **Do not bypass `specs/_legacy/` on brownfield repos:** Leaving drifted `specs/001-*` folders in place during `init --from-code` contaminates the generated baseline with obsolete paths and requirements.
- **Do not duplicate implementation details in `specs/000-product-baseline/spec.md`:** Keep file paths, SQL/ORM specifics, and dependency edges in `.specify/memory/blueprint.md`; keep `spec.md` focused on observable behavior and `FR-###` rules.
- **Check script path & bash version:** `blueprint-state.sh` lives at `.specify/extensions/blueprint-index/scripts/bash/blueprint-state.sh` (requiring Bash >= 4) and must be committed (ensure `.specify/memory/` and `.specify/extensions/blueprint-index/` are not gitignored).
