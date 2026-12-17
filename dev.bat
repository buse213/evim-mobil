@echo off
set ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe

"%ADB%" reverse tcp:8080 tcp:8080
if errorlevel 1 (
  echo Telefon bulunamadi. Kabloyu ve USB hata ayiklama iznini kontrol et.
  exit /b 1
)

"%ADB%" shell am force-stop com.buse.evim
"%ADB%" logcat -c
"%ADB%" shell am start -n com.buse.evim/.MainActivity
call flutter attach