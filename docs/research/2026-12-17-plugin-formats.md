# Plugin format research (2026-12-17)

## Claude Code
Docs: https://code.claude.com/docs/en/plugins/manifest-reference · .../marketplace-reference · .../install · .../cli-reference · .../loading

- Manifest `.claude-plugin/plugin.json`; default dirs `skills/`, `agents/`, `commands/`, `hooks/hooks.json`, `.mcp.json`.
- Component paths may be set in the manifest but must start with `./` and stay **inside the plugin root**. Marketplace installs copy only the plugin folder, so a skills folder shared across plugins does not work.
- Marketplace `.claude-plugin/marketplace.json`; sources: relative path, `github`, `git-subdir`, `url`, `npm`.
- Scopes: `claude plugin install <p>@<m> [--scope user|project|local]` → `enabledPlugins` in `~/.claude/settings.json`, `.claude/settings.json`, `.claude/settings.local.json`. Marketplace declared via `extraKnownMarketplaces` (`marketplace add --scope project`).
- Update: `claude plugin update <p>@<m>`; manifest `version` pins users; auto-update off by default for third-party marketplaces.
- Hooks get `CLAUDE_PLUGIN_ROOT`, `CLAUDE_PLUGIN_DATA`, `CLAUDE_PROJECT_DIR`.

## Codex CLI
Docs: https://developers.openai.com/plugins/build/plugins · https://learn.chatgpt.com/docs/plugins · https://learn.chatgpt.com/docs/hooks · https://learn.chatgpt.com/docs/build-skills
Source: openai/codex @ 3d8a2ffb, `codex-rs/` (`core-plugins/src/marketplace.rs`, `core-plugins/src/loader.rs`, `plugin-materialization/src/manifest.rs`, `hooks/src/engine/discovery.rs`, `cli/src/plugin_cmd.rs`, `cli/src/marketplace_cmd.rs`, `features/src/lib.rs`)

- Commands: `codex plugin marketplace add owner/repo [--ref]`, `marketplace upgrade|list|remove`; `codex plugin add <p>@<m>`, `codex plugin remove <p>@<m>`. No `plugin update` command (upgrade marketplace, then add again; unverified).
- Marketplace file probed in order: `.agents/plugins/marketplace.json`, `.agents/plugins/api_marketplace.json`, **`.claude-plugin/marketplace.json`**, `.cursor-plugin/marketplace.json`. Relative `./plugins/x` sources resolve from the repo root.
- Plugin manifest probed: `.codex-plugin/plugin.json`, then **`.claude-plugin/plugin.json`**, then `.cursor-plugin/plugin.json`; or the portable "Agent Plugins" `plugin.json` at plugin root (docs now recommend it). Keys: `name`, `version`, `description`, `skills`, `hooks`, `mcpServers`, `apps`, `interface`. Defaults: `skills/`, `hooks/hooks.json`, `.mcp.json`.
- **Hooks: yes.** Plugin hooks are loaded (the `plugin_hooks` flag is removed, `hooks` feature stable and on). Same JSON shape as Claude. Commands get `PLUGIN_ROOT` and `CLAUDE_PLUGIN_ROOT`. Each hook must be trusted by the user in `/hooks`, and again after any change.
- Codex tool names differ from Claude's (shell, apply_patch, …), so Claude matchers like `Read|Edit|Write` do not match.
- **Agents: no** (only from `~/.codex/agents` or `<repo>/.codex/agents`, TOML). **Commands:** `commands/*.md` are converted to skills at install (legacy format only).
- Scope: plugins install per user; no `--scope`. Project: repo marketplace auto-discovered; `[plugins."p@m"] enabled = true` in a trusted `.codex/config.toml` (whether that alone installs it: unverified).
- Skills: user `~/.agents/skills` (and legacy `~/.codex/skills`), repo `.agents/skills`. SKILL.md reads `name`, `description`; unknown frontmatter keys are ignored.

## What this means for the existing plugins
| | Claude | Codex |
|---|---|---|
| todo: `capture` skill | ✓ | ✓ (runs its fallback path; no mod) |
| todo: mod (`mod.js`, `modules` key) | ✓ | ✗ |
| todo: SessionStart / PreToolUse hooks | ✓ | partial: needs Codex matchers, user trust |
| skim: `reading-large-files` skill | ✓ | ✓ |
| skim: read guard hook | ✓ | partial: needs Codex tool matchers |
| skim: `bulk-reader` Haiku agent | ✓ | ✗ |
| skim: `report` skill (reads Claude logs) | ✓ | ✗ |

Key consequence: Codex already reads `.claude-plugin/` files, so a Codex user could add today's repo unchanged — and would get Claude-only hooks too. A `.codex-plugin/plugin.json` per plugin lets us point Codex at its own hook file (or none).

## Prior art
- obra/superpowers and addyosmani/agent-skills: both are **one plugin at the repo root** with side-by-side `.claude-plugin/plugin.json` and `.codex-plugin/plugin.json`, a shared `skills/`, and two marketplace files: `.claude-plugin/marketplace.json` and `.agents/plugins/marketplace.json` (Codex entry adds `policy` + `category`).
- superpowers' Codex manifest sets `"skills": "./skills/"` and `"hooks": {}` — explicitly keeping Claude hooks off in Codex. Per-harness hook files sit side by side (`hooks/hooks.json`, `hooks/hooks-cursor.json`).
- superpowers rule: skills name actions ("read a file", "dispatch a subagent"), never tool names; per-harness tool maps live in `references/<harness>-tools.md`. Its `docs/porting-to-a-new-harness.md` also forbids editing users' config files — everything ships through the harness's installer.
- agent-skills CI checks that manifest versions agree across harnesses (`scripts/validate-versions.js`), and documents setup per harness under `docs/<harness>-setup.md`.
- Both Codex manifests carry an `interface` block (displayName, shortDescription, category, capabilities, defaultPrompt).
