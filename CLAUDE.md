# CLAUDE.md - dotfiles

## 概要

macOS / Ubuntu (ネイティブ・WSL2) 対応の dotfiles リポジトリ。
シェル、エディタ、ターミナル、開発ツールの設定を一元管理する。
WSL2 の場合、Windows 側ターミナル (WezTerm 等) の設定はこのリポジトリでは管理せず、WSL 内の CLI 環境を対象にする。

## ディレクトリ構成

```
dotfiles/
├── agents/           # Claude Code / Codex / Antigravity CLI 向け agent 共通資産
│   ├── agy/          # Antigravity CLI 用設定
│   │   └── global/settings.json  # 全マシン共通設定 (agentMode: auto 等。~/.gemini/antigravity-cli/settings.json へマージ)
│   ├── claude/       # Claude Code 用ドキュメント
│   │   └── global/CLAUDE.md      # 全プロジェクト共通の個人指示 (-> ~/.claude/CLAUDE.md)
│   ├── codex/        # Codex 用ドキュメント (中身は claude/ 側と同一に保つ)
│   │   └── global/AGENTS.md      # 全プロジェクト共通の個人指示 (-> ~/.codex/AGENTS.md)
│   ├── skills/       # 個人 skills (`gh skill` で Claude Code / Codex に install)
│   │   ├── manifest.tsv # skill ごとの install 先 agent 定義
│   │   └── external.tsv # 外部 repo 由来の skill (skills.sh = `npx skills add` で導入。pstack はここで入れない)
│   ├── agents/       # Claude Code subagent 定義 (japan-{ehr,receipt}-* 等のドメイン専門家。~/.claude/agents へファイル単位で symlink)
│   ├── plugins/      # Claude Code plugin (textlint: 日本語の lint hook / guard: 規約の確認 hook)。直下の .claude-plugin/marketplace.json で登録
│   └── hooks/        # 個人 hooks (worktree-create.sh, project-settings.sh 等) ※ファイル単位で symlink
├── config/           # XDG_CONFIG_HOME 配下の設定
│   ├── git/ignore    # グローバル gitignore
│   ├── ccstatusline/settings.json # Claude Code ステータスライン (mise: npm:ccstatusline 経由)
│   ├── herdr/config.toml    # herdr 設定 (prefix: Ctrl+T; tmux からの移行先)
│   ├── hunk/config.toml     # hunk 設定 (git の既定 pager。テーマは herdr と揃えて kanagawa)
│   ├── karabiner/    # Karabiner-Elements 設定 (macOS)
│   ├── mise/config.toml    # ランタイム管理 (Go, Java, Node, Rust, CLI tools)
│   ├── sheldon/plugins.toml # zsh プラグイン管理
│   ├── starship.toml        # プロンプトテーマ
│   ├── systemd/user/        # systemd user unit の drop-in (moshi-hook に mise 版 herdr の場所を教える。Linux のみ)
│   ├── ghostty/config       # Ghostty 設定 (macOS / Ubuntu デスクトップ)
│   ├── terminator/   # Terminator 設定 (Ubuntu デスクトップ)
│   ├── tmux/tmux.conf       # tmux 設定 (併存期間中のみ。herdr へ移行中)
│   └── zed/settings.json    # Zed エディタ設定 (macOS / Ubuntu デスクトップ)
├── docs/             # 設計・移行メモ (herdr-migration.md 等)
├── local/            # ローカル専用の設計メモ・作業ログ置き場 (gitignore 対象。IP 等の非公開情報はここに書く)
├── gitconfig         # Git グローバル設定 (-> ~/.gitconfig; 末尾で ~/.gitconfig_local を include)
├── nvim/init.lua     # Neovim 設定 (lazy.nvim)
├── pbcopy            # pbcopy polyfill (Linux/WSL)
├── pbpaste           # pbpaste polyfill (Linux/WSL)
├── server/           # 自宅サーバー用 (server-profile: eco/stream/performance 切替 CLI + systemd unit、gui: GUI の起動・停止 CLI、security-check: カーネル更新と外から届くポートの確認 CLI。install.sh で /usr/local/sbin 等へコピー)
├── script/           # インストール・ユーティリティスクリプト
│   ├── bootstrap.sh  # 初期セットアップ (symlink 作成、gh skill install 含む)
│   ├── claude-status # Claude Code ダッシュボード
│   ├── install-agent-skills.sh # `gh skill` による個人 skills インストール
│   ├── link-claude-agents.sh # dotfiles と agent-private の subagent 定義を ~/.claude/agents に張る
│   ├── install-neovim.sh    # Neovim インストーラ
│   ├── setup-herdr-machines.sh # herdr の接続先に自宅サーバーの personal / work を登録 (macOS)
│   ├── macos.sh             # macOS 専用セットアップ (Homebrew, GUI app config 等)
│   ├── linux.sh             # Ubuntu (ネイティブ/WSL2) 専用セットアップ (apt, sheldon, agy 用 AppArmor プロファイル, zsh へ chsh, デスクトップ時は GUI app config/GNOME 設定)
│   ├── wsl.sh               # linux.sh への互換ラッパー
│   ├── install-tools-macos.sh # macos.sh への互換ラッパー
│   ├── git-wt-herdr-hook.sh # git-wt の herdr 連携 hook (作成/削除時に herdr tab 操作)
│   ├── git-wt-tmux-hook.sh  # git-wt の tmux 連携 hook (herdr 外のとき herdr hook から委譲される)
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

## セットアップ方法

```bash
# 初回セットアップ
./script/bootstrap.sh
```

### Ubuntu (ネイティブ)

- `linux.sh` はデスクトップ有無を `/usr/share/{wayland-sessions,xsessions}` で判定し、GUI 向け処理 (wl-clipboard/xclip、Ghostty/Zed/Terminator 設定、GNOME 入力切替 Ctrl+Space) を分岐する。アプリ本体 (Ghostty 等) は snap 等で別途導入
- Ghostty/GNOME Terminal はログインシェルを起動しないため、herdr-auto-attach は Linux では `SHLVL=1` のシェルも対象にする
- Neovim の IME 切替は ibus (`xkb:us::eng`) を使う。Karabiner の Ctrl+T で IME オフは macOS 専用
- 自宅サーバーは Linux アカウントを用途で分ける。個人用は `wakwak`、仕事用は `work` (sudo なし、docker グループ所属)。vagus と memex は `work` で動かす。ssh の接続名は `wakwak-server-personal` が `wakwak`、`wakwak-server-work` が `work` で、どちらも同じホストの Tailscale 経由。`work` の bootstrap は sudo が要る手順を飛ばすので、apt の導入は `wakwak` で済ませておく
- 自宅サーバー (wakwak-server) は `multi-user.target` で起動する。GUI は `sudo gui on` / `sudo gui off` で必要なときだけ起動・停止する。GDM は自動ログインにしてある。Wayland の RustDesk はログイン画面を操作できないため。設定は `server/install.sh` が入れる

### WSL2

- Windows 側の WezTerm 設定は dotfiles 管理外。WSL 内の zsh/tmux/nvim/mise 等だけを管理する。
- repo は `/mnt/c` 配下ではなく WSL filesystem 配下に置く。
- clipboard は `win32yank.exe` があれば Neovim が優先利用し、なければ `clip.exe`/PowerShell に fallback する。

## 変更時の注意事項

- **OS 分岐**: `.zshrc` や `bootstrap.sh` に macOS/Linux の条件分岐あり。片方だけ壊さないよう注意
- **symlink**: 設定ファイルと Claude Code 用 agents/hooks は symlink で管理。skills は `gh skill` でコピーインストールする
- **agent docs**: `agents/claude/global` (CLAUDE.md) と `agents/codex/global` (AGENTS.md) は同一内容を保つ (エージェント固有指示が必要なときだけ分岐)。bootstrap で symlink される
- **agent-private**: 会社固有の情報は private リポジトリ `wakwak3125/agent-private` (`~/src/github.com/wakwak3125/agent-private`) に置き、マシン間は git で揃える。置くのは org 指示 (`org/<org>/{CLAUDE,AGENTS}.md`) と org の subagent 定義 (`org/<org>/agents/*.md`)。プロジェクトの Claude Code 設定 (`projects/<org>/<repo>/settings.local.json`) も置く。bootstrap が ghq で clone して symlink を張る。subagent 定義は `script/link-claude-agents.sh` が `~/.claude/agents` にファイル単位で張る。足したり消したりしたら再実行する。プロジェクト設定の配布は `agents/hooks/project-settings.sh` が担う。呼び出し元は bootstrap (`all`)、Claude Code の WorktreeCreate / SessionStart / SessionEnd hook、git-wt の hook (作成時と削除時)。Claude Code が symlink を実ファイルに置き換えても、次に呼ばれたときに実体へ合流させて張り直す (permissions の配列は和集合)。管理外の設定の取り込みは `project-settings.sh adopt <checkout>`
- **sheldon**: プラグイン変更後は `sheldon lock` が必要
- **mise**: ツール追加/変更後は `mise install` で反映
- **textlint**: `agents/plugins/textlint/` の plugin。bootstrap が marketplace を登録して有効にし、依存は Claude Code が package-lock.json から入れる (ルールを追加したら `npm run lock` で lockfile を作り直し、plugin.json の version を上げる)。`npm run lock` は lockfile から bin を取り除く。bin があると `node_modules/.bin` に symlink ができ、Claude Desktop が SSH 先へ plugin をコピーせず無効にするため。Claude Code が書いた `.md` とソースコードのコメント (どちらも作業ディレクトリ内の変更箇所のみ)、`gh pr create/edit` のタイトル・本文、Linear / Notion の MCP ツールで送信する文書を hook で確認する。コメントは言い換えの規則 (`prh.yml`) だけを見る。文体の規則はコードコメントに合わないため。PR と MCP の hook は指摘があると実行を止める。誤検知のとき、PR は `<!-- textlint-disable -->` かコマンドに `TEXTLINT_SKIP=1` を付け、MCP は同じ内容のまま再実行すれば一度だけ通る
- **guard**: `agents/plugins/guard/` の plugin。CLAUDE.md の規約のうち機械的に判定できるものを hook で確認する。`git config --global` での書き換え (dotfiles のみ)、個人リポジトリで新しく作るブランチの名前、コミットメッセージの形式と日本語と `Co-Authored-By`、ベースブランチへの直接コミットは Bash の実行前に止める。誤検知のときはコマンドの先頭に `GUARD_SKIP=1` を付ける。`agents/claude` と `agents/codex` の対応する文書がずれたときは編集の直後に知らせる (`(Claude Code 固有)` か `(Codex 固有)` の付いた見出しのセクションは比較から外れる)。dotfiles で `sheldon lock` と `mise install`、plugin の version 上げを忘れたとき、textlint の lockfile へ bin が戻ったときは応答の終わりに知らせる
- **pstack**: 開発の作業は pstack ([backnotprop/pstack](https://github.com/backnotprop/pstack)、upstream は cursor/plugins) に任せ、役割の重なる自前の skill・subagent・plugin は置かない。入れ方は agent ごとに違う。Claude Code は upstream の marketplace `cursor-plugins` から plugin `pstack@cursor-plugins` で入れる (Claude Code 向けの harness tree が upstream にしかないため)。Antigravity は `agy plugin install https://github.com/backnotprop/pstack` で入れる (skill 版には Antigravity 向けの読み替え表 `docs/harness/` が付かず、組み込みの `/swarm` ともぶつかるため)。Codex は `install-agent-skills.sh` が mirror を clone して `~/.codex/skills` に置く (mirror の `agents/openai.yaml` が自動起動を止める)。skills.sh で `~/.agents/skills` に入れないのは、Antigravity もそこを読んで plugin 版と二重になるため。どれも bootstrap が行う。モデルの割り当ては各 agent で `setup-pstack` を一度実行して決める (Claude Code は `~/.claude/rules/pstack-models.md`、Antigravity は `~/.agents/pstack-models.md` に書かれる)。skill を退役させたら `install-agent-skills.sh` の `retired` に名前を足す。gh skill はコピーで入れるので、manifest から消すだけでは各マシンに残る
- **zshrc_local**: マシン固有設定（gitignore対象）。シェルデバッグ時は `.zshrc` から読み込まれることに注意
- **ghq**: 本体は mise、root (`~/src`) は `gitconfig` の `[ghq] root` で管理。bootstrap は root の作成と `ghq root` の一致確認だけ行う
- **gitconfig**: `~/.gitconfig` へ symlink されるので `git config --global` で直接書き換えず、このファイルを編集する。`$HOME` の展開が必要な設定 (git-wt の hook パス等) だけは bootstrap が `~/.gitconfig_local` へ書き出し、`gitconfig` 末尾の include で後勝ちさせる

## 主要ツールと設定のポイント

### herdr (マルチプレクサ。tmux から移行中: docs/herdr-migration.md)

- 本体は mise だけで管理する。`herdr update` や公式 installer は使わず `mise upgrade` で上げる。`~/.local/bin/herdr` があれば bootstrap が消す
- prefix: `Ctrl+T`（tmux 時代を踏襲）
- 案A「1段スライド」: workspace = repo / tab = branch・worktree / pane = 作業
- pane 移動: Shift+矢印 / tab 移動: Alt+←→ / workspace 移動: Alt+↑↓
- herdr 内検出は `$HERDR_ENV`、pane 識別は `$HERDR_PANE_ID`（widget/hook が利用）
- tmux は併存期間中のみ残る

### zsh

- FZF ウィジェット: `Ctrl+R`(履歴), `Ctrl+]`(ghq → herdr workspace), `Ctrl+W`(worktree → herdr tab)
- `cmd-usage`: コマンドの使用回数を集計する (`-n` 件数、`-d` 直近の日数)。preexec フック `cmd-usage-record` が 1 行につき先頭のコマンド名と日時 (UNIX 秒) だけを `~/.local/state/cmd-usage/log.tsv` (`XDG_STATE_HOME` があればその下) に追記する。引数・環境変数の値・ディレクトリ名、実在しないコマンド名、空白で始めた行は記録しない。止めるには `CMD_USAGE=false` を `~/.zsh/.zshrc_local` に書く。記録を消すには `log.tsv` を削除する
- `git wt` コマンド: git worktree ヘルパー ([k1LoW/git-wt](https://github.com/k1LoW/git-wt)、mise で導入)。worktree 配置・multiplexer 連携・cd は git config (`wt.basedir`/`wt.hook`/`wt.deletehook`/`wt.nocd`) で制御。連携の実体は `script/git-wt-herdr-hook.sh` (herdr 外では `git-wt-tmux-hook.sh` へ委譲)。エージェント (Claude Code / Codex) が `git wt` した場合は tab/workspace を作らない (`GIT_WT_MUX_HOOK=1` で強制可)。マージ済み/gone ブランチの掃除は `git wtclean` (= `gh poi` + `git worktree prune`)。全リポジトリ横断は `git wtclean-all` (`script/git-wtclean-all`; worktree を持つ repo だけ対象、`-n` で dry-run)

### hunk (diff viewer。git の既定 pager)

- `core.pager = hunk pager`。unified diff 以外 (`git log` 等) は `less -R` へ自動フォールバックする
- 全画面 TUI なので diff がスクロールバックに残らない。残したいときは `git dd` / `git ds` (delta 経由)
- PR レビューは `git hpr [<PR>]` (= `gh pr diff | hunk patch`)、ファイル単位比較は `git difftool`
- 同梱の hunk-review skill は bootstrap が `~/.claude/skills/hunk-review` へ symlink する (mise の `latest` 配下を指すためアップグレード追従)
- テーマは herdr と揃えて `kanagawa-wave`。設定は `config/hunk/config.toml`

### Neovim

- lazy.nvim でプラグイン管理
- 2スペースインデント、true color、system clipboard 連携

## テスト方法

設定変更後の確認:

1. 新しいターミナルで herdr にアタッチし設定が反映されるか確認 (`herdr server reload-config` でも可)
2. `sheldon lock` がエラーなく完了するか確認
3. `mise doctor` で mise の状態を確認
