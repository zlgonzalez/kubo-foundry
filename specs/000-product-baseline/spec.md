# Product Baseline Specification: Kubo Foundry

**Feature Branch**: `000-product-baseline`  
**Status**: Canonical Living Baseline  
**Purpose**: Authoritative behavioral ("What") specification for the Kubo Foundry repository — the shared catalog of agent guidance, MCP server configurations, Spec Kit lifecycle extensions, and reusable agent skills distributed across Kubo projects.

---

## User Roles

- **Developer / Operator**: Initializes Kubo repositories, invokes agent workflows, reviews consolidated code review reports, and ships verified multi-repository changes.
- **Coding Agent**: Consumes canonical repository rules, installed skills, MCP server configurations, and Spec Kit lifecycle hooks to plan, implement, verify, review, and ship software changes.

---

## Functional Requirements

### 1. Canonical Agent Guidance (`context`)

- **FR-001 (CodeGraph-First Navigation)**: When a repository has CodeGraph indexing enabled, agents MUST query CodeGraph before falling back to manual search or file-reading loops, keep queries tightly scoped to symbols/paths, edit directly from returned source, inspect blast radius before modifying shared interfaces, and target affected tests selectively.
- **FR-002 (Installed Skills Discovery)**: Before planning, writing tests, or implementing domain-specific work, agents MUST inspect installed skills and follow every matching skill's instructions and referenced guidelines.
- **FR-003 (Open Feature Spec Synchronization)**: Before merging or archiving any branch with an open feature specification, agents MUST reflect every surgical or out-of-band behavioral, interface, constraint, or data-model change back into the open feature specification in the same branch so no silent drift occurs.
- **FR-004 (Canonical Spec-Code Synchronization)**: Agents MUST treat the canonical architectural blueprint and the canonical product baseline specification as the living sources of truth, start new features via standard feature specifications, keep active specs in lockstep during surgical edits while preserving existing `FR-###` identifiers, and perform a pre-merge canonical rollup verified with zero drift before merging.

### 2. MCP Server Catalog (`mcp`)

- **FR-005 (CodeGraph MCP Definition)**: Kubo Foundry MUST provide a ready-to-install MCP server configuration exposing the local CodeGraph server over stdio transport.
- **FR-006 (RisingWave MCP Definition)**: Kubo Foundry MUST provide a ready-to-install containerized MCP server configuration exposing the RisingWave MCP server over stdio transport with a configurable PostgreSQL-compatible connection string.

### 3. Spec Kit Lifecycle Extensions (`speckit`)

- **FR-007 (Implement Pre-Hook — Spec-First Integration Tests)**: The implement lifecycle extension MUST enforce a non-optional `before_implement` hook that generates executable integration tests directly from the feature specification before implementation code is written.
- **FR-008 (Implement Post-Hook — Quality Gate & Parallel Review)**: The implement lifecycle extension MUST enforce a non-optional `after_implement` hook that invokes the post-implementation quality gate (`kubo-quality-gate`) followed by parallel multi-persona code review (`agy-parallel-review`).
- **FR-009 (Plan Lifecycle Hooks)**: The plan lifecycle extension MUST provide `before_plan` and `after_plan` hook slots, where `before_plan` directs agents to check installed skills per repository guidance so domain rules are incorporated into the plan.
- **FR-010 (Specify Lifecycle Hooks)**: The specify lifecycle extension MUST provide `before_specify` and `after_specify` hook slots for `/speckit.specify`.

### 4. Reusable Agent Skills (`skills`)

