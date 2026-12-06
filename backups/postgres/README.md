# PostgreSQL Backups

Encrypted PostgreSQL backups to Cloudflare R2.

## How it works

`backup.sh` finds every running Docker container with PostgreSQL, then backs up the database named by its `POSTGRES_DB` env var (set in the compose file):

1. Dumps it with `pg_dump -Fc` and checks the archive with `pg_restore`.
2. Encrypts it with GPG (AES256, symmetric).
3. Uploads it to `s3://$R2_BUCKET/<container>/<database>/<timestamp>.dump.gpg`.
4. Deletes the oldest backups beyond `RETENTION_COUNT`.

The script exits non-zero if any database fails.

## Setup

Deploy with Ansible:

```bash
ansible-playbook ansible/playbooks/backups.yml
```

This installs dependencies, copies the scripts to `/opt/backups/postgres`, and creates a cron job. The job runs daily at 19:00 America/Vancouver and logs to `/var/log/postgres-backup.log`.

Then fill in `/opt/backups/postgres/.env` on the host. See [.env.example](.env.example). Generate the passphrase with `openssl rand -hex 32` and store it somewhere safe. Without it, backups can't be decrypted.

## Monitoring

Alloy ships `/var/log/postgres-backup.log` to Loki as `service="postgres-backup"`. The **UBCEA - Postgres Backups** Grafana dashboard ([json](../../grafana/dashboards/ubcea-postgres-backups.json)) is built from those lines, so keep the `Backup successful: <container>/<database> size=<bytes> duration=<n>s` format in `backup.sh` in sync with it.

## Manual backup

```bash
sudo /opt/backups/postgres/backup.sh
```

## Restore

```bash
sudo ./restore.sh <r2-object-key> <container> <database>

# example
sudo ./restore.sh \
    memberships-db-1/memberships/20261206T030000Z.dump.gpg \
    memberships-db-1 \
    memberships_restore_test
```

The target database must already exist. The restore runs in a single transaction and aborts on the first error.
