# エージェント資産の仕組み

`agents/` に置いた指示、skill、subagent、plugin、hook を各マシンの Claude Code、Codex、Antigravity へ配る仕組みをまとめる。
守るべき規則は [AGENTS.md](../AGENTS.md) に書き、ここには仕組みと理由を書く。

## 指示ファイルの読み込み範囲

| 指示 | Claude Code | Codex | Antigravity |
|---|---|---|---|
| 個人の共通指示 | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` | `~/.gemini/AGENTS.md` |
| org の指示 (`~/src/github.com/<org>/`) | `CLAUDE.md` を自動で読む | 自動では読まない | 自動では読まない |
| リポジトリの指示 | `AGENTS.md` (`CLAUDE.md` があればそちら) | `AGENTS.md` | `AGENTS.md` |

- Codex と Antigravity が親をたどるのはリポジトリのルートまでで、その上にある org の `AGENTS.md` には届かない ([Codex](https://github.com/openai/codex/blob/main/codex-rs/core/src/agents_md.rs)、[Antigravity](https://antigravity.google/docs/rules/))。そのため共通指示に「作業の前に自分で読む」と書いてある
- このリポジトリの指示は `AGENTS.md` だけに置く。Claude Code は v2.1.277 から `AGENTS.md` を直接読むが、作業ディレクトリかその上に `CLAUDE.md` か `CLAUDE.local.md` があると読まない。`~/.claude/CLAUDE.md` はこの判定に含まれない。org の `CLAUDE.md` があるディレクトリの下では、リポジトリの `CLAUDE.md` から `@AGENTS.md` で import する ([Claude Code](https://code.claude.com/docs/en/memory#agents-md))
- 指示をサブディレクトリの `AGENTS.md` に分けない。Antigravity は作業ディレクトリより下のファイルを読まない
- Antigravity は 24,000 バイトを超えた指示ファイルを切り詰める。`AGENTS.md` はそれより小さく保つ

## skill

自前の skill は `agents/skills/` に置き、`manifest.tsv` で配布先を決めて `script/install-agent-skills.sh` が `gh skill` で入れる。
symlink ではなくコピーなので、編集したら同じスクリプトを再実行する。

- Claude Code 向けは `~/.claude/skills` に入る
- Codex 向けは `~/.agents/skills` に入る (gh 2.96 以降)。Antigravity も同じ場所を読むため、Antigravity への配布は書かなくてよい
- 外部の skill は `external.tsv` に書き、skills.sh で入れる

## agent-private

会社固有の情報は private リポジトリ `wakwak3125/agent-private` (`~/src/github.com/wakwak3125/agent-private`) に置き、マシン間は git で揃える。
置くのは org 指示 (`org/<org>/{CLAUDE,AGENTS}.md`) と org の subagent 定義 (`org/<org>/agents/*.md`)。
プロジェクトの Claude Code 設定 (`projects/<org>/<repo>/settings.local.json`) も置く。
bootstrap が ghq で clone して symlink を張る。
subagent 定義は `script/link-claude-agents.sh` が `~/.claude/agents` にファイル単位で張る。
足したり消したりしたら再実行する。
プロジェクト設定の配布は `agents/hooks/project-settings.sh` が担う。
呼び出し元は bootstrap (`all`)、Claude Code の WorktreeCreate / SessionStart / SessionEnd hook、git-wt の hook (作成時と削除時)。
Claude Code が symlink を実ファイルに置き換えても、次に呼ばれたときに実体へ合流させて張り直す (permissions の配列は和集合)。
管理外の設定の取り込みは `project-settings.sh adopt <checkout>`

## textlint plugin

`agents/plugins/textlint/` の plugin。
bootstrap が marketplace を登録して有効にし、依存は Claude Code が package-lock.json から入れる (ルールを追加したら `npm run lock` で lockfile を作り直し、plugin.json の version を上げる)。
`npm run lock` は lockfile から bin を取り除く。
bin があると `node_modules/.bin` に symlink ができ、Claude Desktop が SSH 先へ plugin をコピーせず無効にするため。
Claude Code が書いた `.md` とソースコードのコメント (どちらも作業ディレクトリ内の変更箇所のみ)、`gh pr create/edit` のタイトル・本文、Linear / Notion の MCP ツールで送信する文書を hook で確認する。
コメントは言い換えの規則 (`prh.yml`) だけを見る。
文体の規則はコードコメントに合わないため。
PR と MCP の hook は指摘があると実行を止める。
誤検知のとき、PR は `<!-- textlint-disable -->` かコマンドに `TEXTLINT_SKIP=1` を付け、MCP は同じ内容のまま再実行すれば一度だけ通る。

## guard plugin

`agents/plugins/guard/` の plugin。
CLAUDE.md の規約のうち機械的に判定できるものを hook で確認する。
`git config --global` での書き換え (dotfiles のみ)、個人リポジトリで新しく作るブランチの名前、コミットメッセージの形式と日本語と `Co-Authored-By`、ベースブランチへの直接コミットは Bash の実行前に止める。
誤検知のときはコマンドの先頭に `GUARD_SKIP=1` を付ける。
`agents/claude` と `agents/codex` の対応する文書がずれたときは編集の直後に知らせる (`(Claude Code 固有)` か `(Codex 固有)` の付いた見出しのセクションは比較から外れる)。
dotfiles で `sheldon lock` と `mise install`、plugin の version 上げを忘れたとき、textlint の lockfile へ bin が戻ったときは応答の終わりに知らせる。

## pstack

開発の作業は pstack ([backnotprop/pstack](https://github.com/backnotprop/pstack)、upstream は cursor/plugins) に任せ、役割の重なる自前の skill・subagent・plugin は置かない。
入れ方は agent ごとに違う。
Claude Code は upstream の marketplace `cursor-plugins` から plugin `pstack@cursor-plugins` で入れる (Claude Code 向けの harness tree が upstream にしかないため)。
Antigravity は `agy plugin install https://github.com/backnotprop/pstack` で入れる (skill 版には Antigravity 向けの読み替え表 `docs/harness/` が付かず、組み込みの `/swarm` ともぶつかるため)。
Codex は `install-agent-skills.sh` が mirror を clone して `~/.codex/skills` に置く (mirror の `agents/openai.yaml` が自動起動を止める)。
skills.sh で `~/.agents/skills` に入れないのは、Antigravity もそこを読んで plugin 版と二重になるため。
どれも bootstrap が行う。
モデルの割り当ては各 agent で `setup-pstack` を一度実行して決める (Claude Code は `~/.claude/rules/pstack-models.md`、Antigravity は `~/.agents/pstack-models.md` に書かれる)。
skill を退役させたら `install-agent-skills.sh` の `retired` に名前を足す。
gh skill はコピーで入れるので、manifest から消すだけでは各マシンに残る。
