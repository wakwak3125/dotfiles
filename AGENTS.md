# AGENTS.md - dotfiles

macOS / Ubuntu (ネイティブ・WSL2) / Windows (mise) 対応の dotfiles リポジトリ。
シェル、エディタ、ターミナル、開発ツールの設定を一元管理する。
このファイルはこのリポジトリで作業するエージェント向けの指示で、Claude Code・Codex・Antigravity のどれもが直接読む。
直下に `CLAUDE.md` や `CLAUDE.local.md` を置くと Claude Code がこのファイルを読まなくなるので、置かない。
全プロジェクト共通の個人指示は `agents/{claude,codex}/global/` にあり、このファイルとは別物。

## 必ず守ること

- **公開リポジトリ**: 会社固有の情報、IP、認証情報を commit しない。会社固有のものは private の `wakwak3125/agent-private`、手元のメモは `local/` (gitignore 対象) に置く
- **OS 分岐**: `.zshrc` や `bootstrap.sh` には macOS と Linux の条件分岐がある。片方だけを直して他方を壊さない
- **symlink**: 設定ファイルの多くは `$HOME` 配下から symlink で参照される。`$HOME` 側ではなくリポジトリ側を編集する。ファイルを足したり移したりしたら `script/bootstrap.sh` のリンク処理も直す
- **gitconfig**: `git config --global` で書き換えず `gitconfig` を編集する。`$HOME` の展開が必要な設定 (git-wt の hook パス等) だけは bootstrap が `~/.gitconfig_local` へ書き出し、`gitconfig` 末尾の include で後勝ちさせる
- **global 指示**: `agents/claude/global/CLAUDE.md` と `agents/codex/global/AGENTS.md` は同じ変更を両方に入れる。片方だけに書くのは、見出しに `(Claude Code 固有)` か `(Codex 固有)` を付けたセクションに限る
- **plugin**: `agents/plugins/<name>/` を変えたら、その `.claude-plugin/plugin.json` の version を上げる。上げないと各マシンに反映されない
- **このファイル**: 構成や手順を変えたら、同じ変更の中でこのファイルも直す。エージェント資産の仕組みの詳細は `docs/agents.md` に書く

## 変更後の確認

変更したファイルに応じて実行する。
コマンドが無い環境では飛ばし、飛ばした確認を報告する。

| 変更したもの | 確認 |
|---|---|
| `*.sh`、拡張子のない bash スクリプト | `bash -n <file>` |
| `zsh/.zshrc`、`zsh/functions/`、`zshenv` | `zsh -n <file>` |
| `*.mjs` | `node --check <file>` |
| `*.json` | `jq empty <file>` (`config/zed/settings.json` はコメントを含むので対象外) |
| `config/sheldon/plugins.toml` | `sheldon lock` |
| `config/mise/config.toml` | `mise install` と `mise doctor` |
| `config/herdr/config.toml` | `herdr server reload-config` か、新しいターミナルでのアタッチ |
| `agents/plugins/textlint/package.json` | 同じディレクトリで `npm run lock` |

`script/bootstrap.sh` は `$HOME` を書き換え、パッケージも入れる。
動作確認のために実行するのは、頼まれたときだけにする。

## ディレクトリ構成

