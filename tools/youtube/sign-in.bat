@echo off
rem Double-click to connect the YouTube channel. See README.md.
where py >nul 2>nul && (py "%~dp0youtube.py" sign-in) || (python "%~dp0youtube.py" sign-in)
pause
