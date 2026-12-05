# Ansible

Manages the configuration and deployment of UBCEA's VPS infrastructure.

## Structure

| File / Directory | Purpose |
|---|---|
| `ansible.cfg` | Ansible configuration |
| `inventory.yml` | Target server and connection settings |
| `requirements.yml` | Required Ansible collections |
| `.env` | Local environment variables (not committed) |
| `playbooks/_all.yml` | Runs all infrastructure playbooks |
| `playbooks/*.yml` | All playbooks, each doing a particular task |

## Local Setup

Run the following commands from the `ansible/` directory.

### 1. Install dependencies

```bash
pipx install ansible
ansible-galaxy collection install -r requirements.yml
```

### 2. Configure environment variables

```bash
cp .env.example .env
```

Set `VPS_HOST` in `.env` to the VPS IP address, then load the environment variables:

```bash
set -a && source .env && set +a
```

### 3. Configure SSH

Load your authorized deployment SSH key:

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/ubcea_deploy
```

Verify connectivity:

```bash
ansible all -m ping
```

## Validation

Check playbook syntax:

```bash
ansible-playbook playbooks/<playbook_name>.yml --syntax-check
```

Preview changes without applying them:

```bash
ansible-playbook playbooks/<playbook_name>.yml --check --diff
```

## Deployment

Deploy all infrastructure components:

```bash
ansible-playbook playbooks/_all.yml
```

Deploy an individual component:

```bash
ansible-playbook playbooks/caddy.yml
```

Playbooks are designed to be idempotent. Unchanged resources should remain unaffected by subsequent deployments.

## CI/CD

GitHub Actions validates infrastructure configurations and automatically runs `_all.yml` after successful CI runs on `main`.

Production credentials are stored in GitHub Actions secrets. Never commit SSH private keys or `.env` files.