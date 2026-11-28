#!/usr/bin/env bash
Raw="${Multitool_Raw:-https://raw.githubusercontent.com/Gati3000/MULTITOOL3000/main}"

Load() {
    local Text
    Text=$(curl -fsSL "$Raw/$1") || { printf 'Cannot download %s\n' "$1" >&2; exit 1; }
    eval "$Text"
}

Die() { printf '  %s\n' "$*" >&2; exit 1; }

Load Manifest.sh

Branch="${Gere_Lab_Branch:-Main}"
Home_Dir="$HOME/Gere-Lab"
Lab_Cmd="$Home_Dir/App/Maintenance/Lab"
Config_File="$Home_Dir/User/Web-Config.yml"
Bridge="${Gere_Lab_Bridge:-0}"
Tunnel="${Gere_Lab_Tunnel:-0}"
Autostart="${Gere_Lab_Autostart:-1}"
Waha_Pass=""
Webhook_Host=""

Need_Systemd() {
    [[ -d /run/systemd/system ]] && return 0
    printf '  Enabling systemd for WSL\n'
    if grep -qs '^\[boot\]' /etc/wsl.conf; then
        sudo sed -i '/^\[boot\]/a systemd=true' /etc/wsl.conf
    else
        printf '[boot]\nsystemd=true\n' | sudo tee -a /etc/wsl.conf >/dev/null
    fi
    printf '\n  Cierra esta ventana. Abre PowerShell y escribe:  wsl --shutdown\n'
    printf '  Despues abre Ubuntu otra vez y pega el mismo comando.\n'
    exit 0
}

Install_Docker() {
    command -v docker >/dev/null 2>&1 && return 0
    printf '  Installing Docker\n'
    sudo apt-get install -y -qq docker.io || Die "Docker install failed."
    sudo systemctl enable --now docker >/dev/null 2>&1 || Die "Docker did not start."
}

Config_Bridge() {
    local Keys
    mkdir -p "$Home_Dir/User"
    Keys="$(Config_File="$Config_File" Waha_Port="$Waha_Port" Bridge_Port="$Bridge_Port" python3 - <<'PY'
import os
import secrets
import yaml

path = os.environ["Config_File"]
cfg = {}
if os.path.exists(path):
    with open(path, encoding="utf-8") as f:
        cfg = yaml.safe_load(f) or {}
whatsapp = cfg.get("whatsapp") if isinstance(cfg.get("whatsapp"), dict) else {}
bridge = whatsapp.get("bridge") if isinstance(whatsapp.get("bridge"), dict) else {}
bridge.setdefault("hmac_key", secrets.token_hex(24))
bridge.setdefault("api_key", secrets.token_hex(16))
bridge["enabled"] = True
bridge["url"] = "http://localhost:" + os.environ["Waha_Port"]
bridge["session"] = "default"
bridge["port"] = int(os.environ["Bridge_Port"])
whatsapp["bridge"] = bridge
cfg["whatsapp"] = whatsapp
part = path + ".part"
fd = os.open(part, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w", encoding="utf-8") as f:
    yaml.safe_dump(cfg, f, allow_unicode=True, sort_keys=False)
os.replace(part, path)
print(bridge["hmac_key"], bridge["api_key"])
PY
)" || Die "Writing Web-Config.yml failed."
    Hmac_Key="${Keys%% *}"
    Api_Key="${Keys##* }"
}

Start_Waha() {
    Waha_Pass="$(python3 -c 'import secrets; print(secrets.token_hex(6))')"
    mkdir -p "$HOME/Waha/Sessions"
    sudo docker rm -f waha >/dev/null 2>&1
    printf '  Starting WAHA\n'
    sudo docker run -d --name waha --restart always \
        -p "127.0.0.1:$Waha_Port:3000" \
        --add-host=host.docker.internal:host-gateway \
        -v "$HOME/Waha/Sessions:/app/.sessions" \
        -e WAHA_API_KEY="$Api_Key" \
        -e WAHA_DASHBOARD_USERNAME=admin \
        -e WAHA_DASHBOARD_PASSWORD="$Waha_Pass" \
        -e WHATSAPP_START_SESSION=default \
        -e WHATSAPP_HOOK_URL="http://host.docker.internal:$Bridge_Port/waha" \
        -e WHATSAPP_HOOK_EVENTS=message \
        -e WHATSAPP_HOOK_HMAC_KEY="$Hmac_Key" \
        "$Waha_Image" >/dev/null || Die "WAHA did not start."
}

