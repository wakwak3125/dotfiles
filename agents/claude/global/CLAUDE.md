# CLAUDE.md (User-Level)

このファイルは全プロジェクト共通の個人用エージェント指示です。
実体は [wakwak3125/dotfiles](https://github.com/wakwak3125/dotfiles) にあり、Claude Code は `agents/claude/global/CLAUDE.md`、Codex と Antigravity は `agents/codex/global/AGENTS.md` を読む。
2 つは同一内容を保ち、エージェント固有の指示が必要なときだけ分岐させる。

## 基本方針

- 応答は日本語。コード・識別子は英語。コードコメントは日本語。
- コミットメッセージは日本語、conventional commits スタイルで書く。エージェントが作ったコミットには末尾に `Co-Authored-By` を付ける
- 回答は簡潔で実用的にする
- コード変更時は既存のコードスタイル・パターンに従う
- Linear / Notion / 社内ブログなど日本語の設計ドキュメント・技術文書を書く/推敲するときは、必ず japanese-tech-writing skill を使うこと

## 何をどこに書くか

情報は置き場所ごとに役割を分け、同じことを二重に書かない。

- **コード**: How (どう実現するか)。命名と構造から読み取れるようにし、コメントで補わない
- **テストコード**: What (何を満たすべきか)。テスト名と検証内容から仕様が読めるようにする
- **コミットログ**: Why (なぜ変えるのか)。背景と目的を書く。差分を見ればわかる変更内容の列挙で終えない
- **コードコメント**: Why not (なぜ別のやり方にしなかったか)。書き方は次節に従う

## コードコメントの書き方

- 自然な日本語の文として書く。英単語をカタカナ化して並べただけの文体 (例:「コネクションをクローズしてリソースをリリースする」) は禁止
- 語の使い分け:
  - 定訳のある一般語は日本語で書く: フェッチする→取得する、バリデートする→検証する、チェックする→確認する、アップデートする→更新する、リムーブ/デリートする→削除する、ハンドルする→処理する、リトライする→再試行する
  - 識別子・API 名・定着した技術用語 (cache、mutex、スレッド、トークンなど) は原語・慣用表記のままでよい。無理に和訳して造語を作らない
- 書くのは Why not だけ: コードを読めばわかる「何をどうしているか」は書かない。コードから読み取れない「素直に見える別の書き方をなぜ採らなかったか・制約・前提・落とし穴」を書く。変更の経緯はコミットログに書き、コメントには残さない
- 情報量/文字数を最大化する: 1 文で足りるなら 2 文目は書かない
- 例:
  - NG: `// ユーザーリストをフェッチしてバリデートしてからキャッシュにストアする`
  - OK: `// 検証をキャッシュ保存の後に回さない。不正データが入ると後続の全リクエストが失敗するため`
- 書き終えたら声に出して読める自然な日本語かを確認し、読めなければ書き直す

## 開発環境

- **OS**: macOS / Ubuntu (ネイティブ・WSL2)
- **エディタ**: Neovim (lazy.nvim, 2スペースインデント)
- **シェル**: zsh + sheldon (プラグイン管理)
- **マルチプレクサ**: herdr (prefix: Ctrl+T; tmux から移行中)
- **ランタイム管理**: mise (Go, Java 21, Node.js, Rust)
- **プロンプト**: Starship

## 開発の進め方 (pstack)

- 開発の作業 (調査・設計・実装・バグ修正・リファクタリング・レビュー・PR の作成と追跡・長時間の自律作業) には [pstack](https://github.com/backnotprop/pstack) を使う。厳密さが要る作業は poteto-mode から始め、playbook と skill の選択を任せる
  - 起動: Claude Code と Antigravity は `/pstack:poteto-mode`、Codex は `$poteto-mode`。どれを使うか迷ったら poteto-help
  - pstack の skill は Cursor の名前で書かれている。Claude Code と Antigravity は pstack の `docs/harness/` にあるアダプタで、Codex は poteto-mode の SKILL.md の「Harness」で読み替える。Cursor 専用の機能 (`deslop`、Bugbot、Automations など) はその指示どおり飛ばす
- 個人の skill・subagent や org の skill と役割が重なるときは pstack を優先する。自前の仕組みは pstack にない部分 (日本語の文章規範、ドメイン知識、org のチケット運用) にだけ使う
- このファイルの規約との関係:
  - 応答とコミットメッセージの言語、ブランチ名、worktree の置き場所はこのファイルに従う。pstack はこれらを決めない
  - pstack の unslop と technical-writing は英語の文章を前提にしている。日本語の文章は japanese-tech-writing skill に従う
  - コメントの要不要は pstack の no-comments で判断し、残すコメントは「コードコメントの書き方」に従って書く

## Git ワークフロー

- ベースブランチへ直接コミットせず、作業用のブランチを切る
- 作業の前と push の前に origin のベースブランチと比較し、遅れていれば rebase する
- ブランチ名は wakwak3125/ を prefix とし、ケバブケースで命名すること (例: wakwak3125/awesome-feature)。org のリポジトリでチケット ID 起点の命名規約がある場合は org 設定に従う
- **worktree ベース開発**: `git wt` ([k1LoW/git-wt](https://github.com/k1LoW/git-wt)) で管理。worktree は `<org>/worktree/<repo>/` に格納 (例: `wakwak3125/worktree/dotfiles/`)。マージ済み/gone ブランチの掃除は `git wtclean`
- **PR 作成**: `gh pr create` を使う。構成は pstack の opening-a-pr playbook に従い、日本語の書き方は pr-writing skill に従う

## Auto memory 運用方針 (Claude Code 固有)

標準の memory 指示 (MEMORY.md は目次、既存エントリとの統合、リポジトリから導出できる情報は保存しない) に加えて:

- 保存対象は「コードと公式ドキュメントから導出できないこと」だけ: 再現に時間がかかったバグの根本原因と回避策 / ユーザーが明示的に訂正した好み・規約 (訂正された事実ごと記録) / ドキュメント化されていない環境・ビルドの罠
- 未確認の推測は保存しない。迷ったら保存しない

## org 固有設定

組織・会社固有の設定は `~/src/github.com/<org>/CLAUDE.md` および `AGENTS.md` に置く (private リポジトリ [wakwak3125/agent-private](https://github.com/wakwak3125/agent-private) の `org/<org>/` から symlink)。会社固有の subagent 定義も `org/<org>/agents/` に置き、`~/.claude/agents` へ symlink する。

- Claude Code は、その org 配下のリポジトリや worktree で作業するときに自動で読み込む
- Codex と Antigravity はリポジトリより上のディレクトリを読まない。作業ディレクトリが `~/src/github.com/<org>/` の下にあり、そこに `AGENTS.md` があれば、作業を始める前に自分で読んで従う

プロジェクトごとの Claude Code 設定は、各リポジトリの git に入れず agent-private の `projects/<org>/<repo>/settings.local.json` に置く。checkout と worktree の `.claude/settings.local.json` へは symlink で配られる。秘匿情報を含むことがあるので commit しない (グローバル gitignore 済み)。
