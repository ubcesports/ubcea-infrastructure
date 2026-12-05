#!/usr/bin/env bash

set -euo pipefail
umask 077

cd "$(dirname "$0")"

set -a
# shellcheck disable=SC1091
source .env
set +a

# R2 rejects the default checksum trailers sent by AWS CLI >= 2.23
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

: "${AWS_ACCESS_KEY_ID:?Missing access key}"
: "${AWS_SECRET_ACCESS_KEY:?Missing secret key}"
: "${R2_ENDPOINT:?Missing R2 endpoint}"
: "${R2_BUCKET:?Missing R2 bucket}"
: "${BACKUP_PASSPHRASE:?Missing encryption passphrase}"

TMP_DIR=$(mktemp -d)
TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)

trap 'rm -rf "$TMP_DIR"' EXIT

log() {
    echo "$(date -u +%FT%TZ) [$1] $2"
}

r2() {
    aws --endpoint-url "$R2_ENDPOINT" "$@"
}

backup_database() {
    local container="$1"
    local user="$2"
    local database="$3"

    local prefix="$container/$database/"
    local dump="$TMP_DIR/backup.dump"
    local encrypted="$dump.gpg"
    local key="${prefix}${TIMESTAMP}.dump.gpg"
    local objects
    local started=$SECONDS

    rm -f "$dump" "$encrypted"

    log INFO "Backing up $container/$database"

    # Create dump
    docker exec "$container" \
        pg_dump -U "$user" -Fc "$database" > "$dump" \
        || return 1

    # Verify archive can be read
    docker exec -i "$container" \
        pg_restore -f /dev/null < "$dump" \
        || return 1

    # Encrypt dump
    printf '%s\n' "$BACKUP_PASSPHRASE" |
        gpg --batch --yes --pinentry-mode loopback \
            --passphrase-fd 0 \
            --symmetric --cipher-algo AES256 \
            --output "$encrypted" "$dump" \
        || return 1

    # Upload encrypted backup
    r2 s3 cp "$encrypted" "s3://$R2_BUCKET/$key" \
        --only-show-errors || return 1

    log INFO "Uploaded $key"

    # List existing backups, oldest first
    # shellcheck disable=SC2016
    objects=$(r2 s3api list-objects-v2 \
        --bucket "$R2_BUCKET" \
        --prefix "$prefix" \
        --query 'Contents[?ends_with(Key, `.dump.gpg`)].Key' \
        --output text) || return 1

    local -a backups=()

    mapfile -t backups < <(
        printf '%s\n' "$objects" |
            tr '\t' '\n' |
            grep '\.dump\.gpg$' |
            sort
    )

    # Delete oldest backups exceeding retention
    local excess=$((${#backups[@]} - RETENTION_COUNT))

    for ((i = 0; i < excess; i++)); do
        r2 s3api delete-object \
            --bucket "$R2_BUCKET" \
            --key "${backups[$i]}" > /dev/null \
            || return 1

        log INFO "Deleted old backup ${backups[$i]}"
    done

    local size
    size=$(stat -c %s "$encrypted")

    # size/duration are parsed by the Postgres Backups Grafana dashboard
    log INFO "Backup successful: $container/$database size=$size duration=$((SECONDS - started))s"
}

log INFO "Starting PostgreSQL backups"

containers=$(docker ps --format '{{.Names}}')
failed=0
found=0

for container in $containers; do
    # Detect PostgreSQL containers
    if ! docker exec "$container" sh -c \
        'command -v postgres && command -v pg_dump' \
        > /dev/null 2>&1; then
        continue
    fi

    found=1

    user=$(docker exec "$container" sh -c \
        'echo "${POSTGRES_USER:-postgres}"')

    # Discover databases
    if ! databases=$(docker exec "$container" \
        psql -U "$user" -d postgres -At -c \
        "SELECT datname FROM pg_database
         WHERE NOT datistemplate AND datallowconn;"); then

        log ERROR "Failed to discover databases in $container"
        failed=1
        continue
    fi

    while IFS= read -r database; do
        [[ -z "$database" ]] && continue

        if ! backup_database "$container" "$user" "$database"; then
            log ERROR "Backup failed: $container/$database"
            failed=1
        fi
    done <<< "$databases"
done

if [[ "$found" -eq 0 ]]; then
    log ERROR "No PostgreSQL containers found"
    exit 1
fi

if [[ "$failed" -eq 0 ]]; then
    log INFO "All PostgreSQL backups completed successfully"
else
    log ERROR "One or more PostgreSQL backups failed"
fi

exit "$failed"