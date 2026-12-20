#!/usr/bin/env bash
# Install the charge-limit helper, unit and sudoers rule (run as root).
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
install -m 0755 -o root -g root "$d/battery-limit" /usr/local/bin/battery-limit
install -m 0644 "$d/battery-limit.service" /etc/systemd/system/battery-limit.service
install -m 0440 "$d/battery-limit.sudoers" /etc/sudoers.d/battery-limit
visudo -cf /etc/sudoers.d/battery-limit
systemctl daemon-reload
systemctl enable battery-limit.service
systemctl restart battery-limit.service
/usr/local/bin/battery-limit status
