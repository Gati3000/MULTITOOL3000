#!/usr/bin/env bash
Raw="${Multitool_Raw:-https://raw.githubusercontent.com/Gati3000/MULTITOOL3000/main}"

Load() {
    local Text
    Text=$(curl -fsSL "$Raw/$1") || { printf 'Cannot download %s\n' "$1" >&2; exit 1; }
    eval "$Text"
}

Die() { printf '  %s\n' "$*" >&2; exit 1; }

Load Manifest.sh
Load Gere-Lab/Lib/Flaresolverr.sh

Branch="${Gere_Lab_Branch:-Main}"
Waha_Text=$(curl -fsSL "$Gere_Lab_Raw/$Branch/App/WhatsApp/Waha.sh") || Die "Cannot download Waha.sh."
eval "$Waha_Text"
Name="gere-lab"
Bridge="${Gere_Lab_Bridge:-1}"
Flaresolverr="${Gere_Lab_Flaresolverr:-0}"
Net=()

command -v docker >/dev/null 2>&1 || Die "Missing tool: docker"
docker info >/dev/null 2>&1 || Die "Docker is not reachable. Run as root or add your user to the docker group."

Work=$(mktemp -d)
trap 'rm -rf "$Work"' EXIT
curl -fsSL "$Raw/Gere-Lab/Docker/Dockerfile" -o "$Work/Dockerfile" || Die "Cannot download Dockerfile."

printf '  Building image (%s)\n' "$Branch"
docker build -q --build-arg Branch="$Branch" --build-arg Url="$Gere_Lab_Url" --build-arg Stamp="$(date +%s)" -t "$Name" "$Work" >/dev/null || Die "Image build failed."

if [[ $Bridge -eq 1 || $Flaresolverr -eq 1 ]]; then
    Net=(--network gere-net)
    docker network inspect gere-net >/dev/null 2>&1 || docker network create gere-net >/dev/null || Die "Cannot create Docker network."
    docker volume create "$Name-user" >/dev/null
fi

if [[ $Bridge -eq 1 ]]; then
    Keys="$(Waha_Py | docker run --rm -i -v "$Name-user:/opt/Gere-Lab/User" -e Config_File=/opt/Gere-Lab/User/Web-Config.yml -e Waha_Url="http://waha:$Waha_Port" -e Bridge_Port="$Bridge_Port" --entrypoint /opt/Gere-Lab/.venv/bin/python "$Name" -)" || Die "Writing Web-Config.yml failed."
    Waha_Keys "$Keys"
    Waha_Env "http://$Name:$Bridge_Port/waha"
    printf '  Starting WAHA\n'
    docker rm -f waha >/dev/null 2>&1
    docker run -d --name waha --restart unless-stopped --network gere-net \
        -p "127.0.0.1:$Waha_Port:3000" \
        -v waha-sessions:/app/.sessions \
        "${Waha_Args[@]}" \
        "$Waha_Image" >/dev/null || Die "WAHA did not start."
fi

if [[ $Flaresolverr -eq 1 ]]; then
    printf '  Starting FlareSolverr\n'
    docker rm -f flaresolverr >/dev/null 2>&1
    docker run -d --name flaresolverr --restart unless-stopped --network gere-net \
        -e LOG_LEVEL=info \
        "$Flaresolverr_Image" >/dev/null || Die "FlareSolverr did not start."
    Flaresolverr_Py | docker run --rm -i -v "$Name-user:/opt/Gere-Lab/User" -e Config_File=/opt/Gere-Lab/User/Web-Config.yml -e Flaresolverr_Url="http://flaresolverr:$Flaresolverr_Port" --entrypoint /opt/Gere-Lab/.venv/bin/python "$Name" - || Die "Writing Web-Config.yml failed."
fi

docker rm -f "$Name" >/dev/null 2>&1
docker run -d --name "$Name" --restart unless-stopped "${Net[@]}" \
    -p "$Gere_Lab_Port:8080" -p 8081:8081 \
    -v "$Name-user:/opt/Gere-Lab/User" \
    -v "$Name-database:/opt/Gere-Lab/Database" \
    "$Name" >/dev/null || Die "Container did not start."

printf '  Gere Lab: http://localhost:%s\n' "$Gere_Lab_Port"
if [[ $Flaresolverr -eq 1 ]]; then
    printf '  FlareSolverr: http://flaresolverr:%s (only inside the Docker network)\n' "$Flaresolverr_Port"
fi
if [[ $Bridge -eq 1 ]]; then
    printf '  WhatsApp normal: Ajustes > Bridge > Mostrar codigo QR. Panel WAHA: http://localhost:%s/dashboard\n' "$Waha_Port"
    printf '  Usuario: admin   Clave: %s\n' "$Waha_Pass"
fi
