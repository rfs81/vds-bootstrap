# vds-bootstrap

On a fresh Debian VDS (e.g. via the provider's VNC console), two lines
(the VNC paste buffer is short, keep them separate):

    apt update && apt install -y curl
    curl -fsSL https://raw.githubusercontent.com/rfs81/vds-bootstrap/main/b.sh | sh

Then from the admin machine:

    ssh -o ProxyCommand='openssl s_client -quiet -connect %h:443 -servername cdn 2>/dev/null' root@<ip>
