#!/usr/bin/env bash
# Claude Code WorktreeCreate hook.
# Places worktrees at <parent-of-repo>/worktree/<repo-name>/<name>
# to match the user's `wt` shell function layout.

set -euo pipefail

INPUT=$(cat)
NAME=$(echo "$INPUT" | jq -r '.name')
CWD=$(echo "$INPUT" | jq -r '.cwd')

if [[ -z "$NAME" || "$NAME" == "null" || -z "$CWD" || "$CWD" == "null" ]]; then
  echo "worktree-create: missing name or cwd" >&2
  exit 1
fi

GIT_ROOT=$(git -C "$CWD" rev-parse --show-toplevel)
REPO_PARENT=$(dirname "$GIT_ROOT")
REPO_NAME=$(basename "$GIT_ROOT")
DIR="$REPO_PARENT/worktree/$REPO_NAME/$NAME"
# チケット ID で始まる名前には prefix を付けない。org の命名規約がチケット ID 起点で、共通指示の prefix より優先されるため
if [[ "$NAME" =~ ^[A-Z]+-[0-9]+ ]]; then
  BRANCH="$NAME"
else
  BRANCH="wakwak3125/$NAME"
fi

BASE=$(git -C "$GIT_ROOT" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)
if [[ -z "$BASE" ]]; then
  BASE=$(git -C "$GIT_ROOT" rev-parse --abbrev-ref HEAD)
fi

mkdir -p "$(dirname "$DIR")"
git -C "$GIT_ROOT" worktree add -b "$BRANCH" "$DIR" "$BASE" >&2

# stdout は worktree のパスだけにする決まりなので、link の出力は stderr に寄せる
"$HOME/.claude/hooks/project-settings.sh" link "$DIR" >&2 || true

echo "$DIR"
