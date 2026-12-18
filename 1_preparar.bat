@echo off
rem Baixa os pacotes, roda os testes e confere se falta instalar algo.
cd /d "%~dp0"
where flutter >nul 2>nul
if errorlevel 1 (
  echo Nao achei o Flutter. Instale seguindo https://docs.flutter.dev/install
  pause
  exit /b 1
)
call flutter pub get
if errorlevel 1 goto erro
call flutter test
if errorlevel 1 goto erro
call flutter doctor
echo.
echo Pronto! Agora rode o 2_instalar_no_celular.bat (com cabo) ou o 3_gerar_apk.bat (sem cabo).
pause
exit /b 0
:erro
echo.
echo Deu erro. Veja a mensagem acima.
pause
exit /b 1
