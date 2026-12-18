@echo off
rem Instala (ou atualiza) o app no celular conectado, sem apagar teus dados.
cd /d "%~dp0"
echo Quando o app abrir no celular, aperta Q aqui pra terminar.
call flutter run --release
pause
