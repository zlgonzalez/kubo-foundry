---
name: kubo-init-speckit
description: Initialize GitHub Spec Kit in a repository (if needed), install all Spec Kit extensions from kubo-foundry's speckit/ directory plus the blueprint-index and official bug extensions (and any standard hooks they provide), copy context/AGENTS.md to the repository root and sync its open-feature spec synchronization rule into .specify/memory/constitution.md, install mcp/ servers as Antigravity workspace plugins, and copy all skills from kubo-foundry's skills/ directory to the repository. Use when setting up Spec Kit, AGENTS.md, constitution rules, and Kubo MCP/Spec Kit tooling in a project.
---

# Kubo Init Spec Kit

Initialize Spec Kit in the target repository (if `.specify/` does not already exist), install every Spec Kit extension from `kubo-foundry`'s `speckit/` directory plus the `blueprint-index` and official `bug` (Bug Triage Workflow) extensions (with any standard hooks they provide), copy `context/AGENTS.md` to the repository root (`./AGENTS.md`), enforce the open-feature spec synchronization standing rule in `.specify/memory/constitution.md`, install every MCP server in `mcp/` as an Antigravity workspace plugin under `.agents/plugins/<server>/`, and copy all skills from `skills/` into both `.agent/skills/` and `.agents/skills/` (creating those directories if they do not exist, plus any other active assistant skills directory).

## Prerequisites

Verify that the `specify` CLI is installed and at least `v0.16.5` (required by the `blueprint-index` extension):

```bash
command -v specify && specify version
```

If `specify` is missing or older than `0.16.5`, instruct the user to install or upgrade it:

```bash
uv tool install specify-cli --force --from git+https://github.com/github/spec-kit.git
```

and stop until it is available.

## Execution Steps

### Step 1: Ensure Spec Kit Is Initialized

Check if `.specify/` exists in the target repository root:

- If `.specify/` already exists, continue to **Step 2**.
- If `.specify/` does not exist, initialize Spec Kit non-interactively first:
  1. Determine the assistant integration from existing project directories (`.agent` / `.agents` → `agy`, `.claude` → `claude`, `.gemini` → `gemini`, `.codex` → `codex`, `.cursor` → `cursor-agent`, `.github` → `copilot`) or ask the user which assistant to target if unclear.
  2. Determine `--script` (`sh` on macOS/Linux, `ps` on Windows).
  3. Run:
     ```bash
     specify init --here --force --non-interactive --integration <agent> --script sh --ignore-agent-tools
     ```
     *(On `specify-cli` `0.x`, use `--ai <agent>` instead of `--non-interactive --integration <agent>`.)*

### Step 2: Locate `kubo-foundry` Assets and Install Extensions, `AGENTS.md`, Constitution Rule, MCP Plugins, and Skills

Run the script below from the target repository root (setting `SKILL_FILE` to this `SKILL.md` path if known). It:

1. Resolves `FOUNDRY_DIR` (containing `speckit/*/extension.yml`, `context/AGENTS.md`, `mcp/*/mcp.json`, and `skills/*/SKILL.md`) from:
   - `.` (current repository),
   - `<resolved_skill_dir>/../..` (when `kubo-init-speckit` is symlinked from a `kubo-foundry` clone),
   - `"$KUBO_FOUNDRY_DIR"` (when `KUBO_FOUNDRY_DIR` is set),
   - a temporary shallow sparse clone of `speckit/`, `context/`, `mcp/`, and `skills/` from `zlgonzalez/kubo-foundry`,
   - or common local `kubo-foundry` checkout paths under `$HOME`.
