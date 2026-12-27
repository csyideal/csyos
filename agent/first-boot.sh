#!/bin/bash
# Puts this package on a freshly installed system, so that the first start installs the agents.
# Usage (root): first-boot.sh ROOT_OF_THE_NEW_SYSTEM
set -euo pipefail
root=${1:?}; here=$(cd "$(dirname "$0")/.." && pwd)
to="$root/usr/local/lib/csyos/package"
mkdir -p "$to" "$root/etc/systemd/system/multi-user.target.wants" "$root/var/lib/systemd/linger"
cp -R "$here/VERSION" "$here/agent" "$here/seed" "$to/"
chmod -R u=rwX,go=rX "$to"
touch "$root/var/lib/systemd/linger/agent"   # the self-tests need the user session of `agent`
cat > "$root/etc/systemd/system/csyos-setup.service" <<'S'
[Unit]
Description=First start of csyOS: install the agents
ConditionPathExists=!/usr/local/lib/csyos/VERSION
Wants=network-online.target user@1000.service
After=network-online.target user@1000.service
StartLimitIntervalSec=3h
StartLimitBurst=3

[Service]
Type=oneshot
User=agent
Environment=HOME=/home/agent XDG_RUNTIME_DIR=/run/user/1000
WorkingDirectory=/home/agent
ExecStart=/bin/bash /usr/local/lib/csyos/package/agent/install-agents.sh
TimeoutStartSec=1h
Restart=on-failure
RestartSec=30
S
ln -sf ../csyos-setup.service "$root/etc/systemd/system/multi-user.target.wants/csyos-setup.service"
ln -sfn /dev/null "$root/etc/systemd/system/tmp.mount"   # /tmp on the disk from the first start on
mkdir -p "$root/etc/profile.d"
cat > "$root/etc/profile.d/csyos-setup.sh" <<'S'
[ -e /usr/local/lib/csyos/VERSION ] || echo "csyOS is still installing the agents. To watch: journalctl -fu csyos-setup"
S
