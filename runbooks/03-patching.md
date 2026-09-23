# Runbook: patching

## What is automated
`roles/common` enables unattended **security** upgrades only. Everything else is deliberate.

## Monthly cycle
```bash
# 1. what is pending, across the fleet
ansible linux_servers -b -m shell -a "apt list --upgradable 2>/dev/null | tail -n +2 | wc -l"

# 2. check for a pending reboot
ansible linux_servers -b -m shell -a "test -f /var/run/reboot-required && echo REBOOT || echo ok"

# 3. patch one canary host first, then the rest
ansible-playbook playbooks/patch.yml --limit web01
ansible-playbook playbooks/patch.yml --limit 'linux_servers:!web01' --forks 2
```

## Rollback
Debian keeps the previous package versions in `/var/cache/apt/archives`:
```bash
dpkg -i /var/cache/apt/archives/<package>_<old-version>_amd64.deb
apt-mark hold <package>
```
Then open a ticket — a held package is technical debt with a due date, not a fix.

## Kernel updates
Require a reboot. Drain the host first if it serves traffic, reboot, then confirm
`uname -r` matches the installed kernel and that all services came back:
`systemctl --failed` should be empty.
