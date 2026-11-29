@echo off
taskkill /f /im explorer.exe >nul 2>&1
del /f /q "%LocalAppData%\Microsoft\Windows\Explorer\iconcache*.db" >nul 2>&1
start explorer.exe
start "" "%windir%\System32\ie4uinit.exe" -show
del "%~f0" >nul 2>&1