- **FR-011 (Repository Bootstrap — `kubo-init-speckit`)**: The bootstrap skill MUST initialize Spec Kit in a target repository (when absent), install all Spec Kit lifecycle extensions, the `blueprint-index` extension, and the official `bug` (Bug Triage Workflow) extension, copy canonical agent guidance to the repository root, synchronize the spec synchronization rules into the repository constitution, install all cataloged MCP servers as workspace plugins, and copy all cataloged skills into the repository's agent skill directories.
- **FR-012 (Canonical Spec Sync — `speckit-canonical-sync`)**: The canonical sync skill MUST support bootstrapping a living canonical baseline (archiving drifted specs into `specs/_legacy/`, generating the architectural blueprint from code, and authoring `specs/000-product-baseline/spec.md`), enforcing governance rules in `AGENTS.md` and `constitution.md`, and performing pre-merge canonical rollups verified with zero drift.
- **FR-013 (Post-Implementation Quality Gate — `kubo-quality-gate`)**: The quality gate skill MUST execute three framework-native verification stages: (1) spec-only black-box integration tests derived strictly from the specification, (2) white-box unit tests covering branches, boundaries, and error paths, and (3) adversarial mutation testing with persistent mutant-killing tests.
- **FR-014 (Parallel Multi-Persona Code Review — `agy-parallel-review`)**: The parallel review skill MUST orchestrate four isolated reviewer personas (spec conformance, CodeGraph blast radius, systems concurrency, and security) followed by a fifth consolidation pass that deduplicates findings and produces actionable remediation guidance, supporting both branch-diff reviews (default) and full-codebase or path-scoped audits (`--full`, `--scope`).
- **FR-015 (Multi-Repository Shipping — `kubo-ship-it`)**: The shipping skill MUST discover all repositories in a project, run each in-scope repository's GitHub Actions verification checks locally (or standard local checks when no workflow exists), run canonical spec sync and archive all non-baseline specs under `specs/_legacy/`, create Pull Requests only after local checks pass, monitor and fix GitHub workflow failures until every in-scope repository passes CI, enforce an all-repos merge barrier before merging any PR, and sync every local repository back to `main`.
- **FR-016 (Spec Convergence & EPIC Scoring — `speckit-converge`, `speckit-epic-scorer`)**: Kubo Foundry MUST provide skills to (a) assess unbuilt spec/plan work against the codebase and append remaining tasks (`speckit-converge`), and (b) score and audit Spec Kit artifacts dynamically against the 4-category, 10-dimension, 40-practice EPIC quality framework (`speckit-epic-scorer`).
- **FR-017 (Domain Skills — RisingWave, Stitch, Microservice Annotation)**: Kubo Foundry MUST provide domain-specific skills for RisingWave streaming SQL development and best practices (`risingwave`, `risingwave-best-practices`), Google Stitch UI replication (`stitch-replicator`), and frontend-to-backend microservice metadata annotation (`ai-service-annotator`).

---

## Acceptance Scenarios

### Scenario 1: Bootstrapping a Target Repository
- **Given** a target Git repository without Spec Kit or Kubo tooling configured
- **When** an agent executes `kubo-init-speckit`
- **Then** Spec Kit, all `speckit/` extensions, `blueprint-index`, `bug`, root `AGENTS.md`, constitution sync rules, workspace MCP plugins, and all `skills/` are installed in the target repository.

### Scenario 2: Post-Implementation Quality & Review Gate
- **Given** a feature branch where `/speckit.implement` has completed
- **When** the `after_implement` hook runs
- **Then** `kubo-quality-gate` executes spec-only integration tests, unit tests, and adversarial mutation tests using the repository's native test framework, followed by `agy-parallel-review` running four parallel review personas and producing a consolidated report.

### Scenario 3: End-to-End Multi-Repo Shipping
- **Given** a project with one or more repositories containing feature-branch changes
- **When** an agent executes `kubo-ship-it`
- **Then** local verification passes for every in-scope repository, `.specify/memory/blueprint.md` and `specs/000-product-baseline/spec.md` are synchronized with zero drift and all other specs archived in `specs/_legacy/`, PRs are created and monitored until all repositories pass CI, all PRs are merged only after the all-repos barrier passes, and every local repository is synced to `main`.

### Scenario 4: Canonical Drift Verification
- **Given** a repository with committed `.specify/memory/blueprint.md` and `specs/000-product-baseline/spec.md`
- **When** the deterministic strict blueprint state check runs on a clean working tree
- **Then** the check exits with status `0` and reports zero structural, evidence, relation, or code-drift issues.
