#!/usr/bin/env bash

set -euo pipefail
umask 077

cd "$(dirname "$0")"

set -a
# shellcheck disable=SC1091
source .env
set +a

if [[ $# -ne 3 ]]; then
    echo "Usage: $0 <r2-object-key> <container> <database>"
    exit 1
fi

KEY="$1"
CONTAINER="$2"
DATABASE="$3"

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

USER=$(docker exec "$CONTAINER" sh -c \
    'echo "${POSTGRES_USER:-postgres}"')

echo "Downloading backup..."

# R2 rejects the default checksum trailers sent by AWS CLI >= 2.23
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

aws --endpoint-url "$R2_ENDPOINT" \
    s3 cp "s3://$R2_BUCKET/$KEY" "$TMP_DIR/backup.gpg"

echo "Decrypting backup..."

printf '%s\n' "$BACKUP_PASSPHRASE" |
    gpg --batch --yes --pinentry-mode loopback \
        --passphrase-fd 0 \
        --output "$TMP_DIR/backup.dump" \
        --decrypt "$TMP_DIR/backup.gpg"

echo "Restoring database..."

docker exec -i "$CONTAINER" \
    pg_restore -U "$USER" \
    --single-transaction \
    --exit-on-error \
    -d "$DATABASE" < "$TMP_DIR/backup.dump"

echo "Restore completed successfully"