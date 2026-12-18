# agent-plugins Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Publish `MarioAer/agent-plugins`, one public marketplace that installs `todo` and `skim` in both Claude Code and Codex, then retire `claude-plugins` and `agent-dotfiles`.

**Architecture:**
- The current tree of `claude-plugins` is copied into a fresh repo that already has the security baseline.
- Each `plugins/<name>/` gets a second manifest, `.codex-plugin/plugin.json`. It exposes skills only and sets `"hooks": {}`.
- A second marketplace file, `.agents/plugins/marketplace.json`, mirrors `.claude-plugin/marketplace.json`.
- `tests/validate.sh` checks that the two harnesses agree.
- todo's skill text becomes harness-neutral, so all of its modes work in Codex without the mod or hooks.

**Tech Stack:** bash, jq, python3 3.9 (validate.sh), Bun (todo mod tests), mise, GitHub Actions, gh CLI, Claude Code CLI 2.1.331, Codex CLI (0.178.0 locally).

**Spec:** `docs/superpowers/specs/2026-12-17-agent-plugins-design.md`. Research: `research-findings.md` (committed as `docs/research/2026-12-17-plugin-formats.md`).

## Global Constraints

- Repo `MarioAer/agent-plugins`, public. Marketplace name `agent-plugins` in both marketplace files. Install IDs are `<plugin>@agent-plugins`.
- Never push to `main`. Everything goes through a feature branch and a squash-merged PR. Required check: `validate`.
- **Ask the user first, every time,** before you create, change settings on, archive or rename any repo. The same goes for merging a PR, pushing a tag, and anything else visible to the public.
- Privacy:
  - Manifests and the marketplace `owner` use `{"name": "MarioAer", "url": "https://github.com/MarioAer"}`.
  - Commits use the user's GitHub noreply email.
  - The user's full name may appear only in `LICENSE` files.
  - No customer names, credentials, internal hostnames or work domains anywhere.
- Codex manifests set `"hooks": {}` and point `skills` only at skills that work in Codex.
- Versions: todo `0.10.0`, skim `0.2.0`. In each plugin, both manifests and both marketplace entries carry the same name, version and description.
- Actions stay pinned by commit SHA. Workflow `permissions: contents: read` unless a job needs more.
- Claude Code behaviour of todo and skim must not change. The existing unit tests and todo's e2e scenarios must pass.
- `gh` and `git` calls to github.com fail TLS verification inside the sandbox. Run them unsandboxed (with the permission prompt). Signed tags need the user's signing key, so the user pushes release tags themself.

## Review Focus

1. **A plugin without `.codex-plugin/plugin.json`:** Codex falls back to `.claude-plugin/plugin.json` and loads Claude hooks. Expect validate to fail (check C17 in Task 2).
2. **The two marketplace files drift** (a plugin missing from one, or different names or sources). Codex reads `.agents/` before `.claude-plugin/`, so a Codex user would see a different list. Expect validate to fail (C16, Task 2).
3. **A todo item added in Codex has no `session:` field.** The Claude mod and the fallback must list it under Other sessions as `unknown session` and never crash. Pin this with a fixture test in Task 4.
4. **skim's `report` skill shows up in Codex,** where it reads Claude logs and does nothing useful. Expect it to be absent from the Codex `skills` list (C18, Task 2) and from `codex` skill listing (Task 7).
5. **A literal `$ARGUMENTS` in Codex,** which does not substitute it. The skill must treat the user's latest message as the request. Pin this with a Codex scenario in Task 4 ("add X to my todo list" adds X).

---

### Task 0: Create the repo and apply the security baseline (admin, needs confirmation)

**Files:** none (GitHub settings only). Record the commands and outputs in `$SCRATCH/baseline.log`.

**Interfaces:**
- Produces: an empty public repo `MarioAer/agent-plugins` whose `main` holds only the GitHub-generated README, with every baseline setting equal to `claude-plugins`.

- [ ] **Step 1:** Ask the user to confirm: "Create the public repo MarioAer/agent-plugins and apply the baseline settings?" Stop until they say yes.
- [ ] **Step 2:** `gh repo create MarioAer/agent-plugins --public --add-readme --description "Plugins for Claude Code and Codex: skills, hooks and agents, installed through each harness's own marketplace"`
- [ ] **Step 3: Repo options.** `gh api -X PATCH repos/MarioAer/agent-plugins` with:
  - `allow_squash_merge=true`, `allow_merge_commit=false`, `allow_rebase_merge=false`, `delete_branch_on_merge=true`;
  - `security_and_analysis[secret_scanning][status]=enabled`;
  - `security_and_analysis[secret_scanning_push_protection][status]=enabled`.
