# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.

"""Build the SK-RAFT User Manual, SK-RAFT_Manual.pdf, from the pages in docs.

Run it from any folder after you change the Markdown pages:

    python scripts/build_manual.py

The script converts each page of ``PAGES`` to a LaTeX chapter with pandoc and
``docs/manual/links.lua``, takes the release from
``api/python/skraft/_version.py``, and builds the PDF with the title page,
headers and revision history of ``docs/manual``. Links between pages become
links in the PDF; links to other files of the repository become GitHub links
on the main branch, as does the link in the footer of each page. The build
stops on a link to a heading that does not exist.

It needs pandoc 2.9 or later, and tectonic or a TeX distribution (pdflatex).
The result is ``docs/manual/SK-RAFT_Manual.pdf``; the work files are in
``docs/manual/build``.
"""

from __future__ import annotations

import argparse
import logging
import re
import shutil
import subprocess
import tempfile
from collections.abc import Sequence
from dataclasses import dataclass
from pathlib import Path

LOG = logging.getLogger("build_manual")

ROOT: Path = Path(__file__).resolve().parent.parent
MANUAL: Path = ROOT / "docs" / "manual"
BUILD: Path = MANUAL / "build"
CHAPTERS: Path = BUILD / "chapters"
FILTER: Path = MANUAL / "links.lua"
VERSION_FILE: Path = ROOT / "api" / "python" / "skraft" / "_version.py"
OUTPUT: Path = MANUAL / "SK-RAFT_Manual.pdf"
REPO_URL: str = "https://github.com/solidkosmos/sk-raft-client/blob"
# The branch of the GitHub links: the links to other files of the repository
# and the link in the footer of each page.
REPO_BRANCH: str = "main"
ENGINES: tuple[str, ...] = ("tectonic", "pdflatex", "xelatex")

# Pandoc Markdown reads pipe-table widths (GFM in pandoc 2.9 does not); the
# other extensions make it read the pages as GitHub does.
MARKDOWN: str = (
    "markdown+autolink_bare_uris+gfm_auto_identifiers"
    "-raw_tex-tex_math_dollars-smart-implicit_figures"
)

# pdflatex cannot set these characters in a listing; the folder trees use them.
TREE_CHARS: dict[str, str] = {"├": "+", "└": "+", "│": "|", "─": "-", "·": "-"}
# The width of a table, in pandoc columns (72 are the text width).
TABLE_WIDTH: int = 68
MD_LINK = re.compile(r"\[([^\]]*)\]\([^)]*\)")
MD_MARKUP = re.compile(r"[`*]")
HTML_IMG = re.compile(r'<img\s+src="([^"]+)"\s+alt="([^"]*)"[^>]*/?>')
HTML_COMMENT = re.compile(r"<!--.*?-->", re.DOTALL)
MISSING_DEST = re.compile(r"name\{([^}]*)\} has been referenced but does not exist")
SEPARATOR = re.compile(r"^\|(\s*:?-+:?\s*\|)+\s*$")
VERSION_RE = re.compile(r'^__version__\s*=\s*"([^"]+)"', re.MULTILINE)
PANDOC_VERSION_RE = re.compile(r"pandoc(?:\.exe)?\s+(\d+)\.(\d+)")
# Pandoc 3.8 replaced --listings with --syntax-highlighting=idiomatic.
PANDOC_IDIOMATIC: tuple[int, int] = (3, 8)


@dataclass(frozen=True, slots=True)
class Page:
    """One Markdown page of the manual."""

    name: str
    path: str  # relative to the root of sk-raft-client
    appendix: bool = False
    # A section of the chapter before it: its headings go one level down.
    section: bool = False


# The chapters of the PDF, in order. Add a new page of docs here.
PAGES: tuple[Page, ...] = (
    Page("introduction", "docs/introduction.md"),
    Page("get-started", "docs/get-started.md"),
    Page("concepts", "docs/concepts.md"),
    Page("requirements", "docs/requirements.md"),
    Page("installation", "docs/installation.md"),
    Page("server", "docs/server.md"),
    Page("gui", "docs/gui.md"),
    Page(
        "export-placement",
        "auxiliary_components/export_placement/README.md",
        section=True,
    ),
    Page("connection", "docs/connection.md"),
    Page("device-support", "docs/device-support.md"),
    Page("design-rules", "docs/design-rules.md"),
    Page("cheatsheet", "docs/cheatsheet.md"),
    Page("examples", "docs/examples.md"),
    Page("troubleshooting", "docs/troubleshooting.md"),
    Page("support", "docs/support.md"),
    Page("KNOWN_ISSUES", "KNOWN_ISSUES.md", appendix=True),
)


class BuildError(Exception):
    """A step of the build failed."""


def read_release() -> str:
    """Return the release of this client, from api/python/skraft/_version.py.

    Raises:
        BuildError: If the file has no version.
    """
    m = VERSION_RE.search(VERSION_FILE.read_text(encoding="utf-8"))
    if not m:
        raise BuildError(f"{VERSION_FILE} has no __version__")
    return m.group(1)


