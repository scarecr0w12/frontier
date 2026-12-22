#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
instance=${FRONTIER_INSTANCE:-frontier}
state=${FRONTIER_STATE_DIR:-"$repo/../.$instance-setup"}
port=${FRONTIER_PORT:-3000}
preview_host=${FRONTIER_PREVIEW_HOST:-}
default_bind=127.0.0.1
if [[ $preview_host ]]; then
    default_bind=0.0.0.0
fi
bind=${FRONTIER_BIND_ADDRESS:-$default_bind}
web="$instance-web"
db="$instance-db"
network="$instance-dev"
php_image=frontier-php:7.3
mariadb_image=mariadb:10.5@sha256:a530aeeefd82f4fa5150f391b6c75462140904780338766f6b03acecb1cca3ce

if [[ $preview_host && $bind != 0.0.0.0 ]]; then
    echo 'Set FRONTIER_BIND_ADDRESS=0.0.0.0 for an authenticated Cloud preview.' >&2
    exit 1
fi

docker build -t "$php_image" "$repo/dev"
if [[ ${1:-} == --build-only ]]; then
    docker pull "$mariadb_image"
    exit 0
fi

mkdir -p -- "$state"
state=$(cd -- "$state" && pwd -P)
case "$state/" in
    "$repo/"*) echo 'FRONTIER_STATE_DIR must be outside the checkout.' >&2; exit 1 ;;
esac

# Start the existing database when restoring a prepared environment.
if docker container inspect "$db" >/dev/null 2>&1; then
    if [[ $(docker inspect --format '{{range .Mounts}}{{if eq .Destination "/var/lib/mysql"}}{{.Name}}{{end}}{{end}}' "$db") != "$db" ]]; then
        echo "Existing container $db does not use the expected database volume." >&2
        exit 1
    fi
    docker start "$db" >/dev/null
else
    if [[ -s "$repo/includes/config.php" ]] && ! docker volume inspect "$db" >/dev/null 2>&1; then
        echo 'Local config exists but the matching database volume is missing. Restore that database before starting Frontier.' >&2
        exit 1
    fi
    if [[ ! -s "$state/db-password" ]]; then
        (set -o noclobber; python3 -c 'import secrets; print(secrets.token_hex(24))' > "$state/db-password")
    fi
    docker network inspect "$network" >/dev/null 2>&1 || docker network create "$network" >/dev/null
    docker run -d --name "$db" --restart unless-stopped --network "$network" \
        --mount "type=volume,source=$db,target=/var/lib/mysql" \
        --mount "type=bind,source=$state/db-password,target=/run/db-password,readonly" \
        -e MARIADB_RANDOM_ROOT_PASSWORD=yes -e MARIADB_DATABASE=frontier \
        -e MARIADB_USER=frontier -e MARIADB_PASSWORD_FILE=/run/db-password \
        "$mariadb_image" >/dev/null
fi

for (( attempt=0; attempt<60; attempt++ )); do
    if docker exec "$db" healthcheck.sh --connect --innodb_initialized >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
docker exec "$db" healthcheck.sh --connect --innodb_initialized

image_id=$(docker image inspect --format '{{.Id}}' "$php_image")
web_config="$image_id|$bind|$port|$preview_host"
if docker container inspect "$web" >/dev/null 2>&1; then
    if [[ $(docker inspect --format '{{range .Mounts}}{{if eq .Destination "/app"}}{{.Source}}{{end}}{{end}}' "$web") != "$repo" ]]; then
        echo "Port setup would replace $web from another checkout. Choose a different FRONTIER_INSTANCE and FRONTIER_PORT." >&2
        exit 1
    fi
    if [[ $(docker inspect --format '{{index .Config.Labels "frontier.dev.config"}}' "$web") != "$web_config" ]]; then
        docker stop --timeout 2 "$web" >/dev/null
        docker rm "$web" >/dev/null
    fi
fi

if docker container inspect "$web" >/dev/null 2>&1; then
    docker start "$web" >/dev/null
else
    docker run -d --name "$web" --restart unless-stopped --network "$network" \
        --user "$(id -u):$(id -g)" -p "$bind:$port:3000" \
        --label "frontier.dev.config=$web_config" -e "FRONTIER_PREVIEW_HOST=$preview_host" \
        --mount "type=bind,source=$repo,target=/app" \
        --mount "type=bind,source=$repo/includes/FIRST_INSTALL,target=/app/includes/FIRST_INSTALL,readonly" \
        --mount "type=bind,source=$repo/dev/preview-https.php,target=/preview-https.php,readonly" \
        -w /app "$php_image" php -d auto_prepend_file=/preview-https.php -S 0.0.0.0:3000 >/dev/null
fi

python3 "$repo/dev/install.py" "$port" "$db" "$state"
