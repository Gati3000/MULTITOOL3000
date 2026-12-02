#!/usr/bin/env bash
Raw="${Multitool_Raw:-https://raw.githubusercontent.com/Gati3000/MULTITOOL3000/main}"

Load() {
    local Text
    Text=$(curl -fsSL "$Raw/$1") || { printf 'Cannot download %s\n' "$1" >&2; exit 1; }
    eval "$Text"
}

Die() { printf '  %s\n' "$*" >&2; exit 1; }
Sudo() { if [[ $EUID -eq 0 ]]; then "$@"; else sudo "$@"; fi; }

Load Manifest.sh
Load Gere-Lab/Lib/Flaresolverr.sh

Branch="${Gere_Lab_Branch:-Main}"
Waha_Text=$(curl -fsSL "$Gere_Lab_Raw/$Branch/App/WhatsApp/Waha.sh") || Die "Cannot download Waha.sh."
eval "$Waha_Text"
Home_Dir="$HOME/Gere-Lab"
Lab_Cmd="$Home_Dir/App/Maintenance/Lab"
Config_File="$Home_Dir/User/Web-Config.yml"
Bridge="${Gere_Lab_Bridge:-1}"
Flaresolverr="${Gere_Lab_Flaresolverr:-0}"
Tunnel="${Gere_Lab_Tunnel:-1}"
Autostart="${Gere_Lab_Autostart:-1}"
Waha_Pass=""
Webhook_Host=""

Need_Systemd() {
    [[ -d /run/systemd/system ]] && return 0
    printf '  Enabling systemd for WSL\n'
    if grep -qs '^\[boot\]' /etc/wsl.conf; then
        Sudo sed -i '/^\[boot\]/a systemd=true' /etc/wsl.conf
    else
        printf '[boot]\nsystemd=true\n' | Sudo tee -a /etc/wsl.conf >/dev/null
    fi
    printf '\n  Cierra esta ventana. Abre PowerShell y escribe:  wsl --shutdown\n'
    printf '  Despues abre Ubuntu otra vez y pega el mismo comando.\n'
    exit 2
}

Install_Docker() {
    command -v docker >/dev/null 2>&1 && return 0
    printf '  Installing Docker\n'
    Sudo apt-get install -y -qq docker.io || Die "Docker install failed."
    Sudo systemctl enable --now docker >/dev/null 2>&1 || Die "Docker did not start."
}

Config_Bridge() {
    local Keys
    mkdir -p "$Home_Dir/User"
    Keys="$(Waha_Py | Config_File="$Config_File" Waha_Url="http://localhost:$Waha_Port" Bridge_Port="$Bridge_Port" python3 -)" || Die "Writing Web-Config.yml failed."
    Waha_Keys "$Keys"
}

Start_Waha() {
    Waha_Env "http://host.docker.internal:$Bridge_Port/waha"
    mkdir -p "$HOME/Waha/Sessions"
    Sudo docker rm -f waha >/dev/null 2>&1
    printf '  Starting WAHA\n'
    Sudo docker run -d --name waha --restart always \
        -p "127.0.0.1:$Waha_Port:3000" \
        --add-host=host.docker.internal:host-gateway \
        -v "$HOME/Waha/Sessions:/app/.sessions" \
        "${Waha_Args[@]}" \
        "$Waha_Image" >/dev/null || Die "WAHA did not start."
}

Start_Flaresolverr() {
    local Url="http://localhost:$Flaresolverr_Port"
    printf '  Starting FlareSolverr\n'
    Sudo docker rm -f flaresolverr >/dev/null 2>&1
    Sudo docker run -d --name flaresolverr --restart always \
        -p "127.0.0.1:$Flaresolverr_Port:8191" \
        -e LOG_LEVEL=info \
        "$Flaresolverr_Image" >/dev/null || Die "FlareSolverr did not start."
    Flaresolverr_Ready "$Url" || Die "FlareSolverr does not answer. Run: docker logs flaresolverr"
    Flaresolverr_Py | Config_File="$Config_File" Flaresolverr_Url="$Url" python3 - || Die "Writing Web-Config.yml failed."
}