def visible(cell: str) -> str:
    """Return the text of a table cell as the reader sees it."""
    return MD_MARKUP.sub("", MD_LINK.sub(r"\1", cell)).strip()


def widen_tables(text: str) -> str:
    """Give each pipe-table column a width in proportion to its content.

    Pandoc takes the relative column widths of a wide pipe table from the
    number of dashes in its separator line.
    """
    lines = text.split("\n")
    for i, line in enumerate(lines):
        if i == 0 or not SEPARATOR.match(line):
            continue
        rows = [lines[i - 1]]
        j = i + 1
        while j < len(lines) and lines[j].startswith("|"):
            rows.append(lines[j])
            j += 1
        cells = [r.strip().strip("|").split("|") for r in rows]
        columns = [
            [visible(c[k]) for c in cells if k < len(c)] for k in range(len(cells[0]))
        ]
        # Each column gets a share of the width in proportion to its longest
        # cell, but at least its longest word (at most 30 characters, for long
        # paths), so that a word is not cut or run into the next column.
        least = [
            min(max((len(w) for v in col for w in v.split()), default=3) + 1, 30)
            for col in columns
        ]
        wanted = [min(max((len(v) for v in col), default=3), 70) for col in columns]
        share = [TABLE_WIDTH * w / sum(wanted) for w in wanted]
        width = [max(s, m) for s, m in zip(share, least)]
        excess = sum(width) - TABLE_WIDTH
        slack = sum(w - m for w, m in zip(width, least))
        if excess > 0:
            if slack >= excess:
                width = [w - excess * (w - m) / slack for w, m in zip(width, least)]
            else:
                # The longest words do not fit: shrink all columns alike.
                width = [w * TABLE_WIDTH / sum(width) for w in width]
        dashes = [max(3, round(w)) for w in width]
        lines[i] = "|" + "|".join("-" * d for d in dashes) + "|"
    return "\n".join(lines)


def prepare(text: str) -> str:
    """Make a page ready for pandoc: images, comments, trees and tables."""
    text = HTML_COMMENT.sub("", text)
    text = HTML_IMG.sub(lambda m: f"![{m.group(2)}]({m.group(1)})", text)
    for old, new in TREE_CHARS.items():
        text = text.replace(old, new)
    return widen_tables(text)


def pandoc_version() -> tuple[int, int]:
    """Return the version of pandoc as (major, minor).

    Raises:
        BuildError: If pandoc does not run or prints no version.
    """
    done = subprocess.run(
        ["pandoc", "--version"], capture_output=True, text=True, check=False
    )
    m = PANDOC_VERSION_RE.search(done.stdout)
    if done.returncode != 0 or not m:
        raise BuildError(f"pandoc --version failed:\n{done.stdout}{done.stderr}")
    return int(m.group(1)), int(m.group(2))


def convert(page: Page, work: Path, listings: str) -> None:
    """Convert one page to a LaTeX chapter in build/chapters.

    Raises:
        BuildError: If pandoc fails.
    """
    staged = work / f"{page.name}.md"
    source = ROOT / page.path
    staged.write_text(prepare(source.read_text(encoding="utf-8")), encoding="utf-8")
    parent = Path(page.path).parent.as_posix()
    # Paths relative to docs/manual, where LaTeX runs: no spaces of the
    # folder of the client reach LaTeX.
    cmd = [
        "pandoc",
        "-f",
        MARKDOWN,
        "-t",
        "latex",
        "--top-level-division=chapter",
        listings,
        f"--lua-filter={FILTER}",
        "-M",
        f"page={page.name}",
        "-M",
        f"shift={1 if page.section else 0}",
        "-M",
        f"pages={','.join(f'{p.name}={p.path}' for p in PAGES)}",
        "-M",
        f"repo_url={REPO_URL}/{REPO_BRANCH}",
        "-M",
        "figures=figures",
        "-M",
        f"basedir={'' if parent == '.' else parent}",
        "-M",
        "client=../..",
        "-M",
        f"root={ROOT.as_posix()}",
        "-o",
        str(CHAPTERS / f"{page.name}.tex"),
        str(staged),
    ]
    LOG.debug("%s", " ".join(cmd))
    done = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if done.returncode != 0:
        raise BuildError(f"pandoc failed on {page.path}:\n{done.stderr}")


