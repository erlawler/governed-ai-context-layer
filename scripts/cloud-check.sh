#!/usr/bin/env bash
# Run only from a trusted checkout. Never commit or push from this command.
set -euo pipefail
cd "$(dirname "$0")/.."
if (( $# > 1 )) || [[ ${1:-} != "" && ${1:-} != --setup ]]; then
  echo "Usage: bash scripts/cloud-check.sh [--setup]" >&2
  exit 2
fi
git rev-parse --verify HEAD
test -s AGENTS.md
for skill in .agents/skills/*/SKILL.md; do
  alias_path=".claude/skills/${skill#.agents/skills/}"
  if [[ ! -s $skill || ! "$skill" -ef "$alias_path" ]]; then
    echo "Missing shared skill or broken Claude link: $skill" >&2
    exit 1
  fi
done
python3 --version
if [[ ${1:-} == --setup ]]; then exit 0; fi
python3 -I - <<'PY'
from pathlib import Path
from urllib.parse import unquote, urlsplit
import re

docs = [Path(name) for name in ("README.md", "SECURITY.md", "AGENTS.md")]
readme = docs[0].read_text(encoding="utf-8")
assert readme.startswith("# Building a Governed AI Context Layer\n"), "Check README title"
assert "[CC BY 4.0](LICENSE)" in readme, "Check license link"
license_text = Path("LICENSE").read_text(encoding="utf-8")
assert license_text.startswith("Attribution 4.0 International\n"), "Check CC BY license"
count = 0
for doc in docs:
    prose = re.sub(r"^```.*?^```$", "", doc.read_text(encoding="utf-8"), flags=re.M | re.S)
    for link in re.findall(r"\]\(([^)\s]+)\)", prose):
        url = urlsplit(link)
        if url.scheme or url.netloc or not url.path:
            continue
        target = (doc.parent / unquote(url.path)).resolve()
        assert Path.cwd() in target.parents and target.is_file(), (doc, link)
        count += 1
print(f"Checked {len(docs)} documents, {count} local file links, title and license")
PY