```
dotfiles/
├── AGENTS.md         # このリポジトリで作業するエージェント向けの指示 (実体)
├── .claude-plugin/   # agents/plugins を登録する marketplace.json
├── agents/           # Claude Code / Codex / Antigravity CLI 向け agent 共通資産
│   ├── agy/          # Antigravity CLI 用設定
│   │   └── global/settings.json  # 全マシン共通設定 (agentMode: auto 等。~/.gemini/antigravity-cli/settings.json へマージ)
│   ├── claude/       # Claude Code 用ドキュメント
│   │   └── global/CLAUDE.md      # 全プロジェクト共通の個人指示 (-> ~/.claude/CLAUDE.md)
│   ├── codex/        # Codex と Antigravity 用ドキュメント (中身は claude/ 側と同一に保つ)
│   │   └── global/AGENTS.md      # 全プロジェクト共通の個人指示 (-> ~/.codex/AGENTS.md と ~/.gemini/AGENTS.md)
│   │   └── global/config.toml    # 全マシン共通設定 (~/.codex/config.toml へマージ)
│   ├── skills/       # 個人 skills (`gh skill` で Claude Code / Codex に install)
│   │   ├── manifest.tsv # skill ごとの install 先 agent 定義
│   │   └── external.tsv # 外部 repo 由来の skill (skills.sh = `npx skills add` で導入。pstack はここで入れない)
│   ├── agents/       # Claude Code subagent 定義 (japan-{ehr,receipt}-* 等のドメイン専門家。~/.claude/agents へファイル単位で symlink)
│   ├── plugins/      # Claude Code plugin (textlint: 日本語の lint hook / guard: 規約の確認 hook)
│   └── hooks/        # 個人 hooks (worktree-create.sh, project-settings.sh 等) ※ファイル単位で symlink
├── config/           # XDG_CONFIG_HOME 配下の設定
│   ├── git/ignore    # グローバル gitignore
│   ├── ccstatusline/settings.json # Claude Code ステータスライン (mise: npm:ccstatusline 経由)
│   ├── herdr/config.toml    # herdr 設定 (prefix: Ctrl+T)
│   ├── hunk/config.toml     # hunk 設定 (git の既定 pager。テーマは herdr と揃えて kanagawa)
│   ├── karabiner/    # Karabiner-Elements 設定 (macOS)
│   ├── windows/mise/config.toml # Windows 用ランタイムと CLI (Node.js、Java、Rust、Codex CLI など)
│   ├── windows/profile.ps1 # PowerShell 7 で mise を有効化
│   ├── mise/config.toml    # ランタイム管理 (Go, Java, Node, Rust, CLI tools)
│   ├── sheldon/plugins.toml # zsh プラグイン管理
│   ├── starship.toml        # プロンプトテーマ
│   ├── systemd/user/        # systemd user unit の drop-in (moshi-hook に mise 版 herdr の場所を教える。Linux のみ)
│   ├── ghostty/config       # Ghostty 設定 (macOS / Ubuntu デスクトップ)
│   ├── terminator/   # Terminator 設定 (Ubuntu デスクトップ)
│   └── zed/settings.json    # Zed エディタ設定 (macOS / Ubuntu デスクトップ)
├── docs/             # 設計・移行メモ (agents.md: エージェント資産の仕組み / herdr-migration.md)
├── local/            # ローカル専用の設計メモ・作業ログ置き場 (gitignore 対象。IP 等の非公開情報はここに書く)
├── gitconfig         # Git グローバル設定 (-> ~/.gitconfig; 末尾で ~/.gitconfig_local を include)
├── nvim/init.lua     # Neovim 設定 (lazy.nvim)
├── pbcopy            # pbcopy polyfill (Linux/WSL)
├── pbpaste           # pbpaste polyfill (Linux/WSL)
├── server/           # 自宅サーバー用 (server-profile: eco/stream/performance 切替 CLI + systemd unit、gui: GUI の起動・停止 CLI、security-check: カーネル更新と外から届くポートの確認 CLI。install.sh で /usr/local/sbin 等へコピー)
├── script/           # インストール・ユーティリティスクリプト
│   ├── windows.ps1   # Windows ネイティブの mise セットアップ
│   ├── bootstrap.sh  # 初期セットアップ (symlink 作成、gh skill install 含む)
│   ├── install-agent-skills.sh # `gh skill` による個人 skills インストール
│   ├── link-claude-agents.sh # dotfiles と agent-private の subagent 定義を ~/.claude/agents に張る
│   ├── merge-codex-config.py # Codex 共通設定を ~/.codex/config.toml へマージ
│   ├── install-neovim.sh    # Neovim インストーラ
│   ├── setup-herdr-machines.sh # herdr の接続先に自宅サーバーの personal / work を登録 (macOS)
│   ├── macos.sh             # macOS 専用セットアップ (Homebrew, GUI app config 等)
│   ├── linux.sh             # Ubuntu (ネイティブ/WSL2) 専用セットアップ (apt, sheldon, agy 用 AppArmor プロファイル, zsh へ chsh, デスクトップ時は GUI app config/GNOME 設定)
│   ├── wsl.sh               # linux.sh への互換ラッパー
│   ├── install-tools-macos.sh # macos.sh への互換ラッパー
│   ├── git-wt-herdr-hook.sh # git-wt の herdr 連携 hook (作成/削除時に herdr tab 操作)
│   └── git-wtclean-all      # 全 ghq リポジトリ横断で git wtclean を実行 (git wtclean-all)
├── zsh/
│   ├── .zshrc        # メインシェル設定
│   ├── .zshrc_local  # マシン固有設定 (gitignore対象; Homebrew PATH, gcloud等)
│   └── functions/    # カスタム関数 (herdr-auto-attach, yolo, cmd-usage, cmd-usage-record, _gh)
├── zshenv            # 環境変数
├── ideavimrc         # IntelliJ IdeaVim 設定
├── keymap/           # キーマップ設定
└── obsidian.vimrc    # Obsidian Vim モード設定
```

## セットアップ

```bash
./script/bootstrap.sh
```

### Ubuntu (ネイティブ)

- `linux.sh` はデスクトップ有無を `/usr/share/{wayland-sessions,xsessions}` で判定し、GUI 向け処理 (wl-clipboard/xclip、Ghostty/Zed/Terminator 設定、GNOME 入力切替 Ctrl+Space) を分岐する。アプリ本体 (Ghostty 等) は snap 等で別途導入
- Ghostty/GNOME Terminal はログインシェルを起動しないため、herdr-auto-attach は Linux では `SHLVL=1` のシェルも対象にする
- Neovim の IME 切替は ibus (`xkb:us::eng`) を使う。Karabiner の Ctrl+T で IME オフは macOS 専用
- 自宅サーバーは Linux アカウントを用途で分ける。個人用は `wakwak`、仕事用は `work` (sudo なし、docker グループ所属)。vagus と memex は `work` で動かす。ssh の接続名は `wakwak-server-personal` が `wakwak`、`wakwak-server-work` が `work` で、どちらも同じホストの Tailscale 経由。`work` の bootstrap は sudo が要る手順を飛ばすので、apt の導入は `wakwak` で済ませておく
- 自宅サーバー (wakwak-server) は `multi-user.target` で起動する。GUI は `sudo gui on` / `sudo gui off` で必要なときだけ起動・停止する。GDM は自動ログインにしてある。Wayland の RustDesk はログイン画面を操作できないため。設定は `server/install.sh` が入れる

