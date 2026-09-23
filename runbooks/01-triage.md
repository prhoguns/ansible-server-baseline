# Runbook: a Linux server is unhealthy

The order matters. Most tickets are resolved before step 4.

## 1. What changed?
```bash
journalctl --since "1 hour ago" -p err          # errors only
last -n 20                                       # who logged in
grep -E 'sudo|COMMAND' /var/log/auth.log | tail  # what they ran
ausearch -k privilege -ts recent                 # audit trail (roles/auditing watches sudoers)
apt list --installed --since ...                 # or: grep upgrade /var/log/dpkg.log
```

## 2. Is it resources?
```bash
uptime                       # load vs core count: `nproc`
free -h                      # "available" is the number that matters, not "free"
vmstat 1 5                   # si/so non-zero = swapping; wa high = waiting on disk
df -h; df -i                 # inodes run out before space on servers with many small files
du -xh --max-depth=1 / | sort -h | tail
```
A full `/var/log` is the single most common cause. `roles/monitoring` installs a check that warns
at 80% via syslog before it gets there.

## 3. Is it a process?
```bash
ps aux --sort=-%mem | head
top -o %CPU
systemctl --failed
systemctl status <unit>; journalctl -u <unit> -n 100 --no-pager
```

## 4. Is it disk I/O?
```bash
iostat -xz 1 5               # %util near 100 with high await = saturated device
iotop -oPa                   # which process
lsblk; lvs; vgs; pvs         # layout (roles/storage records the intended layout in /etc/storage-layout.txt)
```

## 5. Is it the network?
```bash
ss -tulpn                    # what is listening
ss -s                        # socket summary; lots of TIME-WAIT is usually fine
ip -br a; ip r               # addresses and routes
ufw status numbered          # what the firewall allows (roles/firewall writes the intent to /etc/ufw/managed-rules.txt)
curl -sS -o /dev/null -w '%{http_code} %{time_total}s\n' https://host/health
dig +short host; getent hosts host
```

## 6. Is it permissions or SELinux/AppArmor?
```bash
namei -l /path/to/file       # every component of the path
aa-status                    # AppArmor (Ubuntu)
dmesg -T | grep -i denied
```

## Before closing
Write what you found and what you changed. If the fix was a config edit on the host, move it into a
role instead — otherwise the next rebuild loses it and the next person repeats the investigation.
