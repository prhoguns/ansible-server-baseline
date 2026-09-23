# Runbook: onboarding and offboarding

Accounts are declared in `roles/users/defaults/main.yml`, not created by hand. That file is the
source of truth and the audit answer to "who has access to these servers".

## Onboard
1. Add an entry to `managed_users` with `state: present`, the groups they need, and their public key.
2. `ansible-playbook playbooks/check.yml --limit <host>` — read-only, shows exactly what will change.
3. `ansible-playbook playbooks/site.yml`.
4. Verify: `id <user>` and `ssh -o BatchMode=yes <user>@host true`.

Access is group-based: `AllowGroups sudo` in the SSH config means adding someone to `sudo` grants
login. Do not add per-user `AllowUsers` lines; they drift.

## Offboard
1. Set `state: absent` on their entry — do not delete the entry, so the removal is recorded.
2. Run the playbook. The role removes the account and its home directory.
3. Rotate anything they held: shared credentials, API keys, the `deploy` key if they had it.
4. Verify on every host: `id <user>` must return "no such user". `tests/test_compliance.sh` checks
   exactly this for the `contractor` account.

## Why sudo is logged
`roles/users` writes `Defaults logfile=/var/log/sudo.log` with `log_input, log_output`, and
`roles/auditing` watches `/etc/sudoers` and `/etc/sudoers.d/`. Between them you can answer "who ran
what as root, and who changed who can be root" — the two questions an auditor always asks.
