#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.
#
# Build the SK-RAFT User Manual, docs/manual/SK-RAFT_Manual.pdf, from the
# Markdown pages in docs. In a terminal, type:
#
#   sh scripts/build_manual.sh
#
# It needs pandoc, and tectonic or a TeX distribution (pdflatex).
set -u

cd "$(dirname "$0")/.." || exit 1
py=python3
[ -x .venv/bin/python ] && py=.venv/bin/python
"$py" scripts/build_manual.py "$@"
