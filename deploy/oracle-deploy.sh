#!/usr/bin/env bash
# Haircutting backend deploy — Oracle Cloud Ubuntu VM par ek baar chalao,
# backend HTTPS par live ho jayega. Dobara chalana safe hai (idempotent):
# purana DB, purane secrets aur doosri websites (jaise Voice AI Care)
# nahi udengi, sirf code update + service restart hoga.
#
# Chalane ka tareeka (root chahiye):
#   curl -fsSL https://raw.githubusercontent.com/haircutting-ss/Haircutting/main/deploy/oracle-deploy.sh | sudo bash
#
# Optional settings (env se badal sakte ho):
#   HAIRCUTTING_DOMAIN   Apna domain, jaise haircutting.duckdns.org
#                        (khali chhodo toh server ke public IP se
#                        haircutting.<ip>.sslip.io apne aap banega)
#   HAIRCUTTING_PORT     Backend ka andar wala port (default 8000)
#   HAIRCUTTING_BRANCH   Git branch (default main)
#
# Is script me koi asli secret nahi hai — JWT secret aur owner password
# server par hi openssl se bante hain aur sirf /etc/haircutting.env me
# rehte hain (chmod 600). Output me bhi print nahi hote.
set -euo pipefail

REPO_URL="https://github.com/haircutting-ss/Haircutting.git"
BRANCH="${HAIRCUTTING_BRANCH:-main}"
DOMAIN="${HAIRCUTTING_DOMAIN:-}"
PORT="${HAIRCUTTING_PORT:-8000}"
APP_DIR="/opt/haircutting"
REPO_DIR="$APP_DIR/repo"
VENV_DIR="$APP_DIR/venv"
DATA_DIR="/var/lib/haircutting"
DB_PATH="$DATA_DIR/haircutting.db"
BACKUP_DIR="/var/backups/haircutting"
ENV_FILE="/etc/haircutting.env"
SERVICE_USER="haircutting"
export DEBIAN_FRONTEND=noninteractive

log() { echo "==> $*"; }

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: ye script root se chalani hai. Aise chalao:" >&2
    echo "  curl -fsSL https://raw.githubusercontent.com/haircutting-ss/Haircutting/main/deploy/oracle-deploy.sh | sudo bash" >&2
    exit 1
fi