Install_Tunnel() {
    command -v tailscale >/dev/null 2>&1 || { printf '  Installing Tailscale\n'; curl -fsSL "$Tailscale_Url" | sh >/dev/null 2>&1 || Die "Tailscale install failed."; }
    if ! sudo tailscale status >/dev/null 2>&1; then
        if [[ -n ${Tailscale_Key:-} ]]; then
            sudo tailscale up --authkey "$Tailscale_Key" --hostname gere-lab || Die "Tailscale login failed."
        else
            printf '  Log in to Tailscale with the link below\n'
            sudo tailscale up --hostname gere-lab || Die "Tailscale login failed."
        fi
    fi
    sudo tailscale funnel --bg "$Webhook_Port" >/dev/null 2>&1 || Die "Tailscale Funnel failed. Enable Funnel for this device in the Tailscale admin panel."
    Webhook_Host="$(sudo tailscale status --json | python3 -c 'import json, sys; print(json.load(sys.stdin)["Self"]["DNSName"].rstrip("."))')"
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
        printf '\n  WhatsApp normal: abre http://localhost:%s\n' "$Waha_Port"
        printf '  Usuario: admin   Clave: %s\n' "$Waha_Pass"
        printf '  Pulsa Start en la sesion default y escanea el QR con el movil.\n'
    fi
    if [[ -n $Webhook_Host ]]; then
        printf '\n  Webhook para Meta: https://%s%s\n' "$Webhook_Host" "$(Webhook_Path_Now)"
        printf '  Verify token: el mismo que escribas en Ajustes.\n'
    fi
    printf '\n  El ordenador debe estar encendido en horas de trabajo.\n'
    printf '  ----------------------------------------\n'
}

grep -qi microsoft /proc/version 2>/dev/null || Die "This is not WSL."
[[ $EUID -ne 0 ]] || Die "Run this as a normal user, not root."
command -v sudo >/dev/null 2>&1 || Die "Missing tool: sudo"
[[ $Bridge -eq 1 || $Tunnel -eq 1 ]] && Need_Systemd

printf '  Installing git and Python\n'
sudo apt-get update -qq && sudo apt-get install -y -qq $Gere_Lab_Wsl_Packages || Die "Package install failed."

if [[ -d $Home_Dir/.git ]]; then
    printf '  Updating Gere-Lab\n'
    git -C "$Home_Dir" pull --quiet || Die "Updating Gere-Lab failed."
else
    printf '  Cloning Gere-Lab (%s)\n' "$Branch"
    git clone --quiet --branch "$Branch" "$Gere_Lab_Url" "$Home_Dir" || Die "Cloning Gere-Lab failed."
fi

python3 "$Home_Dir/App/Launcher/Launcher.py" || Die "Launcher did not finish. Run: python3 $Home_Dir/App/Launcher/Launcher.py"
[[ $Bridge -eq 1 ]] && { Install_Docker; Config_Bridge; Start_Waha; }

"$Lab_Cmd" restart || Die "Lab start failed. Run: $Lab_Cmd start"

[[ $Tunnel -eq 1 ]] && Install_Tunnel
[[ $Autostart -eq 1 ]] && { "$Lab_Cmd" autostart on || printf '  Autostart failed. Run: Lab autostart on\n'; }

printf '\n'
"$Lab_Cmd" verify || true

sleep 3
"$Home_Dir/App/Maintenance/Lab" verify || printf '  Verify reported problems, see above.\n' >&2

Final_Report