2. Installs every extension in `speckit/` via `specify extension add --dev`, installs the `blueprint-index` extension (along with any standard hooks declared in its `extension.yml`) from `https://github.com/ogil109/spec-kit-blueprint/releases/download/v0.3.0/blueprint.zip`, and installs the official `bug` (Bug Triage Workflow) extension from the Spec Kit `default` catalog via `specify extension add bug` (preserving any `*-config.yml` / `*-config.local.yml` files on reinstall).
3. Copies `context/AGENTS.md` to `./AGENTS.md` at the target repository root (overwriting `./AGENTS.md` if present) and idempotently upserts the **Open Feature Spec Synchronization (NON-NEGOTIABLE)** standing rule into `.specify/memory/constitution.md`.
4. Installs every `mcp/<server>/mcp.json` into `.agents/plugins/<server>/` (`plugin.json` + `mcp_config.json`) so Antigravity App, IDE, and CLI can discover and use each MCP server in the repository.
5. Creates `.agent/skills/` and `.agents/skills/` (plus any other active assistant skills directory, e.g., `.claude/skills/`) if they do not already exist and copies all skills from `skills/` into `<skills_dir>/<skill>/`, replacing any prior copy cleanly.

```bash
set -euo pipefail

has_extensions() {
  local dir="$1"
  [ -d "$dir" ] || return 1
  local f
  for f in "$dir"/*/extension.yml; do
    [ -f "$f" ] && return 0
  done
  return 1
}

has_mcp_configs() {
  local dir="$1"
  [ -d "$dir" ] || return 1
  local f
  for f in "$dir"/*/mcp.json; do
    [ -f "$f" ] && return 0
  done
  return 1
}

has_skills() {
  local dir="$1"
  [ -d "$dir" ] || return 1
  local f
  for f in "$dir"/*/SKILL.md; do
    [ -f "$f" ] && return 0
  done
  return 1
}

has_foundry_assets() {
  local dir="$1"
  [ -d "$dir" ] || return 1
  has_extensions "$dir/speckit" \
    && [ -f "$dir/context/AGENTS.md" ] \
    && has_mcp_configs "$dir/mcp" \
    && has_skills "$dir/skills"
}

resolve_skills_dirs() {
  local ai=""
  if [ -f ".specify/init-options.json" ]; then
    ai="$(python3 -c '
import json, sys
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        print(json.load(f).get("ai") or "")
except Exception:
    pass
' ".specify/init-options.json")"
  fi

  echo ".agent/skills"
  echo ".agents/skills"

  case "$ai" in
    agy|codex|amp) ;;
    claude) echo ".claude/skills" ;;
    cursor-agent) echo ".cursor/skills" ;;
    kimi) echo ".kimi/skills" ;;
    trae) echo ".trae/skills" ;;
    gemini)
      if [ -d ".gemini/skills" ]; then
        echo ".gemini/skills"
      fi
      ;;
    *)
      local dir
      for dir in ".claude/skills" ".cursor/skills" ".gemini/skills"; do
        if [ -d "$dir" ]; then
          echo "$dir"
        fi
      done
      ;;
  esac
}

SKILL_FILE="${SKILL_FILE:-}"
if [ -z "$SKILL_FILE" ] || [ ! -f "$SKILL_FILE" ]; then
  for p in \
    "./skills/kubo-init-speckit/SKILL.md" \
    "./.agent/skills/kubo-init-speckit/SKILL.md" \
    "./.agents/skills/kubo-init-speckit/SKILL.md" \
    "./.claude/skills/kubo-init-speckit/SKILL.md" \
    "./.gemini/skills/kubo-init-speckit/SKILL.md" \
    "$HOME/.agents/skills/kubo-init-speckit/SKILL.md" \
    "$HOME/.claude/skills/kubo-init-speckit/SKILL.md" \
    "$HOME/.gemini/antigravity/skills/kubo-init-speckit/SKILL.md"; do
    if [ -f "$p" ]; then
      SKILL_FILE="$p"
      break
    fi
  done
fi

SKILL_FOUNDRY_DIR=""
if [ -n "$SKILL_FILE" ] && [ -f "$SKILL_FILE" ]; then
  RESOLVED_SKILL_FILE="$(readlink -f "$SKILL_FILE" 2>/dev/null || python3 -c 'import pathlib, sys; print(pathlib.Path(sys.argv[1]).resolve())' "$SKILL_FILE")"
  SKILL_FOUNDRY_DIR="$(cd "$(dirname "$RESOLVED_SKILL_FILE")/../.." 2>/dev/null && pwd)"
fi

FOUNDRY_DIR=""
TMP_FOUNDRY=""
cleanup() {
  if [ -n "$TMP_FOUNDRY" ]; then
    rm -rf "$TMP_FOUNDRY"
  fi
}
trap cleanup EXIT

for candidate in \
  "." \
  "$SKILL_FOUNDRY_DIR" \
  "${KUBO_FOUNDRY_DIR:-}"; do
  if [ -n "$candidate" ] && has_foundry_assets "$candidate"; then
    FOUNDRY_DIR="$candidate"
    break
  fi
done

if [ -z "$FOUNDRY_DIR" ]; then
  TMP_FOUNDRY="$(mktemp -d)"
  if GIT_TERMINAL_PROMPT=0 git clone --depth 1 --filter=blob:none --sparse https://github.com/zlgonzalez/kubo-foundry.git "$TMP_FOUNDRY" 2>/dev/null \
    || GIT_TERMINAL_PROMPT=0 git clone --depth 1 --filter=blob:none --sparse git@github.com:zlgonzalez/kubo-foundry.git "$TMP_FOUNDRY" 2>/dev/null; then
    git -C "$TMP_FOUNDRY" sparse-checkout set speckit context mcp skills 2>/dev/null || true
    if has_foundry_assets "$TMP_FOUNDRY"; then
      FOUNDRY_DIR="$TMP_FOUNDRY"
    fi
  fi
fi

if [ -z "$FOUNDRY_DIR" ]; then
  for candidate in \
    "$HOME/kubo-foundry" \
    "$HOME/code/kubo-foundry" \
    "$HOME"/code/*/kubo-foundry \
    "$HOME/Documents/code/kubo-foundry" \
    "$HOME"/Documents/code/*/kubo-foundry \
    "$HOME/Projects/kubo-foundry" \
    "$HOME"/Projects/*/kubo-foundry \
    "$HOME/src/kubo-foundry"; do
    if has_foundry_assets "$candidate"; then
      FOUNDRY_DIR="$candidate"
      break
    fi
  done
fi

if [ -z "$FOUNDRY_DIR" ]; then
  echo "Error: Could not locate kubo-foundry assets (speckit/, context/AGENTS.md, mcp/, skills/)." >&2
  echo "Set KUBO_FOUNDRY_DIR to your local kubo-foundry checkout or push the assets to GitHub." >&2
  exit 1
fi

# 1. Install Spec Kit extensions
for manifest in "$FOUNDRY_DIR"/speckit/*/extension.yml; do
  [ -f "$manifest" ] || continue
  ext_dir="$(dirname "$manifest")"
  ext_id="$(python3 -c '
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"(?m)^extension:\s*\n(?:(?:[ \t]+.*|[ \t]*)\n)*?[ \t]+id:\s*[\"\x27]?([a-z0-9-]+)[\"\x27]?", text)
print(m.group(1) if m else "")
' "$manifest")"
  [ -n "$ext_id" ] || ext_id="$(basename "$ext_dir")"

  installed_dir=".specify/extensions/$ext_id"
  cfg_backup=""
  if [ -d "$installed_dir" ] || grep -q "\"$ext_id\"" .specify/extensions/.registry 2>/dev/null; then
    cfg_backup="$(mktemp -d)"
    if [ -d "$installed_dir" ]; then
      find "$installed_dir" -maxdepth 1 -type f \( -name '*-config.yml' -o -name '*-config.local.yml' \) -exec cp {} "$cfg_backup"/ \;
    fi
    specify extension remove "$ext_id" --force
  fi

  specify extension add --dev "$ext_dir"

  if [ -n "$cfg_backup" ]; then
    if [ -n "$(ls -A "$cfg_backup")" ]; then
      cp "$cfg_backup"/* "$installed_dir"/
    fi
    rm -rf "$cfg_backup"
  fi
done

# 1b. Install blueprint-index extension (pinned release with optional SHA-256 verification)
blueprint_ext_id="blueprint-index"
blueprint_url="${BLUEPRINT_INDEX_URL:-https://github.com/ogil109/spec-kit-blueprint/releases/download/v0.3.0/blueprint.zip}"
blueprint_installed_dir=".specify/extensions/$blueprint_ext_id"
blueprint_cfg_backup=""
if [ -d "$blueprint_installed_dir" ] || grep -q "\"$blueprint_ext_id\"" .specify/extensions/.registry 2>/dev/null; then
  blueprint_cfg_backup="$(mktemp -d)"
  if [ -d "$blueprint_installed_dir" ]; then
    find "$blueprint_installed_dir" -maxdepth 1 -type f \( -name '*-config.yml' -o -name '*-config.local.yml' \) -exec cp {} "$blueprint_cfg_backup"/ \;
  fi
  specify extension remove "$blueprint_ext_id" --force
fi

# Download, optionally verify SHA-256, extract, and install via --dev (works non-interactively with zero TOCTOU)
blueprint_tmp_dir="$(mktemp -d)"
curl -fsSL "$blueprint_url" -o "$blueprint_tmp_dir/blueprint.zip"
if [ -n "${BLUEPRINT_INDEX_SHA256:-}" ]; then
  printf '%s  %s\n' "$BLUEPRINT_INDEX_SHA256" "$blueprint_tmp_dir/blueprint.zip" | shasum -a 256 -c -
fi
python3 -c '
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as zf:
    zf.extractall(sys.argv[2])
' "$blueprint_tmp_dir/blueprint.zip" "$blueprint_tmp_dir/src"
blueprint_manifest="$(find "$blueprint_tmp_dir/src" -maxdepth 2 -name extension.yml -print -quit)"
if [ -z "$blueprint_manifest" ]; then
  echo "Error: extension.yml not found in downloaded blueprint-index archive." >&2
  rm -rf "$blueprint_tmp_dir"
  exit 1
fi
specify extension add --dev "$(dirname "$blueprint_manifest")"
rm -rf "$blueprint_tmp_dir"

if [ -n "$blueprint_cfg_backup" ]; then
  if [ -n "$(ls -A "$blueprint_cfg_backup")" ]; then
    cp "$blueprint_cfg_backup"/* "$blueprint_installed_dir"/
  fi
  rm -rf "$blueprint_cfg_backup"
fi

# 1c. Install official bug extension (Bug Triage Workflow from default catalog)
bug_ext_id="bug"
bug_installed_dir=".specify/extensions/$bug_ext_id"
bug_cfg_backup=""
if [ -d "$bug_installed_dir" ] || grep -q "\"$bug_ext_id\"" .specify/extensions/.registry 2>/dev/null; then
  bug_cfg_backup="$(mktemp -d)"
  if [ -d "$bug_installed_dir" ]; then
    find "$bug_installed_dir" -maxdepth 1 -type f \( -name '*-config.yml' -o -name '*-config.local.yml' \) -exec cp {} "$bug_cfg_backup"/ \;
  fi
  specify extension remove "$bug_ext_id" --force
fi

if [ -n "${BUG_EXT_VERSION:-}" ]; then
  specify extension add "$bug_ext_id" --version "$BUG_EXT_VERSION"
else
  specify extension add "$bug_ext_id"
fi

if [ -n "$bug_cfg_backup" ]; then
  if [ -n "$(ls -A "$bug_cfg_backup")" ]; then
    cp "$bug_cfg_backup"/* "$bug_installed_dir"/
  fi
  rm -rf "$bug_cfg_backup"
fi

# 2. Copy AGENTS.md to target repository root (preserving any existing Canonical Spec-Code Synchronization section)
#    and upsert the Open Feature Spec Synchronization standing rule into .specify/memory/constitution.md
cp -f "$FOUNDRY_DIR/context/AGENTS.md" "./AGENTS.md"

mkdir -p ".specify/memory"
python3 -c '
import pathlib, re, sys

agents_path = pathlib.Path(sys.argv[1])
const_path = pathlib.Path(sys.argv[2])
agents_text = agents_path.read_text(encoding="utf-8")

m = re.search(
    r"(?ms)^# (Open Feature Spec Synchronization[^\n]*\n.*?)(?=^# |\Z)",
    agents_text,
)
if not m:
    sys.exit("Error: Open Feature Spec Synchronization section not found in AGENTS.md")

rule_body = "## " + m.group(1).strip()
start_marker = "<!-- KUBO_SPEC_SYNC_RULE_START -->"
end_marker = "<!-- KUBO_SPEC_SYNC_RULE_END -->"
block = f"{start_marker}\n{rule_body}\n{end_marker}"

if const_path.exists():
    const_text = const_path.read_text(encoding="utf-8")
    pattern = re.compile(re.escape(start_marker) + r".*?" + re.escape(end_marker), re.S)
    if pattern.search(const_text):
        updated = pattern.sub(lambda _: block, const_text, count=1)
    else:
        updated = const_text.rstrip() + "\n\n" + block + "\n"
else:
    updated = "# Project Constitution\n\n" + block + "\n"

const_path.write_text(updated, encoding="utf-8")
' "$FOUNDRY_DIR/context/AGENTS.md" ".specify/memory/constitution.md"

# 3. Install selected MCP servers from mcp/ as Antigravity workspace plugins
#    Database/DBA servers (e.g. risingwave) are opt-in via KUBO_MCP_SERVERS (comma-separated, e.g. "codegraph,risingwave")
#    so static web/frontend repositories are not exposed to unnecessary database credentials or DDL/DML tools.
selected_mcps="${KUBO_MCP_SERVERS:-codegraph}"
for mcp_file in "$FOUNDRY_DIR"/mcp/*/mcp.json; do
  [ -f "$mcp_file" ] || continue
  server_name="$(basename "$(dirname "$mcp_file")")"
  case ",$selected_mcps," in
    *",$server_name,"*) ;;
    *)
      echo "Skipping opt-in MCP server '$server_name' (set KUBO_MCP_SERVERS to include it)"
      continue
      ;;
  esac
  plugin_dir=".agents/plugins/$server_name"
  mkdir -p "$plugin_dir"

  python3 -c '
import json, re, sys

server_name, src_path, plugin_json_path, mcp_config_path = sys.argv[1:5]
plugin_name = re.sub(r"[^a-z0-9-]+", "-", server_name.lower()).strip("-") or server_name

with open(src_path, encoding="utf-8") as f:
    src = json.load(f)

servers = src.get("mcpServers", {})
cleaned_servers = {}
for name, cfg in servers.items():
    if isinstance(cfg, dict):
        cleaned_servers[name] = {k: v for k, v in cfg.items() if k != "type"}
    else:
        cleaned_servers[name] = cfg

with open(mcp_config_path, "w", encoding="utf-8") as f:
    json.dump({"mcpServers": cleaned_servers}, f, indent=2)
    f.write("\n")

plugin_manifest = {
    "name": plugin_name,
    "description": f"Workspace MCP server plugin for {server_name}."
}
with open(plugin_json_path, "w", encoding="utf-8") as f:
    json.dump(plugin_manifest, f, indent=2)
    f.write("\n")
' "$server_name" "$mcp_file" "$plugin_dir/plugin.json" "$plugin_dir/mcp_config.json"
done

# 4. Copy all skills from skills/ to .agent/skills and .agents/skills (plus any other active skills directory)
copied_parents=""
skills_dirs="$(resolve_skills_dirs)"
while IFS= read -r skills_dir; do
  [ -n "$skills_dir" ] || continue
  mkdir -p "$skills_dir"
  dest_parent_real="$(cd "$skills_dir" && pwd -P)"
  already_seen=0
  while IFS= read -r prev_parent; do
    if [ "$prev_parent" = "$dest_parent_real" ]; then
      already_seen=1
      break
    fi
  done <<EOF
$copied_parents
EOF
  if [ "$already_seen" -eq 1 ]; then
    continue
  fi
  if [ -z "$copied_parents" ]; then
    copied_parents="$dest_parent_real"
  else
    copied_parents="$copied_parents
$dest_parent_real"
  fi
  for src_skill_dir in "$FOUNDRY_DIR"/skills/*; do
    [ -d "$src_skill_dir" ] || continue
    [ -f "$src_skill_dir/SKILL.md" ] || continue
    skill_name="$(basename "$src_skill_dir")"
    src_real="$(cd "$src_skill_dir" && pwd -P)"
    dest_real="$dest_parent_real/$skill_name"
    if [ "$src_real" = "$dest_real" ]; then
      continue
    fi
    dest_skill_dir="$skills_dir/$skill_name"
    rm -rf "$dest_skill_dir"
    cp -R "$src_skill_dir" "$dest_skill_dir"
  done
done <<EOF
$skills_dirs
EOF
```