# Agar script repo ke andar se chal rahi hai toh pehle khud ko /tmp me
# copy karke wahan se chalao — neeche git reset repo ko update karega,
# aur chalti hui script file badalna bash ko confuse kar sakta hai.
SELF="${BASH_SOURCE[0]:-}"
if [ -z "${HAIRCUTTING_DEPLOY_REEXEC:-}" ] && [ -n "$SELF" ] && [ -f "$SELF" ]; then
    case "$(readlink -f "$SELF")" in
        "$REPO_DIR"/*)
            cp "$SELF" /tmp/haircutting-oracle-deploy.sh
            HAIRCUTTING_DEPLOY_REEXEC=1 exec bash /tmp/haircutting-oracle-deploy.sh "$@"
            ;;
    esac
fi

# --- 1. Zaroori packages ---------------------------------------------------
log "Packages check kar raha hoon (python3, venv, git, sqlite3, openssl)"
MISSING=()
command -v python3 >/dev/null 2>&1 || MISSING+=(python3)
python3 -c "import venv" >/dev/null 2>&1 || MISSING+=(python3-venv)
command -v git >/dev/null 2>&1 || MISSING+=(git)
command -v curl >/dev/null 2>&1 || MISSING+=(curl)
command -v openssl >/dev/null 2>&1 || MISSING+=(openssl)
command -v sqlite3 >/dev/null 2>&1 || MISSING+=(sqlite3)
if [ "${#MISSING[@]}" -gt 0 ]; then
    log "Install kar raha hoon: ${MISSING[*]}"
    apt-get update -qq
    apt-get install -y -qq ca-certificates "${MISSING[@]}"
fi

# Caddy (HTTPS reverse proxy). Isi VM par Voice AI Care ka Caddy pehle
# se chal raha ho sakta hai — hai toh use hi use karenge, dobara
# install nahi karenge aur uski config ko haath nahi lagayenge.
if ! command -v caddy >/dev/null 2>&1; then
    log "Caddy install kar raha hoon (official apt repo se)"
    apt-get update -qq
    apt-get install -y -qq debian-keyring debian-archive-keyring \
        apt-transport-https curl gnupg
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' \
        | gpg --batch --yes --dearmor \
            -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' \
        > /etc/apt/sources.list.d/caddy-stable.list
    apt-get update -qq
    apt-get install -y -qq caddy
fi

# --- 2. Domain ---------------------------------------------------------------
if [ -z "$DOMAIN" ]; then
    PUBLIC_IP="$(curl -fsS --max-time 10 https://api.ipify.org || true)"
    if ! printf '%s' "$PUBLIC_IP" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'; then
        PUBLIC_IP="$(hostname -I | awk '{print $1}')"
    fi
    # sslip.io: haircutting.<ip-dashed>.sslip.io usi IP par resolve
    # hota hai. "haircutting." prefix isliye, taaki isi VM ki doosri
    # sslip website (jaise Voice AI Care) se domain na takraye.
    DOMAIN="haircutting.$(printf '%s' "$PUBLIC_IP" | tr '.' '-').sslip.io"
fi
log "Domain: $DOMAIN"

# Port khali hai ya nahi (apni hi service chal rahi ho toh theek hai).
if ! systemctl is-active --quiet haircutting 2>/dev/null; then
    if ss -ltn 2>/dev/null | awk '{print $4}' | grep -Eq "[:.]${PORT}\$"; then
        echo "ERROR: port $PORT pehle se kisi aur cheez ke paas hai." >&2
        echo "Doosra port dekar chalao: HAIRCUTTING_PORT=8001 (sudo ke saath)" >&2
        exit 1
    fi
fi

# --- 3. Code GitHub se -------------------------------------------------------
log "Code la raha hoon ($REPO_URL, branch $BRANCH)"
mkdir -p "$APP_DIR"
if [ -d "$REPO_DIR/.git" ]; then
    # Sirf code update hota hai; DB /var/lib me aur secrets /etc me
    # hain, repo ke bahar — reset se data nahi udta.
    git -C "$REPO_DIR" fetch --depth 1 origin "$BRANCH"
    git -C "$REPO_DIR" checkout -f "$BRANCH"
    git -C "$REPO_DIR" reset --hard "origin/$BRANCH"
else
    git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$REPO_DIR"
fi

# --- 4. Python venv + dependencies -------------------------------------------
if [ ! -x "$VENV_DIR/bin/python" ]; then
    log "Python venv bana raha hoon ($VENV_DIR)"
    python3 -m venv "$VENV_DIR"
fi
log "Dependencies install kar raha hoon (fastapi, uvicorn)"
"$VENV_DIR/bin/pip" install -q --upgrade pip
"$VENV_DIR/bin/pip" install -q -r "$REPO_DIR/server/requirements.txt"

# --- 5. Service user + data folders ------------------------------------------
if ! id "$SERVICE_USER" >/dev/null 2>&1; then
    useradd --system --home-dir "$DATA_DIR" \
        --shell /usr/sbin/nologin "$SERVICE_USER"
fi
mkdir -p "$DATA_DIR" "$BACKUP_DIR"
chown "$SERVICE_USER:$SERVICE_USER" "$DATA_DIR"
chmod 750 "$DATA_DIR"
chmod 700 "$BACKUP_DIR"

# --- 6. Secrets (/etc/haircutting.env) ----------------------------------------
# File pehle se hai toh purane secrets hi rahenge (owner login aur
# purane token chalte rahenge). Sirf missing key judti hai.
touch "$ENV_FILE"
chmod 600 "$ENV_FILE"
ensure_env() {
    # $1 = key, $2 = value (sirf tab likho jab key pehle se na ho)
    if ! grep -q "^$1=" "$ENV_FILE"; then
        printf '%s=%s\n' "$1" "$2" >> "$ENV_FILE"
    fi
}
ensure_env HAIRCUTTING_JWT_SECRET "$(openssl rand -hex 32)"
ensure_env HAIRCUTTING_OWNER_PASSWORD "$(openssl rand -hex 12)"
ensure_env HAIRCUTTING_DB "$DB_PATH"
ensure_env HAIRCUTTING_THREADPOOL "8"
ensure_env HAIRCUTTING_TRUST_PROXY "1"
ensure_env HAIRCUTTING_SEED_SAMPLE "0"
log "Secrets $ENV_FILE me hain (print nahi kiye). Sample salon owner"
log "password dekhna ho toh: sudo grep HAIRCUTTING_OWNER_PASSWORD $ENV_FILE"

# --- 7. systemd service --------------------------------------------------------
log "systemd service 'haircutting' bana raha hoon (Restart=always)"
cat > /etc/systemd/system/haircutting.service <<EOF
[Unit]
Description=Haircutting backend (FastAPI + SQLite)
After=network.target

[Service]
User=$SERVICE_USER
Group=$SERVICE_USER
WorkingDirectory=$REPO_DIR/server
EnvironmentFile=$ENV_FILE
Environment=PYTHONDONTWRITEBYTECODE=1
ExecStart=$VENV_DIR/bin/uvicorn main:app --host 127.0.0.1 --port $PORT --workers 1
Restart=always
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=strict
ReadWritePaths=$DATA_DIR

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable haircutting >/dev/null
systemctl restart haircutting

# --- 8. Caddy reverse proxy (HTTPS) --------------------------------------------
# Apni site alag file me; main Caddyfile me sirf ek import line judti
# hai (woh bhi tab jab pehle se na ho). Doosri websites ki config
# bilkul nahi badalti.
log "Caddy me $DOMAIN -> 127.0.0.1:$PORT jod raha hoon"
mkdir -p /etc/caddy/Caddyfile.d
cat > /etc/caddy/Caddyfile.d/haircutting.caddy <<EOF
$DOMAIN {
    reverse_proxy 127.0.0.1:$PORT
}
EOF
touch /etc/caddy/Caddyfile
if ! grep -Eq '^[[:space:]]*import[[:space:]]+Caddyfile\.d/' /etc/caddy/Caddyfile; then
    printf '\nimport Caddyfile.d/*.caddy\n' >> /etc/caddy/Caddyfile
fi
caddy validate --config /etc/caddy/Caddyfile >/dev/null
systemctl enable caddy >/dev/null 2>&1 || true
systemctl reload caddy 2>/dev/null || systemctl restart caddy

# Host firewall (Oracle Ubuntu image me iptables hota hai): 80/443 kholo.
# VCN security list me bhi 80/443 khula hona chahiye (README dekho).
if command -v iptables >/dev/null 2>&1; then
    for p in 80 443; do
        iptables -C INPUT -p tcp --dport "$p" -j ACCEPT 2>/dev/null \
            || iptables -I INPUT -p tcp --dport "$p" -j ACCEPT
    done
    if [ -d /etc/iptables ]; then
        iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
    fi
fi

# --- 9. Roz DB backup (14 din) ---------------------------------------------------
log "Roz ka DB backup cron laga raha hoon (14 din rakhega)"
cat > /usr/local/bin/haircutting-backup.sh <<EOF
#!/usr/bin/env bash
# Haircutting DB ka roz ka backup (SQLite online backup, WAL-safe).
set -euo pipefail
mkdir -p "$BACKUP_DIR"
sqlite3 "$DB_PATH" ".backup $BACKUP_DIR/haircutting-\$(date +%F-%H%M).db"
find "$BACKUP_DIR" -name 'haircutting-*.db' -mtime +14 -delete
EOF
chmod +x /usr/local/bin/haircutting-backup.sh
cat > /etc/cron.d/haircutting-backup <<'EOF'
# Haircutting DB backup — roz 03:15 server time (UTC) = 08:45 AM IST
15 3 * * * root /usr/local/bin/haircutting-backup.sh
EOF
chmod 644 /etc/cron.d/haircutting-backup

# --- 10. Health check -------------------------------------------------------------
log "Backend health check kar raha hoon (127.0.0.1:$PORT)"
OK=""
for _ in $(seq 1 30); do
    if curl -fsS --max-time 3 "http://127.0.0.1:$PORT/api/health" >/dev/null 2>&1; then
        OK=1
        break
    fi
    sleep 1
done
if [ -z "$OK" ]; then
    echo "ERROR: backend 30 second me up nahi hua. Log dekho:" >&2
    echo "  sudo journalctl -u haircutting -n 50 --no-pager" >&2
    exit 1
fi
# Pehla backup abhi le lo (DB ban chuka hai toh).
/usr/local/bin/haircutting-backup.sh || true

echo
echo "============================================================"
echo "HAIRCUTTING BACKEND LIVE HAI"
echo "  API URL:      https://$DOMAIN"
echo "  Health check: https://$DOMAIN/api/health"
echo "  Salon list:   https://$DOMAIN/api/salons"
echo
echo "Agla kadam: ye API URL main agent ko batao — woh website ke"
echo "config.js me daal kar GitHub push karega, phir website demo"
echo "mode se live mode me aa jayegi."
echo
echo "Note: HTTPS certificate banne me 1-2 minute lag sakte hain."
echo "Agar https na khule toh Oracle VCN security list me port"
echo "80 aur 443 (0.0.0.0/0) khula hai ya nahi, check karo."
echo "============================================================"
