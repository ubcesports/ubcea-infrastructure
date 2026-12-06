# SSH Hardening

Secure SSH access by enforcing key-based authentication and
disabling remote root login.

## Initial Setup

Perform these steps as root on a newly provisioned VPS. For the purposes of example, the username "dev" will be used here. 

### 1. Create an administrative user

```bash
adduser dev
usermod -aG sudo dev
```

### 2. Configure SSH key access

Copy the existing root user's authorized SSH keys.

```bash
mkdir -p /home/dev/.ssh
cp /root/.ssh/authorized_keys /home/dev/.ssh/
chown -R dev:dev /home/dev/.ssh
chmod 700 /home/dev/.ssh
chmod 600 /home/dev/.ssh/authorized_keys
```

### 3. Verify access

Open a separate terminal and verify SSH and sudo access.

```bash
ssh dev@<server-ip>
sudo whoami
```

The output should be `root`. Keep the original root session
open until hardening has been successfully applied.

### 4. Apply SSH hardening

Deploy the configuration from the repository root:

```bash
ansible-playbook -i ansible/inventory.ini ansible/ssh.yml -K
```

Alternatively, copy `00-hardening.conf` to
`/etc/ssh/sshd_config.d/` on the server.

Validate and reload SSH:

```bash
sudo sshd -t
sudo systemctl reload ssh
```

### 5. Verify hardening

Confirm that key-based login as `dev` still works and that
root and password-based SSH logins are rejected.
