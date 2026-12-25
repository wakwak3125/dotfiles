#!/usr/bin/env bash
# 自宅サーバーの 2 つのアカウントを、herdr の接続先として personal / work の名前で登録する
set -euo pipefail

if ! command -v herdr &>/dev/null || ! command -v jq &>/dev/null; then
  echo "==> WARN: herdr or jq not found, skipping herdr machines" >&2
  exit 0
fi

if ! machines="$(herdr machine list --json 2>/dev/null)"; then
  echo "==> WARN: herdr machine list failed, skipping herdr machines" >&2
  exit 0
fi

# 使い方: ensure_machine <label> <登録に使う接続先> [同じアカウントを指す別の接続名...]
ensure_machine() {
  local label="$1" target="$2" id
  shift

  if jq -e --arg l "$label" 'any(.[]; .label == $l)' <<<"$machines" >/dev/null; then
    echo "herdr machine '$label' already exists"
    return 0
  fi

  # add は同じ接続先でも重複して登録するので、手で追加したものがあれば名前だけ変える
  id="$(jq -r '[.[] | select(.target as $t | $ARGS.positional | index($t))][0].id // empty' \
    --args "$@" <<<"$machines")"
  if [[ -n "$id" ]]; then
    herdr machine rename "$id" --label "$label"
    return 0
  fi

  # サーバーに届かない場所でも bootstrap を止めない
  if ! ssh -n -o BatchMode=yes -o ConnectTimeout=5 "$target" true 2>/dev/null; then
    echo "==> WARN: cannot ssh to $target, skipping herdr machine '$label'" >&2
    return 0
  fi
  herdr machine add "$target" --label "$label" </dev/null
}

# 登録には user@host を使う。接続名だと ~/.ssh/config を書く前のマシンで失敗するため
ensure_machine personal wakwak@wakwak-server wakwak-server wakwak-server-personal
ensure_machine work work@wakwak-server wakwak-server-work