### Step 3: Verify Installation

1. **Spec Kit extensions:** Run `specify extension list` and confirm all extensions from `speckit/` (`speckit-specify`, `speckit-plan`, `speckit-implement`), `blueprint-index`, **and** `bug` are **Enabled**, their hooks (`before_specify`, `after_specify`, `before_plan`, `after_plan`, `before_implement`, `after_implement`, plus any standard hooks declared by `blueprint-index` or `bug`) appear in `.specify/extensions.yml`, and commands/skills (including `speckit-blueprint-index-*` and `speckit-bug-*`) exist in the active agent directory (e.g., `.agent/skills/`, `.agents/skills/`, `.claude/skills/`, `.gemini/commands/`).
2. **`AGENTS.md` and `.specify/memory/constitution.md`:** Confirm `./AGENTS.md` exists at the repository root and matches `context/AGENTS.md`, and confirm `.specify/memory/constitution.md` contains the `Open Feature Spec Synchronization (NON-NEGOTIABLE)` standing rule between `<!-- KUBO_SPEC_SYNC_RULE_START -->` and `<!-- KUBO_SPEC_SYNC_RULE_END -->`.
3. **Antigravity MCP workspace plugins:** Confirm `.agents/plugins/<server>/plugin.json` and `.agents/plugins/<server>/mcp_config.json` exist for each server in `mcp/` (for example `.agents/plugins/codegraph/` and `.agents/plugins/risingwave/`). If the `agy` CLI is installed, validate each plugin:
   ```bash
   for p in .agents/plugins/*/; do
     [ -d "$p" ] && agy plugin validate "$p"
   done
   ```
   *(Note: if a server already exists globally in `~/.gemini/config/mcp_config.json` with the same key, Antigravity may report a name collision or require disabling one copy; also ensure referenced CLI binaries such as `codegraph` and `docker` are on `PATH` for GUI-launched Antigravity sessions, and adjust `RISINGWAVE_CONNECTION_STR` in `.agents/plugins/risingwave/mcp_config.json` if targeting a non-default RisingWave instance.)*
4. **Skills:** Confirm every skill from `skills/` (such as `agy-parallel-review`, `ai-service-annotator`, `kubo-init-speckit`, `kubo-quality-gate`, `kubo-ship-it`, `risingwave`, `risingwave-best-practices`, `speckit-converge`, `speckit-epic-scorer`, and `stitch-replicator`) exists in both `.agent/skills/` and `.agents/skills/` (as well as any other active assistant skills directory, such as `.claude/skills/`, if applicable) and matches `skills/<skill>/`.
