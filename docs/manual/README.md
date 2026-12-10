# The PDF of the manual

This folder builds `SK-RAFT_Manual.pdf`, the SK-RAFT User Manual that the installer ships and that each [GitHub release](https://github.com/solidkosmos/sk-raft-client/releases) has as a file. The text is not here: it is the Markdown pages in [`docs`](../README.md) and [`KNOWN_ISSUES.md`](../../KNOWN_ISSUES.md). Change those, then build the PDF again.

## Build

From the root of the repository:

```
python scripts/build_manual.py
```

Or double-click `scripts\build_manual.bat` (Linux: `sh scripts/build_manual.sh`). The result is `docs/manual/SK-RAFT_Manual.pdf`.

The build needs [pandoc](https://pandoc.org/installing.html) 2.9 or later (Windows: `winget install JohnMacFarlane.Pandoc`), and [tectonic](https://tectonic-typesetting.github.io) or a TeX distribution with pdflatex. It takes the release and the document version on the title page from `api/python/skraft/_version.py`, so the PDF always matches the version of the client. It stops if a link points to a heading that does not exist.

## When the text changes

1. Change the Markdown pages. To add a page, also add it to `PAGES` in `scripts/build_manual.py`.
2. In `main.tex`, set `\SKDate`.
3. Add a row to `revision-history.tex`: the release, the date and one or two sentences on what changed. The document version is the release, for example `1.0.13-beta.4`; the script puts it on the title page.
4. Build the PDF.

## Publish it with a release

The links in the PDF to other files of the repository, and the link in the footer of each page, point to the `main` branch on GitHub. Merge the release into `main` before you publish the PDF, so that the files are there:

```
python scripts/release.py v<version>
git push origin dev
git push origin v<version>
python scripts/build_manual.py
gh release create v<version> docs/manual/SK-RAFT_Manual.pdf --prerelease --title "SK-RAFT <version>" --notes "See CHANGELOG.md. The user manual is attached."
```

Then change the version in the download link of the manual in `README.md` and `docs/README.md`. Leave out `--prerelease` for a release without a pre-release label. To replace the PDF of a release that exists: `gh release upload v<version> docs/manual/SK-RAFT_Manual.pdf --clobber`. Without the GitHub CLI (`winget install --id GitHub.cli`, then `gh auth login`), attach the PDF on the release page of GitHub. Give the same PDF to the installer build (`--manual`). The PDF is not committed to git.

## Files

| File | Content |
| --- | --- |
| `main.tex` | Title, document version, date, classification, and the order of the parts |
| `sk-manual.sty` | Layout, title page, headers, listing styles |
| `revision-history.tex` | The revision history of the document |
| `links.lua` | The pandoc filter: links, anchors, figures and screenshot tables |
| `figures/` | PDF versions of the SVG figures in `docs/images` |
| `figures/sk-raft-logo.pdf`, `figures/logo-12b-white.png` | The SK-RAFT and SolidKosmos logos of the title page and the back page |
| `build/` | Work files of the build (not in git) |
