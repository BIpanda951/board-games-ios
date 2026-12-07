@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion

echo ========================================================
echo   Облачная сборка iOS (.ipa) через Codemagic
echo ========================================================

set "SECRETS_FILE=%~dp0codemagic_secrets.bat"
if not exist "%SECRETS_FILE%" (
    echo [ОШИБКА] Файл секретов не найден: %SECRETS_FILE%
    echo Скопируйте scripts\codemagic_secrets.example.bat в scripts\codemagic_secrets.bat
    echo и укажите свои CODEMAGIC_TOKEN и CODEMAGIC_APP_ID.
    pause
    exit /b 1
)

call "%SECRETS_FILE%"

if "%CODEMAGIC_TOKEN%"=="" goto :bad_secrets
if "%CODEMAGIC_APP_ID%"=="" goto :bad_secrets
if "%CODEMAGIC_TOKEN%"=="YOUR_CODEMAGIC_API_TOKEN" goto :bad_secrets
if "%CODEMAGIC_APP_ID%"=="YOUR_CODEMAGIC_APP_ID" goto :bad_secrets
goto :secrets_ok

:bad_secrets
echo [ОШИБКА] В файле scripts\codemagic_secrets.bat не заданы реальные CODEMAGIC_TOKEN / CODEMAGIC_APP_ID.
echo Откройте этот файл и впишите свой API-токен и ID приложения из Codemagic.
pause
exit /b 1

:secrets_ok
cd /d d:\board_games
if errorlevel 1 (
    echo [ОШИБКА] Не удалось перейти в папку d:\board_games
    pause
    exit /b 1
)

echo [1/3] Проверка изменений и отправка в GitHub (main)...
git add -A
git diff --cached --quiet
if errorlevel 1 (
    git commit -m "Автокоммит перед облачной сборкой iOS"
)
git push origin main
if errorlevel 1 (
    echo [ОШИБКА] Не удалось отправить изменения в GitHub (git push origin main).
    pause
    exit /b 1
)

echo [2/3] Запуск сборки в Codemagic и ожидание результата...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "$token = $env:CODEMAGIC_TOKEN; $appId = $env:CODEMAGIC_APP_ID;" ^
  "$headers = @{ 'x-auth-token' = $token; 'Content-Type' = 'application/json' };" ^
  "$body = @{ appId = $appId; workflowId = 'ios-workflow'; branch = 'main' } | ConvertTo-Json;" ^
  "$resp = Invoke-RestMethod -Method Post -Uri 'https://api.codemagic.io/builds' -Headers $headers -Body $body;" ^
  "$buildId = $resp.buildId;" ^
  "if (-not $buildId) { throw 'Codemagic не вернул buildId.' };" ^
  "Write-Host ('Сборка запущена, ID: ' + $buildId);" ^
  "while ($true) {" ^
  "  Start-Sleep -Seconds 20;" ^
  "  $info = Invoke-RestMethod -Method Get -Uri ('https://api.codemagic.io/builds/' + $buildId) -Headers $headers;" ^
  "  $st = $info.build.status;" ^
  "  Write-Host ('[' + (Get-Date -Format 'HH:mm:ss') + '] Статус сборки: ' + $st);" ^
  "  if ($st -eq 'finished') { break }" ^
  "  if ($st -eq 'failed' -or $st -eq 'canceled' -or $st -eq 'timeout') { throw ('Сборка завершилась со статусом: ' + $st) }" ^
  "}" ^
  "$artList = $info.build.artefacts; if (-not $artList) { $artList = $info.build.artifacts };" ^
  "$ipaArtifact = $artList | Where-Object { $_.name -like '*.ipa' } | Select-Object -First 1;" ^
  "if (-not $ipaArtifact) { throw 'Артефакт .ipa не найден в результатах сборки.' };" ^
  "$desktopDir = [Environment]::GetFolderPath('Desktop');" ^
  "if (-not $desktopDir) { $desktopDir = Join-Path $env:USERPROFILE 'Desktop' };" ^
  "$outPath = Join-Path $desktopDir 'Runner.ipa';" ^
  "Write-Host ('[3/3] Скачивание ' + $ipaArtifact.name + ' в ' + $outPath + '...');" ^
  "Invoke-WebRequest -Uri $ipaArtifact.url -Headers @{ 'x-auth-token' = $token } -OutFile $outPath;" ^
  "Write-Host ('[УСПЕХ] Готовый iOS-файл сохранён: ' + $outPath);"

if errorlevel 1 (
    echo [ОШИБКА] Не удалось выполнить облачную сборку или скачать Runner.ipa.
    pause
    exit /b 1
)

echo ========================================================
echo   Готово! Файл Runner.ipa на Рабочем столе.
echo ========================================================
pause
