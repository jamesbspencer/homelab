# Runs a small Ubuntu VM that hosts the n8n sandbox service (see docs/n8n.md).
# The container itself is unprivileged: it only needs /dev/kvm.
FROM debian:trixie-slim

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates cloud-image-utils curl openssl qemu-system-x86 qemu-utils socat \
  && rm -rf /var/lib/apt/lists/*

# Ubuntu 24.04 cloud image, pinned by checksum
ARG UBUNTU_RELEASE=20261213
ARG UBUNTU_SHA256=ce8aacfc51dca2628edf87901336f21d0443bb9961d8523e727f33d76c2c77e2
RUN curl -fsSL -o /base.img \
    "https://cloud-images.ubuntu.com/releases/noble/release-${UBUNTU_RELEASE}/ubuntu-24.04-server-cloudimg-amd64.img" \
  && echo "${UBUNTU_SHA256}  /base.img" | sha256sum -c - \
  && chmod 644 /base.img

COPY entrypoint.sh guest-compose.yaml guest-firewall.sh /opt/sandbox/
ENTRYPOINT ["bash", "/opt/sandbox/entrypoint.sh"]
