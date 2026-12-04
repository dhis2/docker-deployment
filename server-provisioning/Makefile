# bootstrap, firewall and harden come from the sre.server collection in dhis2-sre/server-baseline, so
# the hardening has one implementation shared with the other projects that run DHIS2 workloads on
# plain servers.
#
# It is pinned to a tag in ../requirements.yml. Override this to install it from somewhere else and
# try a change before it is tagged, with a local clone or a branch:
#
#   make provision SERVER_BASELINE=/path/to/server-baseline
#   make provision SERVER_BASELINE=git+https://github.com/dhis2-sre/server-baseline.git,my-branch
SERVER_BASELINE ?=
GALAXY_SOURCE = $(if $(SERVER_BASELINE),$(SERVER_BASELINE),--requirements-file ../requirements.yml)

# Ansible from the virtualenv `make venv` creates, at the version pinned in requirements.txt. Without
# that virtualenv, whatever Ansible is on your PATH is used.
ANSIBLE_BIN = $(if $(wildcard .venv/bin/ansible-playbook),.venv/bin/)

# The sudo password is read from .ansible_become_pass. Where sudo needs no password, as on most
# cloud images, leave the file empty or do not create it: Ansible rejects an empty password file
# ("Empty password was provided"), so the option is only passed when the file has content.
BECOME_PASSWORD = $(if $(shell test -s .ansible_become_pass && echo yes),--become-password-file ./.ansible_become_pass)

# Prepares the server: the shared baseline, then a checkout of this repository in deploy_dir. It
# starts nothing. Bringing the stacks up is `make start-*` on the host, by an operator.
provision: collections
	$(ANSIBLE_BIN)ansible-playbook --verbose --inventory inventory/production.ini playbooks/provision.yml $(BECOME_PASSWORD)

# --force because ansible-galaxy leaves an already installed collection alone otherwise, which would
# quietly keep the previous baseline after the pin, or SERVER_BASELINE, changes.
collections:
	$(ANSIBLE_BIN)ansible-galaxy collection install --force $(GALAXY_SOURCE)

# Installs the pinned Ansible into ./.venv, so every operator provisions with the same version.
venv:
	python3 -m venv .venv
	.venv/bin/python -m pip install --requirement requirements.txt

.PHONY: provision collections venv
