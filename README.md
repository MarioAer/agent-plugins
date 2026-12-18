# agent-plugins

Plugins for coding agents: skills, hooks and agents you install one at a time, through each tool's own plugin marketplace. **Claude Code** and **Codex** are supported; any tool that reads `SKILL.md` skills can use the skills. Each plugin lives under `plugins/<name>/` with its own README, license, tests and docs.

| Plugin | What it does | Claude Code | Codex |
|---|---|---|---|
| [todo](plugins/todo) | Capture deferred tasks mid-session into an untracked project todo list without interrupting the current task. | ✓ | partial: add, list and done through the skill; no mod, hooks or session ownership |
| [skim](plugins/skim) | Keep bulk file contents out of the main model's context: a read guard that teaches outlining first, and a Haiku worker for what still needs the whole file. | ✓ | partial: the `reading-large-files` skill only; its hand-off to the `bulk-reader` worker exists only in Claude Code |

Codex runs only the plugins' skills for now. Codex plugins cannot ship agents, and the hooks are written for Claude Code's tools; each plugin's README says what is missing and why.

## Claude Code

Add the marketplace once, then install the plugins you want:

```
/plugin marketplace add MarioAer/agent-plugins
/plugin install todo@agent-plugins
/plugin install skim@agent-plugins
```

From a shell: `claude plugin marketplace add MarioAer/agent-plugins`, then `claude plugin install <plugin>@agent-plugins`. Run `/reload-plugins` to apply changes in a running session.

**Scope.** `--scope` decides where the plugin is enabled:

| Scope | Command | Written to | For |
|---|---|---|---|
| user (default) | `claude plugin install <plugin>@agent-plugins` | `~/.claude/settings.json` | you, in every project |
| project | `claude plugin install <plugin>@agent-plugins --scope project` | `.claude/settings.json` (commit it) | everyone working in this repository |
| local | `claude plugin install <plugin>@agent-plugins --scope local` | `.claude/settings.local.json` (not committed) | you, in this repository only |

To set up a repository for a team, also declare the marketplace there: `claude plugin marketplace add MarioAer/agent-plugins --scope project`. Teammates who trust the folder are then prompted to install the marketplace and the enabled plugins.

**Update:** `claude plugin update <plugin>@agent-plugins`, or turn on auto-update for the marketplace in `/plugin`. **Remove:** `claude plugin uninstall <plugin>@agent-plugins` (add the same `--scope` you installed with).

## Codex

Add the marketplace once, then install the plugins you want:

```
codex plugin marketplace add MarioAer/agent-plugins
codex plugin add todo@agent-plugins
codex plugin add skim@agent-plugins
```

In the interactive Codex, `/plugins` lists them; Space turns an installed plugin on or off.

**Scope.** Codex installs plugins for your user only: `codex plugin add` has no project scope, and a repository's config cannot install a plugin. A repository can turn an installed plugin off for itself in its `.codex/config.toml` (Codex reads it only in trusted projects):

```toml
[plugins."todo@agent-plugins"]
enabled = false
```

**Update:** `codex plugin marketplace upgrade agent-plugins` fetches the marketplace and moves installed plugins to the new version. **Remove:** `codex plugin remove <plugin>@agent-plugins`.

## Other tools

Tools that read Agent Skills (`SKILL.md` folders) can use a plugin's skills directly: copy or link `plugins/<plugin>/skills/<skill>/` into `~/.agents/skills/` (your user) or `.agents/skills/` (one repository).

## Plugins

Each plugin has its own README with usage, permissions and design notes:

- [todo](plugins/todo/README.md)
- [skim](plugins/skim/README.md)

## Repository layout

```
.claude-plugin/marketplace.json   the Claude Code marketplace; every plugin is a local source under plugins/
.agents/plugins/marketplace.json  the Codex marketplace; lists the same plugins (tests/validate.sh checks)
plugins/<name>/                   what an install copies: manifests, README, LICENSE, components
plugins/<name>/.claude-plugin/    the Claude Code manifest: the source of name, version and description
plugins/<name>/.codex-plugin/     the Codex manifest: same name, version, description; skills only, hooks {}
plugins/<name>/tests/run.sh       unit suite, no API calls; run by tests/unit.sh and CI
plugins/<name>/tests/e2e.sh       behavioral scenarios that call the Claude API; manual (where present)
plugins/<name>/docs/              reference docs for that plugin (where present)
plugins/<name>/evals/             the plugin's `claude plugin eval` suite (where present)
tests/                            repository-wide checks
mise.toml, mise.lock, .mise/tasks dev tools and tasks (see Development)
```

## Development

Tools and tasks come from [mise](https://mise.jdx.dev). Once per clone:

```
mise run setup    # installs the pinned tools (mise.lock) and a git pre-commit hook running lint + validate
```

| Task | Purpose |
|---|---|
| `mise run check` | Everything CI runs: `lint`, `validate` and `test`. |
| `mise run lint` | ShellCheck and an shfmt check over every shell script (`mise run fmt` rewrites them; style in `.editorconfig`). |
| `mise run validate` | `tests/validate.sh`: structural tests over the marketplace and every plugin: manifests, names, frontmatter, hooks, README, licenses, `claude plugin validate --strict`. |
| `mise run test` | `tests/unit.sh`: runs every `plugins/<name>/tests/run.sh`. For the todo mod, that runs store and pure-function tests under Bun (`tests/mod/`) and the hook and UI tests on the engine's kit (`tests/kit/`). |
| `mise run test:e2e <plugin> [scenario…]` | Headless behavioral scenarios for one plugin (where present). Calls the Claude API; not run in CI. |
| `mise run eval:skim [case]` | skim's eval suite, with and without the plugin. Calls the Claude API; not run in CI. |
| `mise run bump <plugin> <patch\|minor\|major>` | Raises the plugin's `version` in both manifests. |
| `mise run release <plugin>` | Tags the plugin's current version on `main` (see Releasing). |

Python is pinned to 3.9, the oldest `python3` the hooks support, so tests catch syntax only newer versions accept. `claude` and `gh` are pinned only inside the tasks that need them, so your own installs are never shadowed. Renovate keeps the pins and `mise.lock` current.

Load a working copy without installing: `claude --plugin-dir ./plugins/<name>`.

Adding a plugin: create `plugins/<name>/` with `.claude-plugin/plugin.json`, `.codex-plugin/plugin.json`, `README.md`, `LICENSE` and `tests/run.sh`, add an entry to both marketplaces, add the install lines above. Skills name actions ("read the file"), not one tool's names, so they work in both harnesses. `tests/validate.sh` reports anything missing.

### Releasing

A plugin's `version` in `plugin.json` pins installed users to that version: they receive changes only after it is raised. For every change that users should receive:

1. Raise the version in the same pull request: `mise run bump <plugin> <level>`.
2. After the squash merge, on an up-to-date `main`: `mise run release <plugin>`. It refuses unless the tree is clean, `main` matches `origin/main`, CI passed on that commit and the tag is new, then pushes a signed `<plugin>-v<version>` tag.
3. The `release` workflow checks the tag against `plugin.json` and `main`, runs `mise run check`, and publishes the GitHub release with notes generated since the plugin's previous tag.

Each plugin is versioned and released independently.

## Security

See [SECURITY.md](SECURITY.md) for supported versions and private vulnerability reporting.

## License

The repository and every plugin are [MIT](LICENSE). Each plugin also ships its own copy in `plugins/<name>/LICENSE`, because an install copies only the plugin directory.
