# kubo-foundry Blueprint

**Status**: Living document — the authoritative backlog + architecture map for this project.

<!--
  HOW THIS DOCUMENT WORKS
  =======================
  Decreasing-detail map. Sections are DETAILED (backlog: design pending), SETTLED
  (digest + pointer; owner is a feature spec specs/<slug> or the CODE itself —
  brownfield), or CONTEXT (framing; never backlog). Ground truth is the filesystem;
  the machine-readable provenance markers under each heading are what the oracle
  reads — banners and prose are cosmetic. To change a code-owned slice:
  /speckit.specify it as usual; distill collapses its section when the spec ships.
  STRUCTURE IS COMPUTED (blueprint-slice.sh scaffold), never improvised: to change
  the cut, edit blueprint-config.yml and re-derive; the check gate validates
  structural conformance.
-->

## Table of Contents

- `context` — Canonical repository-level agent guidance template distributed to Kubo projects, defining CodeGraph-first lookup rules, installed-skills discovery, open-feature spec synchronization, and canonical spec-code synchronization; **code-owned**
- `mcp` — Preconfigured Model Context Protocol (MCP) server definitions packaged by Kubo Foundry for installation as Antigravity workspace plugins; **code-owned**
- `skills` — Reusable agent skills covering Spec Kit bootstrap and canonical sync, quality gating, parallel multi-persona code review, multi-repo shipping, RisingWave streaming SQL, Stitch UI replication, and microservice annotation; **code-owned**
- `speckit` — GitHub Spec Kit lifecycle hook extensions for `/speckit.specify`, `/speckit.plan`, and `/speckit.implement` that automate skill checks, spec-first integration tests, quality gating, and parallel code review; **code-owned**

---

## context
<!-- blueprint:section state=code -->
> **Distilled — owned by code at `context/`.** (no spec yet) The implementation
> is the source of truth; this section maps it. To change it, `/speckit.specify`
> the area as usual and `distill` it when the spec ships.
<!-- blueprint:code path=context sha=9fb6065980949c511663ec110a6fb36a17fdd447 -->

Canonical repository-level agent guidance template distributed to Kubo projects, defining CodeGraph-first lookup rules, installed-skills discovery, open-feature spec synchronization, and canonical spec-code synchronization. At a glance:

- **CodeGraph guidance** — Mandates CodeGraph MCP/CLI lookup before Read/Grep/Glob when `.codegraph/` exists, tight symbol queries, direct editing from graph output, and selective test targeting
- **Installed skills rule** — Requires agents to check `.agent/skills/` and `.agents/skills/` and read matching `SKILL.md` instructions before planning, testing, or implementing
- **Spec synchronization governance** — Enforces lockstep updates to active feature specs and canonical rollup into `.specify/memory/blueprint.md` and `specs/000-product-baseline/spec.md` before merge

For exact behavior, read the code under `context/`. Do not restate it here.
---

## mcp
<!-- blueprint:section state=code -->
> **Distilled — owned by code at `mcp/`.** (no spec yet) The implementation
> is the source of truth; this section maps it. To change it, `/speckit.specify`
> the area as usual and `distill` it when the spec ships.
<!-- blueprint:code path=mcp sha=b897f95feeeb0d509200bae31da362fc17c3ce26 -->

Preconfigured Model Context Protocol (MCP) server definitions packaged by Kubo Foundry for installation as Antigravity workspace plugins. At a glance:

- **CodeGraph MCP server** — Configures the local `codegraph serve --mcp` stdio server for structural code exploration and impact analysis
- **RisingWave MCP server** — Configures the containerized `risingwave-mcp-server` stdio server with default PostgreSQL-compatible connection string

For exact behavior, read the code under `mcp/`. Do not restate it here.
---

## skills
<!-- blueprint:section state=code -->
> **Distilled — owned by code at `skills/`.** (no spec yet) The implementation
> is the source of truth; this section maps it. To change it, `/speckit.specify`
> the area as usual and `distill` it when the spec ships.
<!-- blueprint:code path=skills sha=28e72c096d34121137c61f25cfe306915dbd520a -->