### Windows (ネイティブ)

- PowerShell 7 で `./script/windows.ps1` を実行する。~/.config/mise は config/windows/mise へのジャンクション。PowerShell 7 は config/windows/profile.ps1 で mise を有効化する。Windows のみの変更は bootstrap.sh や Unix 用の設定に入れない。
- Windows 用設定の変更後は mise install、mise doctor と各 CLI の起動を確認する。

### WSL2

- Windows 側の WezTerm 設定は dotfiles 管理外。WSL 内の zsh/herdr/nvim/mise 等だけを管理する。
- repo は `/mnt/c` 配下ではなく WSL filesystem 配下に置く。
- clipboard は `win32yank.exe` があれば Neovim が優先利用し、なければ `clip.exe`/PowerShell に fallback する。

## 仕組みの補足

- **エージェント資産**: 指示、skill、subagent、plugin、hook の配布の仕組みは `docs/agents.md` にある。`agents/` や関連スクリプトを触る前に読む
- **zshrc_local**: マシン固有設定（gitignore対象）。シェルデバッグ時は `.zshrc` から読み込まれることに注意
- **ghq**: 本体は mise、root (`~/src`) は `gitconfig` の `[ghq] root` で管理。bootstrap は root の作成と `ghq root` の一致確認だけ行う

## 主要ツールと設定のポイント

### herdr (マルチプレクサ。tmux からの移行の経緯: docs/herdr-migration.md)

- 本体は mise だけで管理する。`herdr update` や公式 installer は使わず `mise upgrade` で上げる。`~/.local/bin/herdr` があれば bootstrap が消す
- prefix: `Ctrl+T`
- 案A「1段スライド」: workspace = repo / tab = branch・worktree / pane = 作業
- pane 移動: prefix+h/j/k/l (herdr の既定) / tab 移動: Alt+←→ / workspace 移動: Alt+↑↓
- herdr 内検出は `$HERDR_ENV`、pane 識別は `$HERDR_PANE_ID`（widget/hook が利用）

### zsh

- FZF ウィジェット: `Ctrl+R`(履歴), `Ctrl+]`(ghq → herdr workspace), `Ctrl+W`(worktree → herdr tab)
- `cmd-usage`: コマンドの使用回数を集計する (`-n` 件数、`-d` 直近の日数)。preexec フック `cmd-usage-record` が 1 行につき先頭のコマンド名と日時 (UNIX 秒) だけを `~/.local/state/cmd-usage/log.tsv` (`XDG_STATE_HOME` があればその下) に追記する。引数・環境変数の値・ディレクトリ名、実在しないコマンド名、空白で始めた行は記録しない。止めるには `CMD_USAGE=false` を `~/.zsh/.zshrc_local` に書く。記録を消すには `log.tsv` を削除する
- `git wt` コマンド: git worktree ヘルパー ([k1LoW/git-wt](https://github.com/k1LoW/git-wt)、mise で導入)。worktree 配置・multiplexer 連携・cd は git config (`wt.basedir`/`wt.hook`/`wt.deletehook`/`wt.nocd`) で制御。連携の実体は `script/git-wt-herdr-hook.sh` (herdr 外では何もしない)。エージェント (Claude Code / Codex) が `git wt` した場合は tab/workspace を作らない (`GIT_WT_MUX_HOOK=1` で強制可)。マージ済み/gone ブランチの掃除は `git wtclean` (= `gh poi` + `git worktree prune`)。全リポジトリ横断は `git wtclean-all` (`script/git-wtclean-all`; worktree を持つ repo だけ対象、`-n` で dry-run)

### hunk (diff viewer。git の既定 pager)

- `core.pager = hunk pager`。unified diff 以外 (`git log` 等) は `less -R` へ自動フォールバックする
- 全画面 TUI なので diff がスクロールバックに残らない。残したいときは `git dd` / `git ds` (delta 経由)
- PR レビューは `git hpr [<PR>]` (= `gh pr diff | hunk patch`)、ファイル単位比較は `git difftool`
- 同梱の hunk-review skill は bootstrap が `~/.claude/skills/hunk-review` へ symlink する (mise の `latest` 配下を指すためアップグレード追従)
- テーマは herdr と揃えて `kanagawa-wave`。設定は `config/hunk/config.toml`

### Neovim

- lazy.nvim でプラグイン管理
- 2スペースインデント、true color、system clipboard 連携