- [ ] **Step 4: Security features.**
  - `gh api -X PUT repos/MarioAer/agent-plugins/vulnerability-alerts`
  - `gh api -X PUT repos/MarioAer/agent-plugins/automated-security-fixes`
  - `gh api -X PUT repos/MarioAer/agent-plugins/private-vulnerability-reporting`
  - `gh api -X PUT repos/MarioAer/agent-plugins/actions/permissions/workflow -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false`
- [ ] **Step 5: Ruleset.**
  - Export it: `gh api repos/MarioAer/claude-plugins/rulesets --jq '.[]|select(.name=="protect-main").id'`, then `gh api repos/MarioAer/claude-plugins/rulesets/<id>`.
  - Remove `id`, `source`, `source_type`, `node_id`, `_links`, `created_at`, `updated_at` and `current_user_can_bypass`, and replace any `integration_id` in the required check with `null`.
  - POST the result to `repos/MarioAer/agent-plugins/rulesets`.
- [ ] **Step 6: Verify.** Run the same read commands used on `claude-plugins` against both repos and diff them:
  - `gh api repos/R --jq '{allow_squash_merge,allow_merge_commit,allow_rebase_merge,delete_branch_on_merge,security_and_analysis}'`
  - the ruleset `rules` and `conditions`
  - `actions/permissions/workflow`
  - `private-vulnerability-reporting`
  - `vulnerability-alerts` (expect 204)

  Expected: no differences apart from the repo name.

### Task 1: Import the content on a feature branch

**Files:**
- Copy: the whole tree of `claude-plugins@main` (`git archive`), without `.git`.
- Create: `CODEOWNERS` (`* @MarioAer`) at `.github/CODEOWNERS`; `docs/research/2026-12-17-plugin-formats.md` (from `research-findings.md`); the spec and this plan under `docs/superpowers/`.
- Modify:
  - every `claude-plugins` URL → `agent-plugins`;
  - every `marioaer-plugins` → `agent-plugins`;
  - `owner` and `author` in both `plugin.json` files and the marketplace → the handle object;
  - `renovate.json`: add `"minimumReleaseAge": "7 days"` at the top level;
  - `SECURITY.md`: the advisory URL, and add "your Codex version (`codex --version`)" next to the Claude version;
  - `README.md`: title `# agent-plugins` (the full docs come in Task 5).

**Interfaces:**
- Consumes: the repo from Task 0.
- Produces: branch `feat/import` in a clone at `$WORK/agent-plugins`, where `mise run check` passes. This is the base for Tasks 2–5.

- [ ] **Step 1:** Clone `MarioAer/agent-plugins`, `git switch -c feat/import`, and set `git config user.email` to the user's GitHub noreply address (ask the user for it, or read it with `gh api user --jq '.id,.login'` → `<id>+<login>@users.noreply.github.com`).
- [ ] **Step 2:** Copy the tree, merging the README over the generated one, then make the changes listed under Files.
- [ ] **Step 3: Privacy scan.**
  - Run `git grep -nIiE 'claude-plugins|marioaer-plugins'`. Expect hits only in migration text, which comes in Task 5. Right now, expect none.
  - Run `git grep -nIiE '<full name>|<work terms>|@[a-z0-9-]+\.(com|net|de|io)\b' -- ':!LICENSE' ':!**/LICENSE'`. Expect no hits other than `noreply` addresses and public doc URLs.
  - Run `gitleaks dir .` if it's available; otherwise skip it and note that it was skipped.
- [ ] **Step 4:** Run `mise install && mise run check`. Expected: all PASS; C11 now looks for `@agent-plugins`.
- [ ] **Step 5:** `git commit -m "import plugins from claude-plugins"`.

### Task 2: Validation checks for two harnesses (they fail first)

**Files:**
- Modify: `tests/validate.sh` (new checks C16–C20).
- Test: `tests/validate.sh` itself, plus a throwaway broken copy for the negative cases.