Reusable agent skills covering Spec Kit bootstrap and canonical sync, quality gating, parallel multi-persona code review, multi-repo shipping, RisingWave streaming SQL, Stitch UI replication, and microservice annotation. At a glance:

- **Bootstrap and sync skills** — `kubo-init-speckit` bootstraps Spec Kit, extensions, `AGENTS.md`, MCP plugins, and skills; `speckit-canonical-sync` maintains `blueprint.md` and `specs/000-product-baseline/spec.md`
- **Verification and review skills** — `kubo-quality-gate` runs spec-only integration, unit, and adversarial mutation tests; `agy-parallel-review` orchestrates parallel four-persona `agy` CLI reviews and consolidation
- **Shipping and spec tooling** — `kubo-ship-it` automates multi-repo local CI, canonical sync, PR creation, CI monitoring, and barrier-gated merges; `speckit-converge` and `speckit-epic-scorer` assess task coverage and EPIC quality
- **Domain skills** — `risingwave`, `risingwave-best-practices`, `stitch-replicator`, and `ai-service-annotator` provide streaming SQL rules, Stitch UI replication, and frontend-to-backend annotation workflows

For exact behavior, read the code under `skills/`. Do not restate it here.
---

## speckit
<!-- blueprint:section state=code -->
> **Distilled — owned by code at `speckit/`.** (no spec yet) The implementation
> is the source of truth; this section maps it. To change it, `/speckit.specify`
> the area as usual and `distill` it when the spec ships.
<!-- blueprint:code path=speckit sha=6e8aee73530ff6f63af055111c423e62a8c9ba1f -->

GitHub Spec Kit lifecycle hook extensions for `/speckit.specify`, `/speckit.plan`, and `/speckit.implement` that automate skill checks, spec-first integration tests, quality gating, and parallel code review. At a glance:

- **Implement lifecycle hooks** — Mandatory `before_implement` hook generates integration tests from the feature spec; mandatory `after_implement` hook invokes `kubo-quality-gate` and `agy-parallel-review`
- **Plan lifecycle hooks** — Optional `before_plan` hook instructs agents to check installed skills per `AGENTS.md` before generating `plan.md`; `after_plan` provides a post-plan hook slot
- **Specify lifecycle hooks** — Optional `before_specify` and `after_specify` hook extension manifests and command slots for `/speckit.specify`

For exact behavior, read the code under `speckit/`. Do not restate it here.
---

## Architecture — subsystem relations
<!-- blueprint:section state=context -->

Rendered from the recovery facts; every edge below is machine-validated by
the check gate (endpoints on the map, evidence tracked in git).

| from | kind | to | why |
|---|---|---|---|
| skills | uses | context | `kubo-init-speckit` copies `context/AGENTS.md` into target repositories and syncs its spec synchronization rule into `constitution.md` |
| skills | uses | mcp | `kubo-init-speckit` installs MCP server definitions from `mcp/` as Antigravity workspace plugins |
| skills | uses | speckit | `kubo-init-speckit` installs all Spec Kit lifecycle extensions from `speckit/` into target repositories |
| speckit | uses | context | `speckit-plan`'s `before_plan` hook delegates skill discovery to the Installed Skills rules defined in `AGENTS.md` |
| speckit | uses | skills | `speckit-implement`'s `after_implement` hook invokes `kubo-quality-gate` and `agy-parallel-review` from `skills/` |

<!-- blueprint:relation from=skills to=context kind=uses evidence=skills/kubo-init-speckit/SKILL.md#context/AGENTS.md -->
<!-- blueprint:relation from=skills to=mcp kind=uses evidence=skills/kubo-init-speckit/SKILL.md#mcp/ -->
<!-- blueprint:relation from=skills to=speckit kind=uses evidence=skills/kubo-init-speckit/SKILL.md#speckit/ -->
<!-- blueprint:relation from=speckit to=context kind=uses evidence=speckit/speckit-plan/commands/speckit.speckit-plan.before.md#AGENTS.md -->
<!-- blueprint:relation from=speckit to=skills kind=uses evidence=speckit/speckit-implement/commands/speckit.speckit-implement.after.md#kubo-quality-gate -->
