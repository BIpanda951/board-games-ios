@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion

echo ========================================================
echo   Сборка релизного APK (Android / E-Ink Digma Pro Moon)
echo ========================================================

set "JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot"
set "ANDROID_HOME=C:\Android\Sdk"
set "PATH=C:\flutter\bin;%JAVA_HOME%\bin;%ANDROID_HOME%\platform-tools;%PATH%"

cd /d d:\board_games
if errorlevel 1 (
    echo [ОШИБКА] Не удалось перейти в папку d:\board_games
    pause
    exit /b 1
)

echo [1/4] Обновление зависимостей Flutter...
call flutter pub get
if errorlevel 1 (
    echo [ОШИБКА] Не удалось выполнить flutter pub get.
    pause
    exit /b 1
)

echo [2/4] Сборка релизного APK...
call flutter build apk --release
if errorlevel 1 (
    echo [ОШИБКА] Сборка APK завершилась с ошибкой.
    pause
    exit /b 1
)

set "DESKTOP_DIR="
for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('Desktop')"`) do set "DESKTOP_DIR=%%D"
if not defined DESKTOP_DIR set "DESKTOP_DIR=%USERPROFILE%\Desktop"
set "APK_SRC=d:\board_games\build\app\outputs\flutter-apk\app-release.apk"
set "APK_DST=%DESKTOP_DIR%\BoardGames.apk"

if not exist "%APK_SRC%" (
    echo [ОШИБКА] Собранный файл %APK_SRC% не найден!
    pause
    exit /b 1
)

echo [3/4] Копирование APK на Рабочий стол...
copy /Y "%APK_SRC%" "%APK_DST%" >nul
if errorlevel 1 (
    echo [ОШИБКА] Не удалось скопировать файл на Рабочий стол.
    pause
    exit /b 1
)
echo Готово: %APK_DST%

echo [4/4] Поиск подключённого Android-устройства по USB (adb)...
set "DEVICE_ID="
for /f "skip=1 tokens=1,2" %%a in ('adb devices') do (
    if "%%b"=="device" (
        if not defined DEVICE_ID set "DEVICE_ID=%%a"
    )
)

if defined DEVICE_ID (
    echo Найдено устройство: %DEVICE_ID%. Устанавливаю приложение...
    adb -s %DEVICE_ID% install -r "%APK_DST%"
    if errorlevel 1 (
        echo [ПРЕДУПРЕЖДЕНИЕ] Ошибка при установке через adb, но файл APK сохранён на Рабочем столе.
    ) else (
        echo [УСПЕХ] Приложение успешно установлено на устройство %DEVICE_ID%!
    )
) else (
    echo Подключённых устройств adb не обнаружено — установка пропущена.
    echo APK сохранён на Рабочий стол: %APK_DST%
)

echo ========================================================
echo   Готово!
echo ========================================================
pause
