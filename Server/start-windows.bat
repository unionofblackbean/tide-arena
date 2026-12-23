@echo off
chcp 65001 >nul 2>&1
setlocal EnableExtensions
title Tide Arena - Lobby Server

rem ============================================================
rem  Tide Arena - Windows one-click lobby server
rem  Double-click: starts the room lobby on port 8080 (HTTP) and
rem  lets Godot spawn dedicated match servers on demand.
rem  Optional arg:  start-windows.bat 2   (auto-start with 2 players, default 6)
rem  Env overrides: GODOT_BIN / ROOM_AUTO / ROOM_PORT_BASE / ROOM_MAX
rem                 LISTEN_PORT / BIND / ROOM_LOG_DIR
rem  NOTE: keep this file pure ASCII (cmd chokes on non-ASCII batch lines).
rem ============================================================

if not "%~1"=="" set "ROOM_AUTO=%~1"

pushd "%~dp0"
for %%i in ("%~dp0..") do set "ROOT=%%~fi"
for %%i in ("%ROOT%\Arena") do set "ARENA=%%~fi"
set "ARENA_URL=%ARENA:\=/%"

rem -- 1. Python 3 ---------------------------------------------
set "PY="
where py >nul 2>&1 && py -3 -c "import http.server" >nul 2>&1 && set "PY=py -3"
if defined PY goto :py_ok
where python >nul 2>&1 && python -c "import http.server" >nul 2>&1 && set "PY=python"
:py_ok
if defined PY goto :py_ready
echo [ERROR] Python 3 not found. Install Python 3.8+ and tick "Add python.exe to PATH".
echo         https://www.python.org/downloads/
echo.
pause
popd
exit /b 1
:py_ready

rem -- 2. Godot: env GODOT_BIN -> repo git config godot.bin -> PATH --
if defined GODOT_BIN goto :godot_found
call :godot_from_git_config
if defined GODOT_BIN goto :godot_found
call :godot_from_path godot4
if defined GODOT_BIN goto :godot_found
call :godot_from_path godot
if defined GODOT_BIN goto :godot_found
goto :no_godot

:godot_found
set "GODOT_BIN=%GODOT_BIN:"=%"
if "%GODOT_BIN%"=="" goto :no_godot
if not exist "%GODOT_BIN%" goto :no_godot_path

rem -- 3. game project ----------------------------------------
if not exist "%ARENA%\project.godot" goto :no_arena

rem -- 4. lobby env -------------------------------------------
set "GAME_BIN=%GODOT_BIN%"
set "GAME_ARGS=--path "%ARENA_URL%""
set "GAME_DIR=%ROOT%"
if not defined ROOM_LOG_DIR set "ROOM_LOG_DIR=%TEMP%\tide-arena-lobby"
if not exist "%ROOM_LOG_DIR%" mkdir "%ROOM_LOG_DIR%"
if not defined LISTEN_PORT set "LISTEN_PORT=8080"
if not defined BIND set "BIND=0.0.0.0"
if not defined ROOM_PORT_BASE set "ROOM_PORT_BASE=27700"

rem -- 5. port check ------------------------------------------
netstat -ano -p tcp | findstr /r /c:":%LISTEN_PORT% .*LISTENING" >nul 2>&1
if not errorlevel 1 goto :port_busy

echo ============================================================
echo   Tide Arena - lobby server (Windows one-click)
echo   Lobby URL   : http://127.0.0.1:%LISTEN_PORT%   (check: /healthz)
echo   Python      : %PY%
echo   Godot       : %GODOT_BIN%
echo   Game project: %ARENA%
echo   Room ports  : UDP %ROOM_PORT_BASE%+
echo   Room logs   : %ROOM_LOG_DIR%
echo ------------------------------------------------------------
echo   Keep this window open. Press Ctrl+C or close it to stop.
echo ============================================================
echo.

rem -- 6. start -------------------------------------------------
%PY% "%~dp0lobby_server.py"
echo.
echo Lobby server exited.
pause
popd
endlocal
exit /b 0

rem ============ errors / subroutines =========================

:no_godot
echo [ERROR] Godot executable not found.
echo         Do ONE of these:
echo         1) in the repo root run:
echo              git config --local godot.bin "D:\path\to\Godot_v4.7.2-stable_win64_console.exe"
echo         2) set env var GODOT_BIN to Godot's *_console.exe
echo         3) put Godot's folder in PATH as godot.exe
echo         Then run this file again.
echo.
pause
popd
exit /b 1

:no_godot_path
echo [ERROR] GODOT_BIN points to a file that does not exist:
echo         %GODOT_BIN%
echo         Check: git config --local godot.bin  /  env var GODOT_BIN
echo.
pause
popd
exit /b 1

:no_arena
echo [ERROR] Game project not found: %ARENA%\project.godot
echo         Keep this file inside the repo Server folder (next to Arena) and run again.
echo.
pause
popd
exit /b 1

:port_busy
echo [ERROR] Port %LISTEN_PORT% is already in use (lobby already running, or another app).
echo         Check http://127.0.0.1:%LISTEN_PORT%/healthz , or pick another port:
echo             set LISTEN_PORT=8090
echo.
pause
popd
exit /b 1

:godot_from_git_config
set "GIT="
where git >nul 2>&1 && set "GIT=git"
if not defined GIT (
  for /f "delims=" %%d in ('dir /b /ad "%LOCALAPPDATA%\GitHubDesktop\app-*" 2^>nul') do (
    if not defined GIT if exist "%LOCALAPPDATA%\GitHubDesktop\%%d\resources\app\git\cmd\git.exe" set "GIT=%LOCALAPPDATA%\GitHubDesktop\%%d\resources\app\git\cmd\git.exe"
  )
)
if not defined GIT if exist "%ProgramFiles%\Git\cmd\git.exe" set "GIT=%ProgramFiles%\Git\cmd\git.exe"
if not defined GIT goto :eof
for /f "usebackq delims=" %%i in (`call "%GIT%" -C "%ROOT%" config --local godot.bin 2^>nul`) do set "GODOT_BIN=%%i"
goto :eof

:godot_from_path
for /f "delims=" %%p in ('where %~1 2^>nul') do (
  if not defined GODOT_BIN set "GODOT_BIN=%%p"
)
goto :eof
