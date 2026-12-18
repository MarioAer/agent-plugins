# agent-plugins: a harness-agnostic plugin marketplace

Status: approved layout, 2026-12-17. Research with links: `research-findings.md` (to be committed as `docs/research/2026-12-17-plugin-formats.md`).

## Intent
Replace `MarioAer/claude-plugins` with a public repo, `MarioAer/agent-plugins`, that shares plugins (skills, hooks, agents, commands). Anyone can install them one at a time, at user or project scope, through each harness's own marketplace. Claude Code and Codex come first. Any other tool that reads `SKILL.md` is a bonus.

## Goals
- One folder per plugin serves both harnesses. Skills live once.
- Claude Code: `claude plugin marketplace add MarioAer/agent-plugins`, then `claude plugin install <p>@agent-plugins [--scope user|project|local]`.
- Codex: `codex plugin marketplace add MarioAer/agent-plugins`, then `codex plugin add <p>@agent-plugins`. Project scope comes from a trusted `.codex/config.toml` entry `[plugins."<p>@agent-plugins"] enabled = true`. Whether that entry alone installs the plugin is unverified, so check it in the release step and document what actually happens.
- CI keeps the two harnesses from drifting apart.
- The security baseline of the user's public repos is in place before any content lands.

## Non-goals
- A custom installer, or git hooks that install anything.
- Codex hooks and agents (a later phase).
- Harnesses beyond Claude Code and Codex.
- Carrying over git history or tags (fresh start; the old repo keeps them once archived).

## Anti-goals
- Personal or work data in files, commits or history: customer names, credentials, internal hostnames, work emails.
- Claude-only behaviour (hooks, the mod, agents) loading in Codex.
- Editing users' config files. Everything ships through the harness's installer.

## Approaches considered
1. **Two manifests side by side in each plugin folder, two marketplace files (chosen).** This is the pattern obra/superpowers and addyosmani/agent-skills use, applied inside each `plugins/<name>/`. Claude installs copy only the plugin folder, so shared content must live inside it.
2. **Let Codex read `.claude-plugin/` as is (rejected).** Codex loads `.claude-plugin/plugin.json` and its default `hooks/hooks.json`, so Claude hooks with Claude tool matchers would load in Codex.
3. **Portable root `plugin.json` (Agent Plugins schema) (rejected for now).** Claude Code does not read it, and neither reference repo uses it yet. Revisit when Claude Code supports it.

## Decided
- **Names:** repo `MarioAer/agent-plugins`, marketplace `agent-plugins` in both harnesses. `todo@marioaer-plugins` becomes `todo@agent-plugins`.
- **History:** fresh repo. The current tree of `claude-plugins` is copied in as content, without history.
- **Old repo:** after installs are verified in both harnesses, merge a README notice into `claude-plugins` through a PR, then archive it. Archive `agent-dotfiles` too. It holds nothing to migrate: empty skills/agents/commands placeholders, an example hook, and an installer plus git hooks, both of which are ruled out. Each step needs the user's confirmation.
- **Codex scope:** skills only. Each `.codex-plugin/plugin.json` sets `"skills": "./skills/"` and `"hooks": {}`.
- **todo in Codex:** all modes work: add (by the user or the agent), list, done and review. The user asks in plain words or with `$capture`. Codex gives the skill no typed `/todo`, no `$ARGUMENTS` and no session id, so the skill's routing must also work from a plain request. Items added in Codex get no session owner: the owner field is left out, and the list shows them as unowned. Claude keeps its current routing, markers and ownership.
- **todo's skill becomes harness-neutral:** no `${CLAUDE_SKILL_DIR}` and no tool names (`AskUserQuestion`, `Read`, `Edit`, …). Write actions instead ("the file `fallback.md` in this skill's folder", "ask the user", "read the file"). Behaviour in Claude Code must not change: the existing todo tests and e2e scenarios must still pass.

## Layout
```
.claude-plugin/marketplace.json     name "agent-plugins", owner, plugins[] with ./plugins/<name>
.agents/plugins/marketplace.json    name "agent-plugins", interface.displayName, the same plugins with
                                    policy {installation: AVAILABLE, authentication: ON_INSTALL}, category
plugins/<name>/
  .claude-plugin/plugin.json        source of truth for name, version, description
  .codex-plugin/plugin.json         same name, version, description; skills, "hooks": {}, interface{}
  skills/                           shared
  hooks/hooks.json, hooks/*.sh      Claude only
  agents/, mod files, types/        Claude only
  README.md                         includes a support table (Claude / Codex: ✓, partial, ✗)
  LICENSE (MIT), tests/run.sh, docs/, evals/ as today
tests/validate.sh                   existing checks + the new ones below
.github/workflows/validate.yml, release.yml, CODEOWNERS
SECURITY.md, LICENSE, README.md, renovate.json, mise.*, .mise/tasks
docs/research/                      the research findings
```

