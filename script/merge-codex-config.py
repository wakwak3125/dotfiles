from pathlib import Path
from tempfile import NamedTemporaryFile

import tomlkit

source = Path(__file__).resolve().parents[1] / "agents/codex/global/config.toml"
target = Path.home() / ".codex/config.toml"
target.parent.mkdir(parents=True, exist_ok=True)
target = target.resolve()

original = target.read_text() if target.exists() else ""


def merge(dst, src):
    # dict.update だと [tui] のようなテーブルごと置き換わり、Codex が書き足したキーが消える
    for key, value in src.items():
        if key in dst and isinstance(dst[key], dict) and isinstance(value, dict):
            merge(dst[key], value)
        else:
            dst[key] = value


config = tomlkit.parse(original)
merge(config, tomlkit.parse(source.read_text()))
updated = tomlkit.dumps(config)

if updated != original:
    with NamedTemporaryFile(mode="w", dir=target.parent, delete=False) as temp:
        temp.write(updated)
    Path(temp.name).replace(target)
