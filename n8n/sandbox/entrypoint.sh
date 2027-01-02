#!/usr/bin/env bash
# Prepares the VM disk and cloud-init data, then runs the VM until it is stopped.
set -euo pipefail
umask 077

: "${SANDBOX_API_KEY:?}" "${SANDBOX_VERSION:?}"
SRC=/opt/sandbox
DATA=/vm
TMP=$(mktemp -d)

if [[ ! -f $DATA/disk.qcow2 ]]; then
  echo "Creating the VM disk"
  cp /base.img "$DATA/disk.tmp"
  qemu-img resize -q "$DATA/disk.tmp" "${VM_DISK:-40G}"
  mv "$DATA/disk.tmp" "$DATA/disk.qcow2"
fi

# Secrets used only inside the VM
if [[ ! -f $DATA/secrets.env ]]; then
  printf 'REGISTRATION_TOKEN=%s\nRUNNER_KEY=%s\n' "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" >"$DATA/secrets.env"
fi

{
  cat "$DATA/secrets.env"
  echo "SANDBOX_API_KEY=$SANDBOX_API_KEY"
  echo "SANDBOX_VERSION=$SANDBOX_VERSION"
} >"$TMP/env"

cat >"$TMP/user-data" <<EOF
#cloud-config
hostname: n8n-sandbox
ssh_pwauth: false
disable_root: true
package_update: true
packages: [docker.io, docker-compose-v2]
write_files:
  - path: /etc/modules-load.d/sandbox.conf
    content: br_netfilter
  - path: /opt/sandbox/compose.yaml
    encoding: b64
    content: $(base64 -w0 "$SRC/guest-compose.yaml")
  - path: /opt/sandbox/.env
    permissions: '0600'
    encoding: b64
    content: $(base64 -w0 "$TMP/env")
  - path: /opt/sandbox/firewall.sh
    permissions: '0700'
    encoding: b64
    content: $(base64 -w0 "$SRC/guest-firewall.sh")
  - path: /etc/systemd/system/sandbox-firewall.service
    content: |
      [Unit]
      After=docker.service
      PartOf=docker.service
      [Service]
      Type=oneshot
      RemainAfterExit=yes
      ExecStart=/opt/sandbox/firewall.sh
      [Install]
      WantedBy=docker.service
runcmd:
  - modprobe br_netfilter
  - systemctl disable --now ssh.socket ssh.service
  - systemctl daemon-reload
  - systemctl enable sandbox-firewall.service
  - systemctl restart sandbox-firewall.service
  - cd /opt/sandbox && docker compose up -d --remove-orphans
  - docker image prune -af
EOF

# A changed configuration gets a new instance ID, so cloud-init applies it again
ID=$(sha256sum "$TMP/user-data" | cut -c1-16)
printf 'instance-id: %s\nlocal-hostname: n8n-sandbox\n' "$ID" >"$TMP/meta-data"
cloud-localds "$TMP/seed.img" "$TMP/user-data" "$TMP/meta-data"

qemu-system-x86_64 \
  -name n8n-sandbox -machine q35,accel=kvm -cpu host,-vmx,-svm \
  -smp "${VM_CPUS:-4}" -m "${VM_MEMORY:-6G}" \
  -display none -serial stdio -monitor "unix:$TMP/monitor,server,nowait" \
  -drive "file=$DATA/disk.qcow2,if=virtio,discard=unmap" \
  -drive "file=$TMP/seed.img,if=virtio,format=raw,readonly=on" \
  -device virtio-rng-pci \
  -netdev user,id=net0,ipv6=off,hostfwd=tcp::8080-:8080 \
  -device virtio-net-pci,netdev=net0 </dev/null &
QEMU=$!

# Shut the VM down cleanly when the container stops
trap 'echo system_powerdown | socat - "unix-connect:$TMP/monitor" >/dev/null' TERM INT
while kill -0 "$QEMU" 2>/dev/null; do wait "$QEMU" || true; done
