#!/usr/bin/env bash
# The capture skill also runs in Codex, so its text names actions, not Claude Code tools or variables.
# Exit 0 when clean, 1 with each offending line printed.
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
# Claude Code tool names as a tool reference (backticked, or followed by "tool"), and Claude-only variables.
# shellcheck disable=SC2016  # backticks are literal Markdown, not command substitution
PATTERN='CLAUDE_SKILL_DIR|`(Read|Write|Edit|Bash|Grep|Glob|Agent|Task|AskUserQuestion|Skill)`|\b(Read|Write|Edit|Bash|Grep|Glob|Agent|Task|AskUserQuestion|Skill) (tool|call)s?\b|\b(AskUserQuestion|Bash)\b'

files=("$ROOT"/skills/capture/*.md)
[ -f "${files[0]}" ] || {
  echo "FAIL neutral: no skill files found under $ROOT/skills/capture"
  exit 1
}
hits=$(grep -nE "$PATTERN" "${files[@]}")
if [ -n "$hits" ]; then
  echo "FAIL neutral: Claude Code tool names in the capture skill:"
  echo "$hits"
  exit 1
fi
echo "PASS neutral"
