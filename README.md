# Ansible Server Baseline

_Status: Built and verified September 22–23, 2026. Every result below came from a real run against live containers._

Linux server provisioning and hardening as code: users, SSH, firewall, auditing, storage, patching
and monitoring, applied from one playbook to servers with different roles — and **verified twice**,
once by proving the playbook is idempotent and once by inspecting the hosts against CIS Benchmark items.

**Stack:** Ansible 2.21, Ubuntu 24.04 targets, Docker (for the lab), bash.

## Proof it works

Two things separate configuration management from a pile of shell scripts. Both are tested here.

### It converges — `tests/test_idempotence.sh`

```
== run 2 (must be all ok, zero changed)
db01    : ok=27  changed=0  unreachable=0  failed=0
web01   : ok=27  changed=0  unreachable=0  failed=0

second run: changed=0 failed=0
PASS idempotent
```

A second run changes nothing. A role that is not idempotent rewrites the same file every time, which
means you can never tell real drift from noise.

### It produces the state it claims — `tests/test_compliance.sh`

Inspects the running hosts rather than trusting the play recap. **41 checks, 0 failures:**

```
== SSH (CIS 5.2)
  PASS  5.2.7  root login disabled                      [web01] [db01]
  PASS  5.2.9  password auth disabled                   [web01] [db01]
  PASS  5.2.4  MaxAuthTries <= 4                        [web01] [db01]
  PASS  5.2.5  access limited to a group                [web01] [db01]
== accounts (CIS 5.4)
  PASS  contractor account removed                      [web01] [db01]
  PASS  sudo is logged                                  [web01] [db01]
== firewall
  PASS  web01 opens http and https
  PASS  db01 restricts postgres to internal
  PASS  db01 does not open http
== storage (CIS 1.1)
  PASS  1.1.2.x /dev/shm has nodev,nosuid,noexec        [web01] [db01]
```

`sshd -T` is used rather than grepping the config file, so the check reflects what sshd will actually
enforce — including settings inherited from elsewhere.

## The roles

| Role | What it manages | Notes |
|---|---|---|
| [common](roles/common) | Packages, timezone, chrony, unattended **security** upgrades, login banner | Security patches automatic, everything else deliberate |
| [users](roles/users) | Accounts, groups, SSH keys, password ageing, sudo policy | Declarative: `state: absent` deprovisions everywhere. Sudo is logged with `log_input, log_output` |
| [ssh_hardening](roles/ssh_hardening) | Hardened sshd via `sshd_config.d` drop-in, validated with `sshd -t` before it is written | Group-based access (`AllowGroups sudo`), not per-user lines that drift |
| [firewall](roles/firewall) | ufw default-deny plus per-role rules | `server_role: web` and `server_role: database` get different surfaces from one playbook |
| [storage](roles/storage) | LVM volume group, logical volumes, filesystems, fstab; `/dev/shm` mount options | LVM is opt-in per host; the intended layout is written to `/etc/storage-layout.txt` for audit |
| [nfs_client](roles/nfs_client) | NFS mounts, persisted in fstab | |
| [auditing](roles/auditing) | auditd rules for identity, privilege and sshd changes; 90-day log retention | Answers "who changed who can be root" |
| [monitoring](roles/monitoring) | Disk-space check to syslog every 15 minutes | Warns at 80% before `/var/log` fills |

## Playbooks

```bash
ansible-playbook playbooks/site.yml                    # converge everything
ansible-playbook playbooks/check.yml --check --diff    # read-only drift report, changes nothing
ansible-playbook playbooks/patch.yml --limit web01     # serial patching, reports if a reboot is needed
```

`check.yml` in `--check` mode is the one to run on a schedule: anything reported as *changed* is
configuration that has drifted from the source of truth.

## Run the lab

No SSH keys or VMs needed — the inventory targets containers through Ansible's `docker` connection
plugin. The same roles run over SSH against real servers by changing `ansible_connection`.

```bash
git clone https://github.com/prhoguns/ansible-server-baseline.git && cd ansible-server-baseline
docker build -t ansible-control .          # control node: ansible + docker CLI + collections
bash tests/lab_up.sh                       # two systemd Ubuntu 24.04 targets: web01, db01
bash tests/test_idempotence.sh             # converge, then prove the second run changes nothing
bash tests/test_compliance.sh              # 41 checks against the running hosts
```

## Runbooks

- [A Linux server is unhealthy](runbooks/01-triage.md) — the order to work in: what changed, resources, processes, disk I/O, network, permissions. Includes the commands, and why `available` memory matters more than `free`, and why inodes run out before disk space.
- [Onboarding and offboarding](runbooks/02-user-lifecycle.md) — why accounts live in a variable file, how to verify a removal actually happened everywhere, and what sudo logging plus auditd let you answer.
- [Patching](runbooks/03-patching.md) — monthly cycle, canary host first, how to roll back a Debian package, and what kernel updates require.

## Things learned the hard way

- `sshd -t` (used to validate the config before writing it) fails with *"Missing privilege separation
  directory: /run/sshd"* on a fresh install, because the directory is created when sshd first starts.
  The role creates it first.
- Setting a timezone requires `tzdata` to already be installed. Ordering inside a role matters as
  much as ordering between roles.
- The `community.general.timezone` and `ufw` modules need systemd and a real init to behave, which is
  why the lab uses systemd-enabled images rather than plain `ubuntu:22.04`.
- `paste -sd+` with no file argument reads nothing in some shells; `paste -sd+ -` is the portable form.

## Next

- `ansible-lint` and `molecule` in CI for role-level scenario tests.
- Ansible Vault for secrets, with the key in a KMS rather than a file.
- A `hardening` role driven by a full CIS Level 1 profile, with exceptions documented per host.
- `node_exporter` plus Prometheus alert rules instead of a cron script writing to syslog.
