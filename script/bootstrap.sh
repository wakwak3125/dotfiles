#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OS="$(uname -s)"

BOOTSTRAP_SUCCEEDED=()
BOOTSTRAP_FAILED=()
BOOTSTRAP_CURRENT_STEP=""
BOOTSTRAP_FAILURE_RECORDED=0

record_failure() {
  local status="$1"
  local label="${BOOTSTRAP_CURRENT_STEP:-$BASH_COMMAND}"

  if [[ "$BOOTSTRAP_FAILURE_RECORDED" -eq 0 ]]; then
    BOOTSTRAP_FAILED+=("$label (exit $status)")
    BOOTSTRAP_FAILURE_RECORDED=1
  fi
}

print_summary() {
  local status=$?
  trap - EXIT

  echo
  echo "==> Bootstrap summary"

  if ((${#BOOTSTRAP_SUCCEEDED[@]} > 0)); then
    echo "Succeeded:"
    printf '  - %s\n' "${BOOTSTRAP_SUCCEEDED[@]}"
  else
    echo "Succeeded: none"
  fi

  if ((${#BOOTSTRAP_FAILED[@]} > 0)); then
    echo "Failed:"
    printf '  - %s\n' "${BOOTSTRAP_FAILED[@]}"
  else
    echo "Failed: none"
  fi

  exit "$status"
}

trap 'record_failure "$?"' ERR
trap print_summary EXIT

run_step() {
  local label="$1"
  shift

  BOOTSTRAP_CURRENT_STEP="$label"
  echo "==> $label"
  "$@"
  BOOTSTRAP_SUCCEEDED+=("$label")
  BOOTSTRAP_CURRENT_STEP=""
}

is_wsl() {
  [[ -n "${WSL_DISTRO_NAME:-}" || -n "${WSL_INTEROP:-}" ]] && return 0
  [[ -r /proc/sys/kernel/osrelease ]] && grep -qiE 'microsoft|wsl' /proc/sys/kernel/osrelease
}

ensure_dir() {
  local dir="$1"
  if [[ ! -d "$dir" ]]; then
    mkdir -p "$dir"
    echo "$dir was created"
  fi
}

link_file() {
  local src="$1"
  local dest="$2"
  if [[ ! -e "$src" ]]; then
    echo "==> WARN: $src not found, skipping $dest" >&2
    return 0
  fi
  ensure_dir "$(dirname "$dest")"
  ln -sfv "$src" "$dest"
}

link_dir() {
  local src="$1"
  local dest="$2"
  if [[ ! -d "$src" ]]; then
    echo "==> WARN: $src not found, skipping $dest" >&2
    return 0
  fi
  ensure_dir "$(dirname "$dest")"
  ln -sfnv "$src" "$dest"
}

run_platform_setup() {
  case "$OS" in
    Darwin)
      bash "$ROOT/script/macos.sh"
      ;;
    Linux)
      # Ubuntu ネイティブ / WSL2 共通。WSL 固有の処理は linux.sh 内で分岐する
      bash "$ROOT/script/linux.sh"
      ;;
    *)
      echo "==> WARN: unsupported OS: $OS. Running common setup only." >&2
      ;;
  esac
}

link_gitconfig() {
  # 従来は git config --global で ~/.gitconfig を直接育てていたため、実ファイルが
  # 残っているマシンがある。symlink へ置き換える前に退避して設定を失わないようにする
  if [[ -e "$HOME/.gitconfig" && ! -L "$HOME/.gitconfig" ]]; then
    local backup="$HOME/.gitconfig.bak.$(date +%Y%m%d%H%M%S)"
    mv "$HOME/.gitconfig" "$backup"
    echo "==> existing ~/.gitconfig moved to $backup" >&2
  fi
  link_file "$ROOT/gitconfig" "$HOME/.gitconfig"
}

link_common_config() {
  link_gitconfig
  link_file "$ROOT/ideavimrc" "$HOME/.ideavimrc"
  link_file "$ROOT/obsidian.vimrc" "$HOME/.obsidian.vimrc"
  link_dir "$ROOT/zsh" "$HOME/.zsh"
  link_file "$ROOT/zshenv" "$HOME/.zshenv"
  link_dir "$ROOT/nvim" "$HOME/.config/nvim"

  link_file "$ROOT/config/tmux/tmux.conf" "$HOME/.config/tmux/tmux.conf"
  link_file "$ROOT/config/herdr/config.toml" "$HOME/.config/herdr/config.toml"
  link_file "$ROOT/config/sheldon/plugins.toml" "$HOME/.config/sheldon/plugins.toml"
  link_file "$ROOT/config/mise/config.toml" "$HOME/.config/mise/config.toml"
  link_file "$ROOT/config/hunk/config.toml" "$HOME/.config/hunk/config.toml"
  link_file "$ROOT/config/starship.toml" "$HOME/.config/starship.toml"
  link_file "$ROOT/config/ccstatusline/settings.json" "$HOME/.config/ccstatusline/settings.json"
  link_file "$ROOT/config/git/ignore" "$HOME/.config/git/ignore"
}

link_linux_clipboard_tools() {
  [[ "$OS" != "Darwin" ]] || return 0

  ensure_dir "$HOME/.local/bin"
  link_file "$ROOT/pbcopy" "$HOME/.local/bin/pbcopy"
  link_file "$ROOT/pbpaste" "$HOME/.local/bin/pbpaste"
}

link_local_scripts() {
  ensure_dir "$HOME/.local/bin"
  link_file "$ROOT/script/claude-status" "$HOME/.local/bin/claude-status"
  link_file "$ROOT/script/git-wt-tmux-hook.sh" "$HOME/.local/bin/git-wt-tmux-hook.sh"
  link_file "$ROOT/script/git-wt-herdr-hook.sh" "$HOME/.local/bin/git-wt-herdr-hook.sh"
  link_file "$ROOT/script/git-wtclean-all" "$HOME/.local/bin/git-wtclean-all"
}

cleanup_removed_tmux_switchers() {
  rm -f "$HOME/.local/bin/tmux-switcher" \
        "$HOME/.local/bin/tmux-git-switch" \
        "$HOME/.local/bin/tmux-repo-switch" \
        "$HOME/.local/bin/tmux-worktree-switch" \
        "$HOME/.local/bin/tmux-file-select" \
        "$HOME/.local/bin/tmux-toggle-pane"
}

link_claude_config() {
  ensure_dir "$HOME/.claude"

  # agent-private を取り込む前に一度張る。後の手順が失敗しても dotfiles の subagent は使えるようにするため
  bash "$ROOT/script/link-claude-agents.sh"

  # Claude Code フックスクリプト (ディレクトリは symlink にしない: nono など外部ツールが配置するファイルと共存させる)
  ensure_dir "$HOME/.claude/hooks"
  link_file "$ROOT/agents/hooks/worktree-create.sh" "$HOME/.claude/hooks/worktree-create.sh"
  link_file "$ROOT/agents/hooks/project-settings.sh" "$HOME/.claude/hooks/project-settings.sh"
}

link_agent_global_docs() {
  # グローバル agent docs (全プロジェクト共通の個人用指示)
  local agents_doc="$ROOT/agents/codex/global/AGENTS.md"
  ensure_dir "$HOME/.claude"
  ensure_dir "$HOME/.codex"
  link_file "$ROOT/agents/claude/global/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
  link_file "$agents_doc" "$HOME/.codex/AGENTS.md"
  link_file "$agents_doc" "$HOME/.gemini/AGENTS.md"
}

AGENT_PRIVATE_DIR="${AGENT_PRIVATE_DIR:-$HOME/src/github.com/wakwak3125/agent-private}"

setup_agent_private() {
  # org 指示とプロジェクトの Claude Code 設定は会社固有の情報を含むので、公開の dotfiles ではなく
  # private リポジトリに置き、マシン間は git で揃える。手で運ぶとマシンごとに中身がずれるため
  if [[ ! -d "$AGENT_PRIVATE_DIR/.git" ]]; then
    if ! command -v ghq &>/dev/null || ! ghq get -p wakwak3125/agent-private; then
      echo "==> WARN: could not clone wakwak3125/agent-private, skipping org docs and project settings" >&2
    fi
    return 0
  fi
  # 未 commit の変更 (「常に許可」で足された規則など) があるときは、取り込みを人に任せる
  if [[ -z "$(git -C "$AGENT_PRIVATE_DIR" status --porcelain)" ]]; then
    git -C "$AGENT_PRIVATE_DIR" pull --ff-only --quiet ||
      echo "==> WARN: git pull failed in $AGENT_PRIVATE_DIR" >&2
  else
    echo "==> WARN: $AGENT_PRIVATE_DIR has uncommitted changes. Commit and push them to sync other machines" >&2
  fi
}

link_agent_org_docs() {
  # Org 単位の agent docs。
  #   agent-private/org/<org>/CLAUDE.md -> ~/src/github.com/<org>/CLAUDE.md
  #   agent-private/org/<org>/AGENTS.md -> ~/src/github.com/<org>/AGENTS.md
  # その org のリポジトリを clone しているマシンでのみ symlink を張る。
  local org_dir org name

  [[ -d "$AGENT_PRIVATE_DIR/org" ]] || return 0
  for org_dir in "$AGENT_PRIVATE_DIR"/org/*/; do
    org="$(basename "$org_dir")"
    [[ -d "$HOME/src/github.com/$org" ]] || continue
    for name in CLAUDE.md AGENTS.md; do
      [[ -f "$org_dir$name" ]] && link_file "$org_dir$name" "$HOME/src/github.com/$org/$name"
    done
  done
}

link_project_settings() {
  bash "$ROOT/agents/hooks/project-settings.sh" all
}

merge_claude_settings() {
  local claude_settings="$HOME/.claude/settings.json"
  local claude_settings_tmp

  # Claude Code settings.json に WorktreeCreate フック設定と dotfiles の plugin をマージ
  # settings.json は API キー等の機密混在のため symlink せず、jq でこのキーだけ書き換える
  if ! command -v jq &>/dev/null; then
    echo "==> WARN: jq not found, skipping settings.json merge. Install jq and re-run, or add the WorktreeCreate hook and dotfiles marketplace manually." >&2
    return 0
  fi

  if [[ ! -f "$claude_settings" ]]; then
    echo '{}' > "$claude_settings"
    echo "$claude_settings was created"
  fi
  claude_settings_tmp="$(mktemp)"
  # WorktreeCreate フック、ccstatusline (mise shim 経由) のステータスライン、dotfiles と pstack の plugin をマージ。
  # textlint と guard の hook は plugin (agents/plugins/) に置いた。ここでは settings.json に登録するだけで、
  # plugin の導入と更新は install_claude_plugins が claude plugin で行う。
  # 以前 settings.json に直接書いていた claude-hook.mjs の hook は、plugin と二重に動かないよう取り除く。
  # project-settings.sh の hook も一度取り除いてから足し直し、再実行で重複させない
  jq --arg root "$ROOT" --arg ps '$HOME/.claude/hooks/project-settings.sh' '
      def ours: (.command // "") | (contains("claude-hook.mjs") or contains("project-settings.sh"));
      def without_ours: map(.hooks |= ((. // []) | map(select(ours | not)))) | map(select(.hooks | length > 0));
      .hooks = ((.hooks // {}) | map_values(if type == "array" then without_ours else . end))
      | .hooks.WorktreeCreate = [{"hooks":[{"type":"command","command":"$HOME/.claude/hooks/worktree-create.sh"}]}]
      | .hooks.SessionStart = ((.hooks.SessionStart // []) + [{"hooks":[{"type":"command","command":$ps}]}])
      | .hooks.SessionEnd = ((.hooks.SessionEnd // []) + [{"hooks":[{"type":"command","command":$ps}]}])
      | .extraKnownMarketplaces.dotfiles = {"source": {"source": "directory", "path": $root}}
      | .extraKnownMarketplaces["cursor-plugins"] = {"source": {"source": "github", "repo": "cursor/plugins"}}
      | .enabledPlugins["textlint@dotfiles"] = true
      | .enabledPlugins["guard@dotfiles"] = true
      | .enabledPlugins["pstack@cursor-plugins"] = true
      | del(.enabledPlugins["deep-loop@dotfiles"])
      | .statusLine = {"type":"command","command":"$HOME/.local/share/mise/shims/ccstatusline","padding":0}' \
    "$claude_settings" > "$claude_settings_tmp"
  mv "$claude_settings_tmp" "$claude_settings"
  echo "==> Merged WorktreeCreate hook, dotfiles and pstack plugins and ccstatusline statusLine into $claude_settings"
}

merge_agy_settings() {
  local source="$ROOT/agents/agy/global/settings.json"
  local agy_settings="$HOME/.gemini/antigravity-cli/settings.json"
  local agy_settings_tmp

  # settings.json は trustedWorkspaces やモデル選択など端末固有の状態も持つため symlink せず、
  # 共通化したいキーだけを上書きマージする
  if [[ ! -f "$source" ]]; then
    echo "==> WARN: $source not found, skipping Antigravity CLI settings merge" >&2
    return 0
  fi
  if ! command -v jq &>/dev/null; then
    echo "==> WARN: jq not found, skipping Antigravity CLI settings merge" >&2
    return 0
  fi

  ensure_dir "$(dirname "$agy_settings")"
  agy_settings_tmp="$(mktemp)"
  if [[ -s "$agy_settings" ]]; then
    jq -s '.[0] * .[1]' "$agy_settings" "$source" > "$agy_settings_tmp"
  else
    jq '.' "$source" > "$agy_settings_tmp"
  fi
  chmod 600 "$agy_settings_tmp"

  if [[ -f "$agy_settings" ]] && cmp -s "$agy_settings" "$agy_settings_tmp"; then
    rm -f "$agy_settings_tmp"
    return 0
  fi
  mv "$agy_settings_tmp" "$agy_settings"
  echo "==> Merged Antigravity CLI settings into $agy_settings"
}

install_agent_skills() {
  bash "$ROOT/script/install-agent-skills.sh"
}

install_claude_plugins() {
  # settings.json に marketplace を書いただけでは plugin は入らず、claude plugin list にも出ない。
  # add と install は導入済みでも成功で返るので、毎回まとめて流して更新まで済ませる。
  # plugin の中身を変えたときは plugin.json の version を上げないと、update はキャッシュを差し替えない
  if ! command -v claude &>/dev/null; then
    echo "==> WARN: claude not found, skipping Claude plugin install" >&2
    return 0
  fi
  # deep-loop は pstack に役割を譲って marketplace から外した。marketplace を更新した後では名前を解決できないため先に外す
  claude plugin uninstall deep-loop@dotfiles &>/dev/null || true
  claude plugin marketplace add "$ROOT"
  claude plugin marketplace update dotfiles
  local plugin
  for plugin in textlint guard; do
    claude plugin install "$plugin@dotfiles"
    claude plugin update "$plugin@dotfiles"
  done

  # pstack は mirror (backnotprop/pstack) ではなく upstream の marketplace から入れる。
  # Claude Code 向けに生成した harness tree は upstream にしかないため
  claude plugin marketplace add cursor/plugins
  claude plugin marketplace update cursor-plugins
  claude plugin install pstack@cursor-plugins
  claude plugin update pstack@cursor-plugins
}

install_agy_plugins() {
  # skill で入れると pstack の docs/ (Antigravity 向けの読み替え表) が付かず、組み込みの /swarm ともぶつかるため plugin で入れる。
  # install は導入済みでも置き換えて成功で返るので、更新もこれで済む
  if ! command -v agy &>/dev/null; then
    echo "==> WARN: agy not found, skipping Antigravity plugin install" >&2
    return 0
  fi
  agy plugin install https://github.com/backnotprop/pstack
}


install_mise() {
  if ! command -v mise &>/dev/null && [[ ! -x "$HOME/.local/bin/mise" ]]; then
    curl https://mise.run | sh
  fi
}

run_mise_install() {
  local mise_bin

  mise_bin="$(command -v mise || true)"
  if [[ -z "$mise_bin" && -x "$HOME/.local/bin/mise" ]]; then
    mise_bin="$HOME/.local/bin/mise"
  fi

  if [[ -n "$mise_bin" ]]; then
    "$mise_bin" install -y
  else
    echo "==> WARN: mise not found, skipping mise install" >&2
  fi
}

export_tool_paths() {
  # 初回セットアップでは mise 管理の gh / npx / hunk がまだ PATH に無いので、
  # 以降の step (skill install 等) から見えるようにする
  export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"
}

setup_ghq() {
  # ghq 本体は mise、root (~/src) は gitconfig の [ghq] で設定済み。
  # ここでは root を作成し、symlink された gitconfig が効いているかを確認する
  local expected="$HOME/src"
  local actual

  ensure_dir "$expected"

  if ! command -v ghq &>/dev/null; then
    echo "==> WARN: ghq not found, skipping ghq root check (run mise install and re-run)" >&2
    return 0
  fi

  actual="$(ghq root)"
  if [[ "$actual" != "$expected" ]]; then
    echo "==> WARN: ghq root is $actual (expected $expected). Check [ghq] root in ~/.gitconfig" >&2
    return 0
  fi
  echo "==> ghq root: $actual"
}

cleanup_legacy_wt() {
  rm -f "$HOME/.local/bin/wt"
}

cleanup_unmanaged_herdr() {
  # mise 版が無いマシンで消すと herdr が使えなくなるので、あるときだけ消す
  local mise_herdr="$HOME/.local/share/mise/installs/github-ogulcancelik-herdr/latest/herdr"

  [[ -e "$HOME/.local/bin/herdr" || -L "$HOME/.local/bin/herdr" ]] || return 0
  if [[ ! -x "$mise_herdr" ]]; then
    echo "==> WARN: mise-managed herdr not found, keeping ~/.local/bin/herdr" >&2
    return 0
  fi
  rm -fv "$HOME/.local/bin/herdr"
}

link_moshi_hook_dropin() {
  # unit 本体は moshi-hook が生成するので、上書きされないよう drop-in で足す
  local src="$ROOT/config/systemd/user/moshi-hook.service.d/herdr.conf"
  local dest="$HOME/.config/systemd/user/moshi-hook.service.d/herdr.conf"
  local changed=1

  [[ "$OS" == "Linux" ]] || return 0
  if cmp -s "$src" "$dest"; then
    changed=0
  fi
  link_file "$src" "$dest"

  # 再起動するとスマホとの接続が切れるので、中身が変わったときだけにする
  [[ "$changed" -eq 1 ]] || return 0
  # user の systemd に届かない環境でも bootstrap を止めない
  if ! systemctl --user daemon-reload 2>/dev/null; then
    echo "==> WARN: systemctl --user is unavailable, restart moshi-hook manually" >&2
    return 0
  fi
  systemctl --user try-restart moshi-hook.service ||
    echo "==> WARN: failed to restart moshi-hook" >&2
}

link_hunk_skill() {
  # hunk 同梱の review skill を Claude Code の個人 skill として登録する。
  # `hunk skill path` は実バージョン付きパスを返すため、mise の latest symlink 配下を
  # 優先して hunk アップグレード後もリンク切れしないようにする。
  # 導入先は mise が使うインストーラーで変わるため、どちらの配置も確かめる
  local hunk_bin skill_dir candidate
  local latest_root="$HOME/.local/share/mise/installs/npm-hunkdiff/latest"

  for candidate in \
    "$latest_root/node_modules/hunkdiff/skills/hunk-review" \
    "$latest_root/lib/node_modules/hunkdiff/skills/hunk-review"; do
    if [[ -f "$candidate/SKILL.md" ]]; then
      skill_dir="$candidate"
      break
    fi
  done

  if [[ -z "${skill_dir:-}" ]]; then
    hunk_bin="$(command -v hunk || true)"
    if [[ -z "$hunk_bin" ]]; then
      echo "==> WARN: hunk not found, skipping hunk-review skill link" >&2
      return 0
    fi
    skill_dir="$(dirname "$("$hunk_bin" skill path)")"
  fi

  link_dir "$skill_dir" "$HOME/.claude/skills/hunk-review"
}

configure_git() {
  # 設定の実体はリポジトリの gitconfig (= ~/.gitconfig へ symlink) 側にある。
  # ここでは $HOME の展開が必要でファイルに直書きできないものだけを
  # ~/.gitconfig_local へ書き出す (gitconfig の末尾で include される)。
  # set (--add ではない) なので bootstrap 再実行でも重複しない。
  local hook="$HOME/.local/bin/git-wt-herdr-hook.sh"

  # git-wt の worktree 作成/削除に herdr 連携 hook を登録する
  # (herdr hook は herdr 外だと tmux hook へ委譲するので併存期間も両対応)
  git config --file "$HOME/.gitconfig_local" wt.hook "$hook add"
  git config --file "$HOME/.gitconfig_local" wt.deletehook "$hook delete"
}

run_step "Platform setup" run_platform_setup

# ================================================
# 共通 symlink
# ================================================
run_step "Common config symlinks" link_common_config

# Linux/WSL 用 pbcopy/pbpaste polyfill。macOS の /usr/bin/pbcopy は上書きしない。
run_step "Linux clipboard tools" link_linux_clipboard_tools

# スクリプトをパスに追加
run_step "Local script symlinks" link_local_scripts

# 廃止した tmux switcher 系の残存 symlink を掃除 (herdr 移行で全廃)
run_step "Removed tmux switcher cleanup" cleanup_removed_tmux_switchers

# ================================================
# Claude Code 個人設定
# ================================================
run_step "Claude runtime config symlinks" link_claude_config
run_step "Agent global docs symlinks" link_agent_global_docs
run_step "Claude settings merge" merge_claude_settings
run_step "Antigravity CLI settings merge" merge_agy_settings

# ================================================
# ツールのインストール
# ================================================
run_step "Neovim install" bash "$ROOT/script/install-neovim.sh"
run_step "mise install bootstrap" install_mise
run_step "mise tool install" run_mise_install
export_tool_paths

# mise で herdr が入った後に実行する
run_step "Unmanaged herdr cleanup" cleanup_unmanaged_herdr
run_step "moshi-hook drop-in" link_moshi_hook_dropin

run_step "Codex config merge" mise exec -- uv run --no-project --with tomlkit python "$ROOT/script/merge-codex-config.py"

# ghq root (~/src) の作成と設定確認 (mise で ghq が入った後に実行する)
run_step "ghq setup" setup_ghq

# org 指示とプロジェクト設定の実体は private リポジトリにあるので、ghq が使えるようになってから張る
run_step "Agent private repo" setup_agent_private
run_step "Agent org docs symlinks" link_agent_org_docs
run_step "Claude agents links" bash "$ROOT/script/link-claude-agents.sh"
run_step "Project settings links" link_project_settings

# gh skill を使うため mise で gh が入った後に実行する
run_step "Agent skill install" install_agent_skills

# hunk 同梱 skill の登録 (mise で hunk が入った後に実行する)
run_step "hunk skill link" link_hunk_skill

# dotfiles の Claude Code plugin の導入 (依存の npm ci に mise の node を使うので mise の後に実行する)
run_step "Claude plugin install" install_claude_plugins

# pstack の Antigravity plugin の導入 (agy は mise で入るので mise の後に実行する)
run_step "Antigravity plugin install" install_agy_plugins

# herdr は mise で入るので mise の後に実行する。サーバー自身は接続元にならないので macOS だけ
if [[ "$OS" == "Darwin" ]]; then
  run_step "herdr machines" bash "$ROOT/script/setup-herdr-machines.sh"
fi

# 旧 wt (自前 Go 製) は git-wt へ移行済み。残存バイナリがあれば削除する
run_step "Legacy wt cleanup" cleanup_legacy_wt

run_step "Git config" configure_git
