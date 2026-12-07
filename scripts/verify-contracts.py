#!/usr/bin/env python3
"""Verify that this repository ships what its contract claims.

Each component this repository ships has a contract document in `docs/reference/`, naming
it, stating its scope, and saying what it does not do. The README names every component. No
committed content names an internal host or a credential path.

    verify-contracts.py                 check every component

Exit status: 0 in order, 1 out of order.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs" / "reference"

COMPONENTS = {
    "eutopia-cli": "cli",
}

DOCUMENTS = sorted(COMPONENTS.values())

failures = 0


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def check(claim: str, ok: bool, detail: str = "") -> None:
    global failures
    if ok:
        print(f"ok   {claim}")
    else:
        failures += 1
        print(f"FAIL {claim}")
        if detail:
            print(f"     {detail}")


def test_every_component_has_a_document() -> None:
    missing = []
    for component, doc in COMPONENTS.items():
        path = DOCS / f"{doc}.md"
        if not path.exists():
            missing.append(f"{component}: no {doc}.md")
        elif component not in read(path) and component not in read(ROOT / "README.md"):
            missing.append(f"{component}: named in neither {doc}.md nor README")
    check("every component is named in a document", not missing, "; ".join(missing))


def test_every_document_has_a_scope() -> None:
    missing = [d for d in DOCUMENTS
               if not re.search(r"^#{2,4} (Scope|范围)$", read(DOCS / f"{d}.md"), re.M)]
    check("every document states its scope", not missing, ", ".join(missing))


def test_scope_states_what_it_excludes() -> None:
    vague = []
    for d in DOCUMENTS:
        text = read(DOCS / f"{d}.md")
        m = re.search(r"^#{2,4} (Scope|范围)\n\n(.*?)(?=\n#{1,4} )", text, re.S | re.M)
        if not m:
            continue
        body = re.sub(r"\s+", " ", m.group(2))
        if not re.search(r"(\bdoes not\b|\bdo not\b|不)", body, re.I):
            vague.append(d)
    check("every scope states what the document does not cover", not vague, ", ".join(vague))


def test_readme_lists_every_component() -> None:
    readme = read(ROOT / "README.md")
    missing = [c for c in COMPONENTS if c not in readme]
    check("the README names every component", not missing, ", ".join(missing))


def test_no_private_topology() -> None:
    pattern = re.compile(r"(astra-lab\.org|nb\.internal|10\.\d+\.\d+\.\d+|192\.168\.|\.kdbx|KeePass)")
    offenders = []
    for path in list(DOCS.glob("*.md")) + [ROOT / "README.md", ROOT / "AGENTS.md"]:
        for i, line in enumerate(read(path).splitlines(), 1):
            if pattern.search(line):
                offenders.append(f"{path.name}:{i}")
    check("committed content names no internal host or credential path",
          not offenders, ", ".join(offenders))


def test_a_shell_has_no_harness_logic() -> None:
    """A shell translates, forwards and renders; it does not reach into the harness."""
    text = read(DOCS / "cli.md").lower()
    check("the shell is stated to contain no harness logic",
          "no harness logic" in text or "contains no harness" in text)


def test_the_exit_status_is_the_answers_status() -> None:
    """The status says whether the task was answered, not whether the model was pleased."""
    text = read(DOCS / "cli.md").lower()
    check("the exit status is stated to be the answer's status",
          "answer's status" in text or "whether the task was answered" in text)


def test_no_component_grants_what_the_composition_did_not() -> None:
    vague = []
    for d in DOCUMENTS:
        text = read(DOCS / f"{d}.md").lower()
        if not any(k in text for k in ("composition", "组合", "the session", "会话")):
            vague.append(d)
    check("each component states what it does not decide",
          not vague, ", ".join(vague))


def test_each_component_says_what_it_is_not() -> None:
    vague = []
    for d in DOCUMENTS:
        text = read(DOCS / f"{d}.md").lower()
        if not any(k in text for k in ("is not", "does not do", "not a ", "不是")):
            vague.append(d)
    check("each component states what it is not", not vague, ", ".join(vague))


def test_no_capability_is_a_toggle() -> None:
    vague = []
    for d in DOCUMENTS:
        text = read(DOCS / f"{d}.md").lower()
        if not any(k in text for k in ('no "disabled" configuration', '没有「禁用」配置',
                                       'names none', '不列')):
            vague.append(d)
    check("each component states it has no disabled configuration",
          not vague, ", ".join(vague))


def main() -> int:
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for t in tests:
        t()
    print(f"\npassed: {len(tests) - failures}  failed: {failures}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
