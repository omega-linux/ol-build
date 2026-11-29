#!/bin/bash
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get install -y --no-install-recommends ufw gufw

sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
grep -q '^ENABLED=yes$' /etc/ufw/ufw.conf || { echo "error: could not enable ufw in /etc/ufw/ufw.conf" >&2; exit 1; }

grep -q '^DEFAULT_INPUT_POLICY="DROP"$'   /etc/default/ufw || { echo "error: ufw input policy is not DROP" >&2; exit 1; }
grep -q '^DEFAULT_OUTPUT_POLICY="ACCEPT"$' /etc/default/ufw || { echo "error: ufw output policy is not ACCEPT" >&2; exit 1; }

systemctl enable ufw.service
