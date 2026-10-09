#!/usr/bin/env bash
# Start two systemd-enabled containers to act as target servers.
set -euo pipefail
for h in web01 db01; do
  docker rm -f "$h" >/dev/null 2>&1 || true
  docker run -d --name "$h" --hostname "$h" --privileged \
    --cgroupns=host -v /sys/fs/cgroup:/sys/fs/cgroup:rw \
    geerlingguy/docker-ubuntu2604-ansible:latest /lib/systemd/systemd >/dev/null
done
sleep 5
docker ps --filter name=web01 --filter name=db01 --format '{{.Names}} {{.Status}}'