## Support at launch
| Plugin | Claude Code | Codex |
|---|---|---|
| todo | ✓ (skill, mod, hooks) | partial: every mode through the `capture` skill; no mod, hooks or session ownership |
| skim | ✓ (skills, read guard, bulk-reader agent) | partial: `reading-large-files`; `report` reads Claude session logs and does not work |

skim's `report` skill would show up in Codex but do nothing useful. Exclude it from Codex by pointing the Codex manifest `skills` at an explicit list of folders, or say in the README that it does nothing in Codex. Builder's call, as long as the README table matches.

## New validation checks (tests/validate.sh)
- Both marketplace files exist and parse, and they have the same `name` and the same set of plugin names and sources.
- Every plugin has both manifests, and they agree on `name`, `version` and `description`.
- Each marketplace entry's description equals its plugin's manifest description. (Today skim's marketplace description differs from its `plugin.json`; fix that.)
- The Codex manifest sets `hooks` to `{}` (until Codex hooks are in scope), and its `skills` path exists.
- README documents the install lines for both harnesses, for every plugin.
- `claude plugin validate --strict` still runs. If a Codex validator exists in the pinned Codex CLI, run it as well; otherwise skip it with a message.

## Security baseline (applied before the first content PR)
- Ruleset `protect-main` on the default branch: no deletion, no force push, linear history, PRs required with squash merge only, 0 approvals, review threads resolved, stale reviews dismissed, required check `validate` (strict), no bypass actors.
- Squash merge only, delete branch on merge.
- Dependabot alerts and security updates on. Secret scanning and push protection on. Private vulnerability reporting on.
- Actions: default workflow permissions read, PR approval by Actions off, actions pinned by SHA.
- Files: `SECURITY.md` (it now names Codex too), `LICENSE`, `CODEOWNERS` (`* @MarioAer`). `renovate.json` gains a 7-day `minimumReleaseAge` (missing today). The Renovate app must cover the new repo.
- Copy the ruleset JSON from `claude-plugins` (`gh api repos/MarioAer/claude-plugins/rulesets/<id>`) rather than retyping it.
- Bootstrap: create the repo with a GitHub-generated README so `main` exists. Apply the settings and ruleset. All content then arrives through a PR from a feature branch.

## Privacy
- Manifests and the marketplace `owner` use the GitHub handle (`MarioAer`) and profile URL, not a full name or an email.
- Commits use the GitHub noreply email.
- The LICENSE files keep the copyright holder's full name. That is the only place the name may appear, so the scan allow-lists it in `LICENSE` files only.
- Before the repo goes live, scan the content for internal hostnames, work domains, customer names and secrets (gitleaks or a grep, plus the secret scanning results).

## Release and verification
- Next versions: todo 0.10.0, skim 0.2.0 (minor bumps for Codex support). Tags `<plugin>-v<version>` through the existing release workflow and `mise run release`.
- Verify after release, and record the results in the PR or an issue:
  - Claude: install each plugin at user, project and local scope from `MarioAer/agent-plugins`; check the skill is listed and the hooks fire.
  - Codex: add the marketplace, `codex plugin add` each plugin, check the skills are listed and no hooks registered. Test project scope with `.codex/config.toml`.

## Docs
- Root README:
  - a support table per plugin;
  - install, update and remove commands for each harness;
  - how to choose user or project scope;
  - a migration section for `claude-plugins` users: `claude plugin marketplace remove marioaer-plugins`, then add `MarioAer/agent-plugins` and install `<p>@agent-plugins`.
- Plugin READMEs: update the install lines, add the support table.
- The `claude-plugins` README gets a notice modelled on the archived `claude-skim` one.

## Left to the builder
- The Codex `interface` content (displayName, shortDescription, category, capabilities).
- How `report` is kept out of Codex (see above).
- How to structure the validate.sh changes.
- Whether the Codex CLI gets pinned in mise for CI.
