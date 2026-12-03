@echo off
setlocal
rem Cloud configuration is supplied by the repository Compose file.
set "COMPOSE_FILE=%~dp0docker-compose.cloud.yml"
if /I "%~1"=="check" goto check
if /I "%~1"=="build" goto build
if /I "%~1"=="up" goto up
if /I "%~1"=="down" goto down
if /I "%~1"=="status" goto status
if /I "%~1"=="logs" goto logs
echo Usage: speaking-cloud.cmd check ^| build ^| up ^| down ^| status ^| logs
exit /b 2
:check
docker compose -p speaking-cloud -f "%COMPOSE_FILE%" config --quiet
exit /b %errorlevel%
:build
docker compose -p speaking-cloud -f "%COMPOSE_FILE%" build worker
exit /b %errorlevel%
:up
rem Operator must drain active jobs and stop the old worker before switching.
docker compose -p speaking-cloud -f "%COMPOSE_FILE%" up -d --build worker
exit /b %errorlevel%
:down
docker compose -p speaking-cloud -f "%COMPOSE_FILE%" down
exit /b %errorlevel%
:status
docker compose -p speaking-cloud -f "%COMPOSE_FILE%" ps -a
exit /b %errorlevel%
:logs
echo Raw SDK logs may contain sensitive data. Inspect locally; do not share blindly.
docker compose -p speaking-cloud -f "%COMPOSE_FILE%" logs --tail 60 worker
exit /b %errorlevel%