def write_inputs(release: str) -> None:
    """Write build/release.tex and build/chapters/index.tex for main.tex."""
    (BUILD / "release.tex").write_text(
        "% Written by scripts/build_manual.py from _version.py.\n"
        f"\\newcommand{{\\SKVer}}{{{release}}}\n"
        # The document version is the release: one version for all.
        f"\\newcommand{{\\SKVersion}}{{{release}}}\n"
        # The GitHub folder of the branch, for the links in the footer.
        f"\\newcommand{{\\SKRepo}}{{{REPO_URL}/{REPO_BRANCH}}}\n",
        encoding="utf-8",
    )
    lines = ["% Written by scripts/build_manual.py. Do not edit."]
    in_appendix = False
    for p in PAGES:
        if p.appendix and not in_appendix:
            lines.append(r"\appendix")
            in_appendix = True
        # \clearpage first: the last page of the chapter before keeps its
        # own page name in the footer.
        lines.append(r"\clearpage")
        lines.append(rf"\SKSetPage{{{p.path}}}")
        lines.append(rf"\input{{build/chapters/{p.name}}}")
    lines.append(r"\clearpage")
    lines.append(r"\SKSetPage{}")
    (CHAPTERS / "index.tex").write_text("\n".join(lines) + "\n", encoding="utf-8")


def build_pdf(engine: str) -> Path:
    """Run the LaTeX engine on main.tex and return the PDF in build.

    Raises:
        BuildError: If the engine fails.
    """
    if engine == "tectonic":
        runs = [[engine, "--keep-logs", "--outdir", "build", "main.tex"]]
    else:
        cmd = [engine, "-interaction=nonstopmode", "-halt-on-error"]
        runs = [[*cmd, "-output-directory=build", "main.tex"]] * 2
    for cmd in runs:
        LOG.info("running %s", " ".join(cmd))
        done = subprocess.run(
            cmd,
            cwd=MANUAL,
            capture_output=True,
            text=True,
            errors="replace",
            check=False,
        )
        if done.returncode != 0:
            tail = "\n".join(done.stdout.splitlines()[-30:])
            raise BuildError(f"{engine} failed:\n{tail}\n{done.stderr}")
    return BUILD / "main.pdf"


def check_links() -> None:
    """Fail when a link of the PDF points to a heading that does not exist.

    Raises:
        BuildError: If the LaTeX log reports a missing link target.
    """
    log = BUILD / "main.log"
    if not log.is_file():
        LOG.warning("no %s: the links were not checked", log)
        return
    text = log.read_text(encoding="utf-8", errors="replace").replace("\n", "")
    missing = sorted(set(MISSING_DEST.findall(text)))
    if missing:
        raise BuildError(
            "links to missing headings (fix the anchor in the Markdown):\n  "
            + "\n  ".join(missing)
        )


def publish(pdf: Path) -> None:
    """Copy the PDF to docs/manual/SK-RAFT_Manual.pdf, replacing it at once."""
    with tempfile.NamedTemporaryFile(dir=MANUAL, suffix=".pdf", delete=False) as tmp:
        tmp_path = Path(tmp.name)
    try:
        shutil.copyfile(pdf, tmp_path)
        tmp_path.replace(OUTPUT)
    finally:
        tmp_path.unlink(missing_ok=True)


def main(argv: Sequence[str] | None = None) -> int:
    """Parse the arguments and build the manual."""
    parser = argparse.ArgumentParser(
        description="Build docs/manual/SK-RAFT_Manual.pdf from the pages in docs."
    )
    parser.add_argument(
        "--engine",
        type=str,
        choices=ENGINES,
        default=None,
        help="the LaTeX engine (default: the first of these that is installed)",
    )
    parser.add_argument(
        "--no-pdf",
        action="store_true",
        help="only convert the pages (docs/manual/build/chapters)",
    )
    parser.add_argument("-v", "--verbose", action="store_true", help="debug output")
    args = parser.parse_args(argv)
    logging.basicConfig(
        level=logging.DEBUG if args.verbose else logging.INFO, format="%(message)s"
    )
    try:
        if shutil.which("pandoc") is None:
            raise BuildError(
                "pandoc is not installed: https://pandoc.org/installing.html "
                "(Windows: winget install JohnMacFarlane.Pandoc)"
            )
        release = read_release()
        version = pandoc_version()
        if version < (2, 9):
            raise BuildError(
                f"pandoc {version[0]}.{version[1]} is too old: use 2.9 or later"
            )
        listings = (
            "--syntax-highlighting=idiomatic"
            if version >= PANDOC_IDIOMATIC
            else "--listings"
        )
        LOG.info("SK-RAFT %s, pandoc %d.%d", release, *version)
        CHAPTERS.mkdir(parents=True, exist_ok=True)
        work = BUILD / "md"
        work.mkdir(exist_ok=True)
        for page in PAGES:
            LOG.info("converting %s", page.path)
            convert(page, work, listings)
        write_inputs(release)
        if not args.no_pdf:
            engine = args.engine or next((e for e in ENGINES if shutil.which(e)), None)
            if engine is None:
                raise BuildError(
                    "no LaTeX engine: install tectonic (https://tectonic-typesetting"
                    ".github.io) or a TeX distribution with pdflatex"
                )
            pdf = build_pdf(engine)
            check_links()
            publish(pdf)
            print(OUTPUT)
    except BuildError as e:
        LOG.error("error: %s", e)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