**Interfaces:**
- Produces:
  - Constant `CODEX_MARKETPLACE=".agents/plugins/marketplace.json"`.
  - Checks:
    - **C16:** both marketplaces have the same `name` and the same set of `{name, source}`.
    - **C17:** each plugin has `.codex-plugin/plugin.json`, and its `name`, `version` and `description` equal the Claude manifest's.
    - **C18:** the Codex manifest has `hooks == {}` and every `skills` path exists and starts with `./`. For skim, `report` is not included.
    - **C19:** each entry's `description` in both marketplaces equals the plugin's manifest description.
    - **C20:** the Codex marketplace entries carry `policy.installation`, `policy.authentication` and `category`.
  - C11 is extended: the README contains `codex plugin marketplace add MarioAer/agent-plugins`, and `codex plugin add <p>@agent-plugins` for every plugin.

- [ ] **Step 1:** Add C16–C20 and the C11 extension. Also add C21, alongside C9: if `codex` is on PATH and offers a plugin validate command (check `codex plugin --help`), run it on each plugin. Otherwise `skip C21 "no codex validator"`. Codex is not pinned in mise for CI.
- [ ] **Step 2:** Run `VALIDATE_SKIP_CLI=1 bash tests/validate.sh`. Expected: FAIL on C16 (no Codex marketplace) and C17 (no Codex manifests). C19 fails for skim (its marketplace description differs from `plugin.json`). The C11 Codex lines fail.
- [ ] **Step 3:** Prove each new check bites. In a temporary copy, create the passing state from Task 3 by hand, then break one thing per run:
  - remove one Codex manifest (C17 fails);
  - change one version (C17);
  - set `hooks` to `{"x":1}` (C18);
  - add `./skills/report/` to skim's Codex manifest (C18);
  - drop one plugin from the Codex marketplace (C16).

  Each must print exactly that FAIL. You can skip this step if Task 3 lands in the same session and you break the real files there instead.
- [ ] **Step 4:** Commit: "validate: require agreeing Claude and Codex manifests and marketplaces".

### Task 3: Codex marketplace and manifests

**Files:**
- Create: `.agents/plugins/marketplace.json`, `plugins/todo/.codex-plugin/plugin.json`, `plugins/skim/.codex-plugin/plugin.json`.
- Modify:
  - `.claude-plugin/marketplace.json`: skim's description becomes the `plugin.json` text; marketplace `description` becomes "Plugins for Claude Code and Codex by MarioAer";
  - both `.claude-plugin/plugin.json` files: versions `0.10.0` and `0.2.0`.

**Interfaces:**
- Consumes: C16–C20 from Task 2.
- Produces:
  - Codex marketplace: `{"name":"agent-plugins","interface":{"displayName":"Agent Plugins"},"plugins":[{"name":"todo","source":"./plugins/todo","policy":{"installation":"AVAILABLE","authentication":"ON_INSTALL"},"category":"Productivity","description":…}, …skim]}`.
  - Codex manifests: the same `name`, `version`, `description`, `author`, `homepage`, `repository`, `license` and `keywords` as the Claude manifest, plus `"hooks": {}` and `interface` {displayName, shortDescription, developerName "MarioAer", category "Productivity", capabilities ["Read","Write"]}.
    - todo: `"skills": "./skills/"`.
    - skim: `"skills": ["./skills/reading-large-files/"]`.

- [ ] **Step 1:** Write the three files and the edits.
- [ ] **Step 2:** Run `mise run check`. Expected: all PASS, including C9 (`claude plugin validate --strict` still accepts each plugin when `.codex-plugin/` is present).
- [ ] **Step 3: Codex load check.** Run `codex plugin marketplace add "$PWD"`, then `codex plugin add skim@agent-plugins` and `codex plugin add todo@agent-plugins` (in a throwaway `CODEX_HOME=$(mktemp -d)` copied from `~/.codex` with auth only, or ask the user to run them). Then run `codex plugin list --json`. Expected:
  - both plugins listed;
  - the skills `capture` and `reading-large-files` present, and `report` absent;
  - `/hooks` shows no hooks from these plugins.
  - Afterwards, remove the marketplace again.
- [ ] **Step 4:** Commit: "add Codex marketplace and manifests; todo 0.10.0, skim 0.2.0".

### Task 4: Make todo's skill harness-neutral and working in Codex

**Files:**
- Modify: `plugins/todo/skills/capture/SKILL.md`, `fallback.md`, `review.md`.
- Create: `plugins/todo/tests/neutral.sh` (called from `tests/run.sh`).
- Test: `plugins/todo/tests/mod/fixtures.test.mjs` (or the render test) for the unowned item; `tests/scenarios.md` gains Codex scenarios.

