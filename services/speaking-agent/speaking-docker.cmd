@echo off
setlocal
rem No secrets in this script, argv, image or Compose environment.
if not defined TN_SPEAKING_SECRETS_DIR for %%I in ("%~dp0..\..\.local\secrets") do set "TN_SPEAKING_SECRETS_DIR=%%~fI"
if not defined TN_LIVEKIT_CONFIG set "TN_LIVEKIT_CONFIG=%TN_SPEAKING_SECRETS_DIR%\livekit.yaml"
set "COMPOSE_FILE=%~dp0docker-compose.livekit.yml"
if /I "%~1"=="up" goto up
if /I "%~1"=="down" goto down
if /I "%~1"=="status" goto status
if /I "%~1"=="logs" goto logs
if /I "%~1"=="build" goto build
if /I "%~1"=="check" goto check
echo Usage: speaking-docker.cmd up ^| down ^| status ^| logs ^| build ^| check
exit /b 2
:validate
if not exist "%TN_LIVEKIT_CONFIG%" (
  echo Missing external LiveKit configuration file.
  exit /b 1
)
for %%F in (livekit-api-key livekit-api-secret speaking-agent-token gemini-api-key) do (
  if not exist "%TN_SPEAKING_SECRETS_DIR%\%%F" (
    echo Missing external secret file: %%F
    exit /b 1
  )
)
exit /b 0
:up
call :validate
if errorlevel 1 exit /b 1
docker compose -p speaking-agent -f "%COMPOSE_FILE%" up -d --build
exit /b %errorlevel%
:build
call :validate
if errorlevel 1 exit /b 1
docker compose -p speaking-agent -f "%COMPOSE_FILE%" build worker
exit /b %errorlevel%
:down
docker compose -p speaking-agent -f "%COMPOSE_FILE%" down
exit /b %errorlevel%
:status
docker compose -p speaking-agent -f "%COMPOSE_FILE%" ps -a
exit /b %errorlevel%
:logs
docker compose -p speaking-agent -f "%COMPOSE_FILE%" logs --tail 60 worker
exit /b %errorlevel%
:check
call :validate
if errorlevel 1 exit /b 1
docker compose -p speaking-agent -f "%COMPOSE_FILE%" config --quiet
exit /b %errorlevel%
