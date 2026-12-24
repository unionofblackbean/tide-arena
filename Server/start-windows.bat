@echo off
chcp 65001 >nul 2>&1
setlocal EnableExtensions
title Tide Arena - Lobby Server

rem ============================================================
rem  Tide Arena - Windows one-click lobby server
rem  Standalone layout: TideArena.exe next to this Server folder.
rem  The exported exe itself runs the headless dedicated room servers,
rem  so no Godot installation is needed on the server machine.
rem  Source layout: Arena\project.godot next to this Server folder
rem  (falls back to a local Godot executable).
rem  Requirement: Python 3.8+ (standard library only).
rem  Env overrides: LISTEN_PORT / BIND / ROOM_PORT_BASE / ROOM_MAX
rem                 ROOM_IDLE / ROOM_LOG_DIR / GODOT_BIN / GAME_BIN
rem                 GAME_DIR / GAME_ARGS
rem  NOTE: keep this file pure ASCII (cmd chokes on non-ASCII batch lines).
rem ============================================================

pushd "%~dp0"
for %%i in ("%~dp0..") do set "ROOT=%%~fi"
set "ARENA=%ROOT%\Arena"
set "ARENA_URL=%ARENA:\=/%"

rem -- 1. Python 3 ---------------------------------------------
set "PY="
where py >nul 2>&1 && py -3 -c "import socketserver" >nul 2>&1 && set "PY=py -3"
if defined PY goto :py_ok
where python >nul 2>&1 && python -c "import socketserver" >nul 2>&1 && set "PY=python"
:py_ok
if defined PY goto :py_ready
echo [ERROR] Python 3 not found. Install Python 3.8+ and tick "Add python.exe to PATH".
echo         https://www.python.org/downloads/
echo.
pause
popd
exit /b 1
:py_ready

rem -- 2. dedicated server executable --------------------------
if defined GAME_BIN goto :game_env_ready
if exist "%ROOT%\TideArena.exe" goto :use_exported_exe
goto :use_source_checkout

:use_exported_exe
set "GAME_BIN=%ROOT%\TideArena.exe"
set "GAME_DIR=%ROOT%"
set "GAME_ARGS="
set "GAME_MODE=exported TideArena.exe (embedded pck)"
goto :game_ready

:use_source_checkout
if not exist "%ARENA%\project.godot" goto :no_game
call :find_godot
if not defined GODOT_BIN goto :no_godot
set "GODOT_BIN=%GODOT_BIN:"=%"
if "%GODOT_BIN%"=="" goto :no_godot
if not exist "%GODOT_BIN%" goto :no_godot_path
set "GAME_BIN=%GODOT_BIN%"
set "GAME_DIR=%ROOT%"
set "GAME_ARGS=--path "%ARENA_URL%""
set "GAME_MODE=source project via Godot"
goto :game_ready

:game_env_ready
if not defined GAME_DIR set "GAME_DIR=%ROOT%"
if not defined GAME_MODE set "GAME_MODE=custom GAME_BIN"

:game_ready
rem -- 3. lobby env -------------------------------------------
if not defined ROOM_LOG_DIR set "ROOM_LOG_DIR=%TEMP%\tide-arena-lobby"
if not exist "%ROOM_LOG_DIR%" mkdir "%ROOM_LOG_DIR%"
if not defined LISTEN_PORT set "LISTEN_PORT=8080"
if not defined BIND set "BIND=0.0.0.0"
if not defined ROOM_PORT_BASE set "ROOM_PORT_BASE=27700"

rem -- 4. port check ------------------------------------------
netstat -ano -p tcp | findstr /r /c:":%LISTEN_PORT% .*LISTENING" >nul 2>&1
if not errorlevel 1 goto :port_busy

echo ============================================================
echo   Tide Arena - lobby server (Windows one-click)
echo   Lobby TCP   : 127.0.0.1:%LISTEN_PORT%   (TAL v1)
echo   Python      : %PY%
echo   Dedicated   : %GAME_MODE%
echo   Server bin  : %GAME_BIN%
echo   Work dir    : %GAME_DIR%
echo   Room ports  : UDP %ROOM_PORT_BASE%+
echo   Room logs   : %ROOM_LOG_DIR%
echo ------------------------------------------------------------
echo   Enter the lobby address in the client under server settings.
echo   Local test from another shell:
echo     TideArena.exe -- --lobby 127.0.0.1:%LISTEN_PORT%
echo   Keep this window open. Press Ctrl+C or close it to stop.
echo ============================================================
echo.

rem -- 5. start -------------------------------------------------
%PY% "%~dp0lobby_server.py"
set "LOBBY_EXIT=%ERRORLEVEL%"
echo.
echo Lobby server exited.
pause
popd
endlocal & exit /b %LOBBY_EXIT%

rem ============ errors / subroutines =========================

:no_game
echo [ERROR] TideArena.exe not found next to this Server folder, and no Arena\project.godot.
echo         Standalone layout:  TideArena.exe + Server\start-windows.bat
echo         Source layout:      Arena\project.godot + Server\start-windows.bat
echo.
pause
popd
exit /b 1

:no_godot
echo [ERROR] Godot executable not found for the source checkout layout.
echo         Do ONE of these:
echo         1) in the repo root run:
echo              git config --local godot.bin "D:\path\to\Godot_v4.7.2-stable_win64_console.exe"
echo         2) set env var GODOT_BIN to Godot's *_console.exe
echo         3) put Godot's folder in PATH as godot.exe
echo         Or place this Server folder next to the exported TideArena.exe.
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

:port_busy
echo [ERROR] Port %LISTEN_PORT% is already in use (lobby already running, or another app).
echo         Check the configured TCP port, or pick another port:
echo             set LISTEN_PORT=8090
echo.
pause
popd
exit /b 1

:find_godot
if defined GODOT_BIN goto :eof
call :godot_from_git_config
if defined GODOT_BIN goto :eof
call :godot_from_path godot4
if defined GODOT_BIN goto :eof
call :godot_from_path godot
goto :eof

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