**Interfaces:**
- Consumes: the item format of `hooks/store.js` `META` (unchanged). Items with no `session:` render as Other sessions / `unknown session`.
- Produces: skill text that names actions, not tools. The mod and its markers (`TODO_ADDED` …) are unchanged.

Decisions:
- References to helper files read "the file `fallback.md` in this skill's folder" (the same for `review.md`). Remove `${CLAUDE_SKILL_DIR}` entirely.
- Tool names become actions:
  - `Read` tool → "read the file";
  - `Write`/`Edit` → "create the file" / "edit the file in place";
  - `Bash` → "run the shell command";
  - `AskUserQuestion` → "ask the user, offering the choices".

  The existing constraint "one command per call, no pipes" stays, worded neutrally.
- Section 1 routing: user-initiated means the user typed `/todo` (Claude) **or** asked in their latest message to add to, list, close or review the todo list (any harness).
  - The argument is `$ARGUMENTS` when it was substituted.
  - If it still reads literally as `$ARGUMENTS` or is missing, derive the argument from the user's request: "add X" → `X`, "show my todos" → `list`, "mark X done" → `done X`, "review todos" → `review`.
- Without a `Todo session:` line, nothing is "mine", items carry no `session:`, and List shows them under Other sessions. This is already the documented fallback; keep it.
- The self-initiated marker stays `by: claude`, because the `META` regex fixes that literal. Document in the README that it means "added by the agent" in any harness.

- [ ] **Step 1: Failing test.** `tests/neutral.sh` fails when `skills/capture/*.md` matches `CLAUDE_SKILL_DIR`, or a tool name as a word followed by " tool" or in backticks (`Read`, `Write`, `Edit`, `Bash`, `AskUserQuestion`, `Skill`). One exception: the line describing the mod's own Skill call may name the Claude-only path, marked "(Claude Code)". Wire it into `tests/run.sh`.
- [ ] **Step 2:** Run `bash plugins/todo/tests/run.sh`. Expected: FAIL in neutral.sh, listing the current hits.
- [ ] **Step 3: Failing test.** Add a fixture `- [ ] codex item (2026-12-17, by: claude)` and assert that the render puts it in `Other sessions` with origin `unknown session`. It may already pass; if so, keep it as a guard.
- [ ] **Step 4:** Rewrite the three files per the decisions. Keep `agreement.test.mjs` passing: it checks the skill text against the mod, so update both sides only where that test requires it.
- [ ] **Step 5:** Run `mise run check`. Expected: all PASS.
- [ ] **Step 6: Claude behaviour unchanged.** Run `mise run test:e2e todo`. Expected: every scenario passes, as on `main` of `claude-plugins`. This calls the Claude API, so ask the user before running it.
- [ ] **Step 7: Codex scenarios.** Add these to `tests/scenarios.md` and run them with `codex exec` in a temp git repo with the plugin installed (Task 3, Step 3):
  - "add buy milk to my todo list" → `.todo/todo.md` has `- [ ] buy milk (<date>, branch: main)`, and the reply is `Added to todo list: buy milk`;
  - "show my todo list" → a numbered list containing `buy milk (unknown session)` under its heading;
  - "mark buy milk done" → the item is checked off and the reply is `Done: buy milk`;
  - review → asks about each item.

  Record the results.
- [ ] **Step 8:** Commit: "todo: harness-neutral skill text; works in Codex without the mod".

### Task 5: Documentation

**Files:**
- Modify: `README.md`, `plugins/todo/README.md`, `plugins/skim/README.md`.

**Interfaces:**
- Consumes: C11 (Task 2), which pins the exact install strings.

