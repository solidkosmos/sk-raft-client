@echo off
rem SPDX-License-Identifier: Apache-2.0
rem Copyright (C) 2026 SOLIDKOSMOS S.A.
rem
rem Build the SK-RAFT User Manual, docs\manual\SK-RAFT_Manual.pdf, from the
rem Markdown pages in docs. Double-click this file after you change a page.
rem It needs pandoc, and tectonic or a TeX distribution (pdflatex).
cd /d "%~dp0.."
if errorlevel 1 (
    echo Error: cannot open the folder %~dp0..
    pause
    exit /b 1
)
set "PY=python"
if exist ".venv\Scripts\python.exe" set "PY=.venv\Scripts\python.exe"
"%PY%" scripts\build_manual.py %*
if errorlevel 1 (
    echo.
    echo The manual was not built: see the messages above.
    pause
    exit /b 1
)
echo.
echo The manual is ready: docs\manual\SK-RAFT_Manual.pdf
pause
