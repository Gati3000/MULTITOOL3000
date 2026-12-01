@echo off
setlocal EnableExtensions
title Gere Lab
set "Raw=https://raw.githubusercontent.com/Gati3000/MULTITOOL3000/main"
set "Distro=Debian"
set "Manifest=%TEMP%\Gere-Manifest.sh"
if not defined Gere_Lab_Branch set "Gere_Lab_Branch=Beta"
if not defined Gere_Lab_Tunnel set "Gere_Lab_Tunnel=0"

curl.exe -fsSL "%Raw%/Manifest.sh" -o "%Manifest%"
if errorlevel 1 (
  echo Error: no se pudo descargar Manifest.sh
  pause
  exit /b 1
)
for /f "usebackq tokens=1,* delims==" %%a in ("%Manifest%") do set "%%a=%%~b"

wsl.exe --status >nul 2>&1
if errorlevel 1 (
  echo Instalando WSL...
  powershell -NoProfile -Command "Start-Process wsl.exe -ArgumentList '--install','--no-distribution' -Verb RunAs -Wait"
  wsl.exe --status >nul 2>&1
  if errorlevel 1 (
    echo Reinicia Windows y pega de nuevo el mismo comando.
    pause
    exit /b 1
  )
)

wsl.exe -d %Distro% -u root -e true >nul 2>&1
if errorlevel 1 (
  echo Descargando %Distro%...
  wsl.exe --install -d %Distro% --no-launch
  if errorlevel 1 wsl.exe --install -d %Distro% --web-download --no-launch
  wsl.exe -d %Distro% -u root -e true >nul 2>&1
  if errorlevel 1 (
    debian.exe install --root
    wsl.exe -d %Distro% -u root -e true >nul 2>&1
    if errorlevel 1 (
      echo Error: no se pudo instalar %Distro%.
      pause
      exit /b 1
    )
  )
)

wsl.exe -d %Distro% -u root -e bash -c "passwd -S root | grep -q ' P '"
if errorlevel 1 (
  echo.
  echo Elige una contrasena para root. Es la que usaras para entrar al panel.
  wsl.exe -d %Distro% -u root -e passwd
  wsl.exe -d %Distro% -u root -e bash -c "passwd -S root | grep -q ' P '"
  if errorlevel 1 (
    echo Error: no se establecio la contrasena.
    pause
    exit /b 1
  )
)
echo.
echo Usuario: root.
echo Para cambiar la contrasena o crear un usuario pulsa T y escribe:
echo   passwd           ^(contrasena de root^)
echo   adduser NOMBRE   ^(nuevo usuario^)
echo   exit             ^(volver^)
echo Si no pulsas nada, en 30 segundos sigue solo ^(N^).
choice /c NT /t 30 /d N /m "Cambiar contrasena o usuario"
if errorlevel 2 wsl.exe -d %Distro% -u root

wsl.exe -d %Distro% -u root -e test -d /run/systemd/system
if errorlevel 1 (
  wsl.exe -d %Distro% -u root -e bash -c "if grep -qs '^\[boot\]' /etc/wsl.conf; then sed -i '/^\[boot\]/a systemd=true' /etc/wsl.conf; else printf '[boot]\nsystemd=true\n' >> /etc/wsl.conf; fi"
  wsl.exe --terminate %Distro%
  timeout /t 5 /nobreak >nul
)

wsl.exe -d %Distro% -u root -e bash -c "apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq %Gere_Lab_Wsl_Packages%"
if errorlevel 1 (
  echo Error: fallo la instalacion de paquetes.
  pause
  exit /b 1
)

wsl.exe -d %Distro% -u root -e bash -c "curl -fsSL %Raw%/Gere-Lab/WSL/Gere-Lab.sh -o /tmp/Gere-Lab.sh && Gere_Lab_Branch=%Gere_Lab_Branch% Gere_Lab_Bridge=1 Gere_Lab_Tunnel=%Gere_Lab_Tunnel% bash /tmp/Gere-Lab.sh"
if errorlevel 1 (
  echo Error: la instalacion no termino. Haz una captura de esta ventana.
  pause
  exit /b 1
)
echo.
echo Panel: http://localhost:%Gere_Lab_Port%
echo NO cierres esta ventana mientras uses el programa.
wsl.exe -d %Distro% -u root -e sleep infinity
