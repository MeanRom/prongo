#!/usr/bin/env bash
# Prongo self-hosted installer.
#   ./install.sh            first install: asks domain + e-mail, generates every secret, writes .env, starts the stack
#   ./install.sh --update   pull the images for PRONGO_VERSION and restart (database migrates itself on start)
#   ./install.sh --build    build the images from a source checkout instead of pulling (needs the full repo)
# Non-interactive: PRONGO_DOMAIN, ACME_EMAIL and (optionally) PRONGO_DASHBOARD_HOST in the environment.
# Re-running keeps an existing .env, so secrets (and the encrypted data) survive.
set -euo pipefail
cd "$(dirname "$0")"

mode=install
for a in "$@"; do
  case "$a" in
    --update) mode=update ;;
    --build) mode=build ;;
    *) echo "Unknown option: $a (use --update or --build)" >&2; exit 2 ;;
  esac
done

command -v docker >/dev/null || { echo "Docker is required: https://docs.docker.com/engine/install/" >&2; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "Docker Compose v2 is required (docker compose)." >&2; exit 1; }

files=(-f docker-compose.yml)
[ "$mode" = build ] && files+=(-f docker-compose.build.yml)

if [ -f .env ]; then
  echo ".env exists, keeping it."
else
  domain=${PRONGO_DOMAIN:-}
  email=${ACME_EMAIL:-}
  dash=${PRONGO_DASHBOARD_HOST:-}
  # Prompt on the terminal even when piped (curl | bash); with no terminal at all, only the env vars are used.
  ask() { # ask <var> <prompt>
    local v=""
    if { true </dev/tty; } 2>/dev/null; then read -rp "$2" v </dev/tty || true; fi
    printf -v "$1" '%s' "$v"
  }
  [ -n "$domain" ] || ask domain "Domain Prongo will run on (e.g. example.com): "
  [ -n "$email" ] || ask email "E-mail for Let's Encrypt certificates: "
  [ -n "$dash" ] || { [ -z "$domain" ] || ask dash "Dashboard host [prongo.$domain]: "; }
  dash=${dash:-prongo.$domain}
  [ -n "$domain" ] && [ -n "$email" ] || { echo "Domain and e-mail are required (prompt, or PRONGO_DOMAIN and ACME_EMAIL in the environment)." >&2; exit 1; }
  umask 077
  cat > .env <<ENV
PRONGO_DOMAIN=$domain
PRONGO_DASHBOARD_HOST=$dash
ACME_EMAIL=$email
PRONGO_VERSION=${PRONGO_VERSION:-latest}
POSTGRES_PASSWORD=$(openssl rand -hex 24)
SECRET_ENCRYPTION_KEY=$(openssl rand -base64 32)
FORGEJO_WEBHOOK_SECRET=$(openssl rand -hex 16)
ENV
fi

# shellcheck disable=SC1091
set -a; . ./.env; set +a
dash=${PRONGO_DASHBOARD_HOST:-prongo.$PRONGO_DOMAIN} # an older .env has no dashboard host: same default as the compose file

# Soft DNS check: Let's Encrypt only succeeds once the host resolves to this server.
if command -v dig >/dev/null && [ -z "$(dig +short "$dash" 2>/dev/null)" ]; then
  echo "Warning: $dash does not resolve yet. Add the DNS records below, or HTTPS will fail until they do."
fi

case "$mode" in
  build) docker compose "${files[@]}" up -d --build ;;
  update) docker compose "${files[@]}" pull && docker compose "${files[@]}" up -d ;;
  *) docker compose "${files[@]}" pull 2>/dev/null || echo "Could not pull images (not published yet?). Use ./install.sh --build from a source checkout."
     docker compose "${files[@]}" up -d ;;
esac

echo
echo "Done. Open https://$dash/onboarding to create your admin account."
echo "DNS needed: an A record for $dash and a wildcard (*.$PRONGO_DOMAIN) pointing at this server."
