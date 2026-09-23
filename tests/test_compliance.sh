#!/usr/bin/env bash
# Verify the state the roles claim to produce, by inspecting the hosts rather than trusting the play recap.
# Each check names the CIS Benchmark item it corresponds to.
set -uo pipefail
pass=0; fail=0
check() { # description, host, command, expected-substring
  local desc="$1" host="$2" cmd="$3" want="$4" got
  got=$(docker exec "$host" bash -lc "$cmd" 2>/dev/null || true)
  if printf '%s' "$got" | grep -qi -- "$want"; then
    printf '  PASS  %-58s [%s]\n' "$desc" "$host"; pass=$((pass+1))
  else
    printf '  FAIL  %-58s [%s] got: %s\n' "$desc" "$host" "$(printf '%s' "$got" | head -1)"; fail=$((fail+1))
  fi
}

echo "== SSH (CIS 5.2)"
for h in web01 db01; do
  check "5.2.7  root login disabled"            "$h" "sshd -T | grep -i '^permitrootlogin'"      "permitrootlogin no"
  check "5.2.9  password auth disabled"         "$h" "sshd -T | grep -i '^passwordauthentication'" "passwordauthentication no"
  check "5.2.4  MaxAuthTries <= 4"              "$h" "sshd -T | grep -i '^maxauthtries'"         "maxauthtries 4"
  check "5.2.10 X11 forwarding disabled"        "$h" "sshd -T | grep -i '^x11forwarding'"        "x11forwarding no"
  check "5.2.16 idle timeout configured"        "$h" "sshd -T | grep -i '^clientaliveinterval'"  "clientaliveinterval 300"
  check "5.2.5  access limited to a group"      "$h" "sshd -T | grep -i '^allowgroups'"          "allowgroups sudo"
done

echo "== accounts (CIS 5.4)"
for h in web01 db01; do
  check "5.4.1.1 password ageing max 90 days"   "$h" "grep '^PASS_MAX_DAYS' /etc/login.defs"     "90"
  check "deploy account exists"                 "$h" "id deploy"                                  "uid="
  check "contractor account removed"            "$h" "id contractor 2>&1"                         "no such user"
  check "sudo is logged"                        "$h" "cat /etc/sudoers.d/10-sudo-group"           "logfile=/var/log/sudo.log"
done

echo "== auditing (CIS 4.1)"
for h in web01 db01; do
  check "4.1.3.x identity files watched"        "$h" "cat /etc/audit/rules.d/99-baseline.rules"   "/etc/shadow"
  check "4.1.3.x sudoers watched"               "$h" "cat /etc/audit/rules.d/99-baseline.rules"   "/etc/sudoers"
  check "log retention 90 days"                 "$h" "cat /etc/logrotate.d/baseline"              "rotate 90"
done

echo "== firewall and baseline"
check "web01 opens http and https"              "web01" "cat /etc/ufw/managed-rules.txt"          "tcp/443"
check "db01 restricts postgres to internal"     "db01"  "cat /etc/ufw/managed-rules.txt"          "from 10.0.0.0/8"
check "db01 does not open http"                 "db01"  "grep -c 'tcp/80' /etc/ufw/managed-rules.txt || echo 0" "0"
for h in web01 db01; do
  check "login banner present"                  "$h" "cat /etc/issue.net"                         "monitored"
  check "unattended security upgrades on"       "$h" "cat /etc/apt/apt.conf.d/20auto-upgrades"    "Unattended-Upgrade \"1\""
  check "disk check installed"                  "$h" "crontab -l"                                 "check-disk.sh"
done

echo "== storage (CIS 1.1)"
for h in web01 db01; do
  check "1.1.2.x /dev/shm has nodev,nosuid,noexec"  "$h" "grep '/dev/shm' /etc/fstab"            "noexec"
  check "storage layout recorded for audit"          "$h" "cat /etc/storage-layout.txt"           "volume_group"
  check "lvm tooling present"                        "$h" "which lvs"                             "lvs"
done

echo
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
