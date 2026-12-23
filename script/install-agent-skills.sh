#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
MANIFEST="${1:-$ROOT/agents/skills/manifest.tsv}"
EXTERNAL_MANIFEST="${EXTERNAL_MANIFEST:-$ROOT/agents/skills/external.tsv}"
CACHE_ROOT="${AGENT_SKILLS_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles-agent-skills}"

warn() {
  echo "==> WARN: $*" >&2
}

require_gh_skill() {
  if ! command -v gh &>/dev/null; then
    warn "gh not found, skipping agent skill install"
    return 1
  fi

  if ! gh skill --help &>/dev/null; then
    local version
    version="$(gh --version 2>/dev/null | head -n 1 || true)"
    warn "gh skill is unavailable (${version:-unknown gh version}); upgrade GitHub CLI and re-run bootstrap"
    warn "manual: https://cli.github.com/manual/gh_skill"
    return 1
  fi
}

skill_dir_for_agent() {
  case "$1" in
    claude-code)
      printf '%s\n' "$HOME/.claude/skills"
      ;;
    codex)
      printf '%s\n' "$HOME/.codex/skills"
      ;;
    *)
      return 1
      ;;
  esac
}

prepare_skill_dir() {
  local agent="$1"
  local dir

  dir="$(skill_dir_for_agent "$agent")"

  if [[ -L "$dir" ]]; then
    echo "==> Replacing legacy skill symlink: $dir"
    rm "$dir"
  fi

  mkdir -p "$dir"
}

stage_skill() {
  local stage_root="$1"
  local skill_path="$2"
  local skill_dir skill_name dest

  skill_dir="$ROOT/${skill_path%/SKILL.md}"
  skill_name="$(basename "$skill_dir")"
  dest="$stage_root/skills/$skill_name"

  if [[ ! -f "$skill_dir/SKILL.md" ]]; then
    warn "$skill_dir/SKILL.md not found, skipping"
    return 1
  fi

  if command -v rsync &>/dev/null; then
    mkdir -p "$dest"
    rsync -a --delete --exclude node_modules "$skill_dir/" "$dest/"
  else
    rm -rf "$dest"
    mkdir -p "$dest"
    (cd "$skill_dir" && tar --exclude './node_modules' -cf - .) | (cd "$dest" && tar -xf -)
  fi
}

install_skill() {
  local stage_root="$1"
  local agent="$2"
  local skill_path="$3"
  local skill_name skill_root skill_dest

  skill_name="$(basename "${skill_path%/SKILL.md}")"
  skill_root="$(skill_dir_for_agent "$agent")"
  skill_dest="$skill_root/$skill_name"

  prepare_skill_dir "$agent"
  if [[ -L "$skill_dest" ]]; then
    echo "==> Replacing legacy skill symlink: $skill_dest"
    rm "$skill_dest"
  fi

  echo "==> Installing $skill_path for $agent"
  gh skill install "$stage_root" "$skill_name" --from-local --agent "$agent" --scope user --force
}

install_external_skill() {
  # skills.sh (https://skills.sh) で外部 skill をグローバル導入する。
  # 実体は ~/.agents/skills/<name> に置かれ、Claude Code 等へは symlink される
  local repo="$1"
  local skill_name="$2"
  local -a agent_list
  # -a を省くと検出した全 agent (PromptScript 等 global 非対応を含む) に入れようとするため、既定でも絞る
  read -ra agent_list <<< "${3:-claude-code codex}"

  if ! command -v npx &>/dev/null; then
    warn "npx not found, skipping external skill $repo/$skill_name"
    return 0
  fi

  echo "==> Installing external skill $repo/$skill_name via skills.sh"
  # -y: 端末から実行すると確認プロンプトで止まるため抑止する
  # stdin を閉じる: 呼び出し元の while read が読んでいる external.tsv の残りの行を npx が読み切ってしまうため
  npx --yes skills add "$repo" --skill "$skill_name" -g -y -a "${agent_list[@]}" </dev/null
}

remove_retired_skills() {
  # gh skill はコピーで入れるため、manifest から消しても各マシンに残る。同じ名前の skill を後から別の入手元で入れ直したら、ここから外す
  local -a retired=(autopilot review-space spec-planner)
  local agent skill dir
  for agent in claude-code codex; do
    for skill in "${retired[@]}"; do
      dir="$(skill_dir_for_agent "$agent")/$skill"
      if [[ -e "$dir" || -L "$dir" ]]; then
        echo "==> Removing retired skill: $dir"
        rm -rf "$dir"
      fi
    done
  done
}

main() {
  require_gh_skill || return 0

  local stage_root skill_path agents agent repo skill_name external_agents
  local -a agent_list

  stage_root="$CACHE_ROOT"
  mkdir -p "$stage_root/skills"

  while IFS=$'\t' read -r skill_path agents; do
    [[ -n "$skill_path" ]] || continue
    [[ "$skill_path" == \#* ]] && continue

    stage_skill "$stage_root" "$skill_path"

    IFS=',' read -ra agent_list <<< "$agents"
    for agent in "${agent_list[@]}"; do
      install_skill "$stage_root" "$agent" "$skill_path"
    done
  done < "$MANIFEST"

  # 外部 GitHub リポジトリ由来の skill (external.tsv で管理)
  if [[ -f "$EXTERNAL_MANIFEST" ]]; then
    while IFS=$'\t' read -r repo skill_name external_agents; do
      [[ -n "$repo" ]] || continue
      [[ "$repo" == \#* ]] && continue

      install_external_skill "$repo" "$skill_name" "${external_agents//,/ }"
    done < "$EXTERNAL_MANIFEST"
  fi

  remove_retired_skills
}

main "$@"
