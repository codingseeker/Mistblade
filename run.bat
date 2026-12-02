@echo off
setlocal
set "DIR=%~dp0"
set "GAME=%DIR%gem-cultivation.love"

if not exist "%GAME%" set "GAME=%DIR%"

set "LOVE=love"
if exist "%DIR%love.exe" set "LOVE=%DIR%love.exe"

where %LOVE% >nul 2>&1
if errorlevel 1 (
  echo LÖVE 11.5 was not found. Install it from https://love2d.org/ and add
  echo love.exe to PATH, or place love.exe next to this file.
  exit /b 1
)

start "" "%LOVE%" "%GAME%"