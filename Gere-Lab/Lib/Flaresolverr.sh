Flaresolverr_Py() {
    cat <<'PY'
import os
import yaml

path = os.environ["Config_File"]
os.makedirs(os.path.dirname(path), exist_ok=True)
cfg = {}
if os.path.exists(path):
    with open(path, encoding="utf-8") as f:
        cfg = yaml.safe_load(f) or {}
services = cfg.get("services") if isinstance(cfg.get("services"), dict) else {}
services["flaresolverr_url"] = os.environ["Flaresolverr_Url"]
cfg["services"] = services
part = path + ".part"
fd = os.open(part, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w", encoding="utf-8") as f:
    yaml.safe_dump(cfg, f, allow_unicode=True, sort_keys=False)
os.replace(part, path)
PY
}

Flaresolverr_Ready() {
    local Try
    for Try in {1..30}; do
        curl -fsS "$1/" 2>/dev/null | grep -q "FlareSolverr is ready" && return 0
        sleep 2
    done
    return 1
}
