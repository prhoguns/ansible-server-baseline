#!/usr/bin/env bash
# The test that separates configuration management from scripting: run the playbook twice.
# The second run must report zero changed tasks on every host. A role that is not idempotent
# will "fix" something every run, which means it is really rewriting rather than converging.
set -euo pipefail
cd "$(dirname "$0")/.."
ansible_run() {  # the repo path can contain spaces, so build the command as an array
  docker run --rm -v "$PWD:/work" -v /var/run/docker.sock:/var/run/docker.sock -w /work ansible-control "$@"
}

echo "== run 1 (converge)"
ansible_run ansible-playbook playbooks/site.yml > /tmp/run1.txt 2>&1; grep -A3 "PLAY RECAP" /tmp/run1.txt

echo
echo "== run 2 (must be all ok, zero changed)"
ansible_run ansible-playbook playbooks/site.yml > /tmp/run2.txt 2>&1; grep -A3 "PLAY RECAP" /tmp/run2.txt

echo
changed=$(grep -oE 'changed=[0-9]+' /tmp/run2.txt | grep -oE '[0-9]+' | paste -sd+ - | bc)
failed=$(grep -oE 'failed=[0-9]+' /tmp/run2.txt | grep -oE '[0-9]+' | paste -sd+ - | bc)
echo "second run: changed=$changed failed=$failed"
if [ "$changed" = "0" ] && [ "$failed" = "0" ]; then
  echo "PASS idempotent"
else
  echo "FAIL not idempotent"; exit 1
fi
