# Ansible control node. The docker CLI is included so the lab can target containers through the
# docker connection plugin; against real servers the same playbooks run over SSH.
FROM alpine/ansible:2.18.1
RUN apk add --no-cache docker-cli bash bc && \
    ansible-galaxy collection install community.general ansible.posix
WORKDIR /work
