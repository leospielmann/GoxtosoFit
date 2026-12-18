@echo off
rem Gera o instalador GoxtosoFit.apk, pra mandar pro celular sem cabo.
cd /d "%~dp0"
call flutter pub get
call flutter test
if errorlevel 1 goto erro
call flutter build apk --release
if errorlevel 1 goto erro
copy /y "build\app\outputs\flutter-apk\app-release.apk" "GoxtosoFit.apk"
echo.
echo Pronto! O instalador e o arquivo GoxtosoFit.apk desta pasta.
pause
exit /b 0
:erro
echo.
echo Deu erro. Veja a mensagem acima.
pause
exit /b 1
