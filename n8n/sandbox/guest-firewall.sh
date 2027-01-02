#!/bin/sh
# Runs inside the VM: keeps it off the homelab and LAN. Only DNS and replies are allowed.
set -eu
WAN=$(ip -o route show default | awk '{print $5; exit}')

iptables -N SANDBOX-LAN 2>/dev/null || iptables -F SANDBOX-LAN
iptables -A SANDBOX-LAN -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN
iptables -A SANDBOX-LAN -d 10.0.2.3 -p udp --dport 53 -j RETURN
iptables -A SANDBOX-LAN -d 10.0.2.3 -p tcp --dport 53 -j RETURN
iptables -A SANDBOX-LAN -d 10.0.2.2 -p udp --dport 67 -j RETURN
for net in 0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16 224.0.0.0/3; do
  iptables -A SANDBOX-LAN -d "$net" -j REJECT
done

# DOCKER-USER covers traffic from containers, OUTPUT covers the VM itself
for chain in DOCKER-USER OUTPUT; do
  iptables -C "$chain" -o "$WAN" -j SANDBOX-LAN 2>/dev/null || iptables -I "$chain" -o "$WAN" -j SANDBOX-LAN
done

# Self-test, reported in `docker logs n8n-sandbox`. 10.0.2.2:8080 answers unless it is blocked.
if timeout 3 bash -c 'exec 3<>/dev/tcp/10.0.2.2/8080' 2>/dev/null; then
  echo "sandbox-firewall: FAILED, the homelab is reachable from the VM" >/dev/console
  exit 1
fi
echo "sandbox-firewall: OK, the homelab is blocked" >/dev/console