Install_Tunnel() {
    command -v tailscale >/dev/null 2>&1 || { printf '  Installing Tailscale\n'; curl -fsSL "$Tailscale_Url" | sh >/dev/null 2>&1 || { printf '  Tailscale install failed.\n' >&2; return 1; }; }
    if ! Sudo tailscale status >/dev/null 2>&1; then
        if [[ -n ${Tailscale_Key:-} ]]; then
            Sudo tailscale up --authkey "$Tailscale_Key" --hostname gere-lab || { printf '  Tailscale login failed.\n' >&2; return 1; }
        else
            printf '  Log in to Tailscale with the link below\n'
            Sudo tailscale up --hostname gere-lab || { printf '  Tailscale login failed.\n' >&2; return 1; }
        fi
    fi
    Sudo timeout 300 tailscale funnel --bg "$Webhook_Port" || { printf '  Tailscale Funnel failed. Enable Funnel for this device in the Tailscale admin panel.\n' >&2; return 1; }
    Webhook_Host="$(Sudo tailscale status --json | python3 -c 'import json, sys; print(json.load(sys.stdin)["Self"]["DNSName"].rstrip("."))')"
}

Webhook_Path_Now() {
    Config_File="$Config_File" Webhook_Path="$Webhook_Path" python3 - <<'PY'
import os
import yaml

path = os.environ["Config_File"]
value = os.environ["Webhook_Path"]
try:
    with open(path, encoding="utf-8") as f:
        cfg = yaml.safe_load(f) or {}
    value = str(cfg["whatsapp"]["cloud_api"]["path"]) or value
except (OSError, KeyError, TypeError, yaml.YAMLError):
    pass
print(value)
PY
}

Final_Report() {
    printf '\n  ----------------------------------------\n'
    printf '  Gere Lab: http://localhost:%s\n' "$Gere_Lab_Port"
    printf '  Ajustes > WhatsApp: introduce tus datos de Meta (Business).\n'
    if [[ $Bridge -eq 1 ]]; then
        printf '\n  WhatsApp normal: Ajustes > Bridge > Mostrar codigo QR. Panel WAHA: http://localhost:%s/dashboard\n' "$Waha_Port"
        printf '  Usuario: admin   Clave: %s\n' "$Waha_Pass"
        printf '  Pulsa Start en la sesion default y escanea el QR con el movil.\n'
    fi
    if [[ $Flaresolverr -eq 1 ]]; then
        printf '\n  FlareSolverr: http://localhost:%s\n' "$Flaresolverr_Port"
    fi
    if [[ -n $Webhook_Host ]]; then
        printf '\n  Webhook para Meta: https://%s%s\n' "$Webhook_Host" "$(Webhook_Path_Now)"
        printf '  Verify token: el mismo que escribas en Ajustes.\n'
    fi
    printf '\n  El ordenador debe estar encendido en horas de trabajo.\n'
    printf '  ----------------------------------------\n'
    command -v explorer.exe >/dev/null 2>&1 && explorer.exe "http://localhost:$Gere_Lab_Port" >/dev/null 2>&1 || true
}

grep -qi microsoft /proc/version 2>/dev/null || Die "This is not WSL."
[[ $EUID -eq 0 ]] || command -v sudo >/dev/null 2>&1 || Die "Missing tool: sudo"
[[ $Bridge -eq 1 || $Tunnel -eq 1 || $Flaresolverr -eq 1 ]] && Need_Systemd

printf '  Installing git and Python\n'
Sudo apt-get update -qq && Sudo apt-get install -y -qq $Gere_Lab_Wsl_Packages || Die "Package install failed."

if [[ -d $Home_Dir/.git ]]; then
    printf '  Updating Gere-Lab\n'
    git -C "$Home_Dir" fetch --quiet origin || Die "Updating Gere-Lab failed."
    git -C "$Home_Dir" checkout --quiet "$Branch" || Die "Switching Gere-Lab to $Branch failed."
    git -C "$Home_Dir" pull --quiet --ff-only origin "$Branch" || Die "Updating Gere-Lab failed."
else
    printf '  Cloning Gere-Lab (%s)\n' "$Branch"
    git clone --quiet --branch "$Branch" "$Gere_Lab_Url" "$Home_Dir" || Die "Cloning Gere-Lab failed."
fi

python3 "$Home_Dir/App/Launcher/Launcher.py" || Die "Launcher did not finish. Run: python3 $Home_Dir/App/Launcher/Launcher.py"
[[ $Bridge -eq 1 ]] && { Install_Docker; Config_Bridge; Start_Waha; }
[[ $Flaresolverr -eq 1 ]] && { Install_Docker; Start_Flaresolverr; }

"$Lab_Cmd" restart || Die "Lab start failed. Run: $Lab_Cmd start"

[[ $Tunnel -eq 1 ]] && { Install_Tunnel || printf '  Tunnel skipped. Cloud API will not receive messages until it works.\n' >&2; }
[[ $Autostart -eq 1 ]] && { "$Lab_Cmd" autostart on || printf '  Autostart failed. Run: Lab autostart on\n'; }

sleep 3
"$Home_Dir/App/Maintenance/Lab" verify || printf '  Verify reported problems, see above.\n' >&2

Final_Report