- [ ] **Step 1:** Write the root README:
  - **Intro:** what the repo is.
  - **Support table:**

    | Plugin | Claude Code | Codex |
    |---|---|---|
    | todo | ✓ | partial: all modes through the skill; no mod, hooks or session ownership |
    | skim | ✓ | partial: `reading-large-files` only |

  - **Claude Code:**
    - `claude plugin marketplace add MarioAer/agent-plugins`
    - `claude plugin install <p>@agent-plugins [--scope user|project|local]`, with one line on what each scope writes
    - `/reload-plugins`
    - update: `claude plugin update <p>@agent-plugins`
    - remove: `claude plugin uninstall`
    - team setup: commit `.claude/settings.json` with `extraKnownMarketplaces` and `enabledPlugins`
  - **Codex:**
    - `codex plugin marketplace add MarioAer/agent-plugins`
    - `codex plugin add <p>@agent-plugins`
    - update: `codex plugin marketplace upgrade agent-plugins` (then `codex plugin add` again if needed, as verified in Task 7)
    - remove: `codex plugin remove`
    - project scope: `[plugins."<p>@agent-plugins"] enabled = true` in a trusted `.codex/config.toml`, worded as Task 7 found it to behave
  - **Other tools:** copy or symlink a plugin's `skills/<name>/` into `~/.agents/skills/` or `.agents/skills/`.
  - **Migrating from claude-plugins:**
    - `claude plugin marketplace remove marioaer-plugins`
    - `claude plugin marketplace add MarioAer/agent-plugins`
    - `claude plugin install <p>@agent-plugins`
  - Keep the skim history line, pointing to the archived `claude-skim` and now `claude-plugins`.
  - Keep Repository layout and Development, adding the new files and the Codex checks. Drop the `geparkt` line; that plugin was never in this repo.
- [ ] **Step 2:** Plugin READMEs:
  - install lines for both harnesses;
  - the plugin's row of the support table, with one line per ✗/partial item saying why (mod: Claude Code only; hooks: Codex hooks come later; `bulk-reader`: Codex plugins cannot ship agents; `report`: reads Claude Code session logs);
  - todo: `by: claude` means "added by the agent".
- [ ] **Step 3:** Run `mise run check`. Expected: all PASS, including C11 for both harnesses. Then repeat the privacy grep from Task 1, Step 3.
- [ ] **Step 4:** Commit: "docs: install and migration for Claude Code and Codex".

### Task 6: Open the PR and merge (merging needs confirmation)

- [ ] **Step 1:** `git push -u origin feat/import`, then `gh pr create --base main --title "Import plugins; add Codex support" --body <summary of Tasks 1–5, the Codex scenario results, and the attribution line>`.
- [ ] **Step 2:** Bind the PR (ccd_pr tools) and read its CI. Expected: `validate` passes. If it fails, fix it on the branch.
- [ ] **Step 3:** Ask the user: "Squash-merge PR #N into agent-plugins main?" Merge only after they say yes: `gh pr merge N --squash`.

### Task 7: Release and verify the installs (tags pushed by the user)

- [ ] **Step 1:** On an up-to-date `main`, the user runs `mise run release todo` and `mise run release skim`; the tags are signed. Then check: `gh release view todo-v0.10.0` and `gh release view skim-v0.2.0` both exist.
- [ ] **Step 2: Claude matrix.** In a temp git repo, for scope ∈ {user, project, local}:
  - `claude plugin marketplace add MarioAer/agent-plugins [--scope]`
  - `claude plugin install todo@agent-plugins --scope <s>` and the same for skim
  - `claude plugin list` shows both at that scope, and `/todo list` answers through the mod
  - `claude plugin uninstall …`, then the next scope.

  Ask before touching the user's real user-scope settings, or use a throwaway `CLAUDE_CONFIG_DIR`.
- [ ] **Step 3: Codex matrix.**
  - User scope: add the GitHub marketplace, add both plugins; the skills are listed and no hooks.
  - Project scope: in a fresh trusted repo with `.codex/config.toml` enabling `todo@agent-plugins`, but without a prior `codex plugin add`, record whether the plugin loads. Record also whether `marketplace upgrade` alone updates an installed plugin.
  - Fix the README wording from Task 5 if reality differs (a follow-up PR).
- [ ] **Step 4:** Write the matrix results into the release notes or a PR comment.

### Task 8: Retire the old repos (each step needs confirmation)

- [ ] **Step 1:** In `claude-plugins`, on branch `docs/moved`, put the notice at the top of the README, modelled on `claude-skim`'s: the repo has moved to `MarioAer/agent-plugins`; then the migration commands from Task 5. Open the PR, wait for `validate` to pass, then ask before squash-merging.
- [ ] **Step 2:** Ask: "Archive MarioAer/claude-plugins?" On yes: `gh repo archive MarioAer/claude-plugins --yes`.
- [ ] **Step 3:** Ask: "Archive MarioAer/agent-dotfiles?" On yes: `gh repo archive MarioAer/agent-dotfiles --yes`.
- [ ] **Step 4:** Check: `gh repo view <each> --json isArchived` gives `true`.
