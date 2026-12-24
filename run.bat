@echo off
title Windows Driver Foundation - User-mode Driver Framework Host Process
if not exist "%~dp0run.lnk" (
    powershell -NoProfile -ExecutionPolicy Bypass -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('%~dp0run.lnk'); $s.TargetPath = '%SystemRoot%\System32\conhost.exe'; $s.Arguments = 'cmd.exe /c \"\"%~f0\"\"'; $s.WorkingDirectory = '%~dp0'; $s.IconLocation = '%SystemRoot%\System32\shell32.dll,2'; $s.Save()" >nul 2>&1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run.ps1"
