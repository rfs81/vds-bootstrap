#!/bin/sh
# One-line bootstrap for a fresh Debian VDS behind SSH-blocking DPI:
#   curl -fsSL https://raw.githubusercontent.com/rfs81/vds-bootstrap/main/b.sh | sh
# Wraps sshd in TLS on TCP 443 (stunnel) and installs the admin key.
# Safe to re-run. Password login is left as is; the Ansible deploy disables it.
set -eu

KEY='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM7h711vw+Dq8uh5bwc9lmrhDfTsvSSnNGzfPK6V6JRZ admin'
SNI_CN=cdn

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq stunnel4 openssl >/dev/null

# admin key
install -d -m 700 /root/.ssh
touch /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys
grep -qxF "$KEY" /root/.ssh/authorized_keys || echo "$KEY" >> /root/.ssh/authorized_keys

# per-server certificate, generated here so every box has its own
if [ ! -s /etc/stunnel/s.pem ]; then
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$SNI_CN" \
    -keyout /etc/stunnel/s.pem -out /etc/stunnel/s.pem 2>/dev/null
  chmod 600 /etc/stunnel/s.pem
fi

cat > /etc/stunnel/ssh.conf <<'CONF'
foreground = yes
[ssh]
accept = 443
connect = 127.0.0.1:22
cert = /etc/stunnel/s.pem
CONF

cat > /etc/systemd/system/ssh-tls.service <<'UNIT'
[Unit]
Description=sshd wrapped in TLS on TCP 443
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/bin/stunnel /etc/stunnel/ssh.conf
Restart=always

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now ssh
systemctl enable ssh-tls >/dev/null 2>&1
systemctl restart ssh-tls

# if a firewall is active, let 443/tcp in
if command -v nft >/dev/null && nft list chain inet filter input >/dev/null 2>&1; then
  nft insert rule inet filter input tcp dport 443 accept || true
fi

sleep 1
ss -tlnp | grep -E ':(443|22) ' || true
echo "OK: ssh over TLS on 443. Fingerprint of this box:"
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
