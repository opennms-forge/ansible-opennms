# Copyright 2026 Ronny Trommer <ronny@no42.org>
# SPDX-License-Identifier: GPL-3.0-or-later
.PHONY: help deps lint check-credentials check-urls check-render check-render-record check-tags check-flow-adapters check-kafka-disk-budget check-platform check-horizon-version-floor check-jvm-heap check-es-upgrade-path check-pgsql-cluster-version check-core-package-config check-repository-key check-sentinel-http-port check-remotewrite-plugin check-tarball check-ci-gates verify

help:
	@echo "Targets:"
	@echo "  deps                 Install the Ansible collections this repo depends on"
	@echo "  lint                 Run ansible-lint against the production profile"
	@echo "  check-credentials    Fail on plaintext placeholder credentials in defaults or group_vars"
	@echo "  check-urls           Resolve every composed download URL in role defaults"
	@echo "  check-render         Compare rendered configuration to the recorded expectations"
	@echo "  check-render-record  Re-record those expectations after an intended change"
	@echo "  check-tags           Fail when a tag filter can select a task without what it depends on"
	@echo "  check-flow-adapters  Run the Core flow adapter switch, the Sentinel adapter cleanup and the Sentinel system property on scratch files"
	@echo "  check-kafka-disk-budget  Run the Kafka disk budget guard on fake mount facts"
	@echo "  check-platform       Run every role's platform check on fake facts"
	@echo "  check-horizon-version-floor  Run the Horizon version check of Core, Minion and Sentinel on both sides of the floor"
	@echo "  check-jvm-heap       Run the JVM heap rule on fake RAM facts"
	@echo "  check-es-upgrade-path  Run the Elasticsearch upgrade-path check on fake installed versions"
	@echo "  check-pgsql-cluster-version  Run the PostgreSQL cluster-version check on fake cluster lists"
	@echo "  check-core-package-config  Run Core's check for configuration files a package upgrade left unmerged"
	@echo "  check-repository-key  Run the shared repository-key check on a throwaway key with a subkey"
	@echo "  check-sentinel-http-port  Run the Sentinel Karaf HTTP port task on scratch files"
	@echo "  check-remotewrite-plugin  Run the remote-write plugin cleanup of Core on scratch files"
	@echo "  check-tarball        Run the tarball refusals on fake facts, unpack and start script on scratch folders"
	@echo "  check-ci-gates       Fail when a check verify runs has no step in CI"
	@echo "  verify               lint + check-credentials + check-urls + check-render + check-tags + check-flow-adapters + check-kafka-disk-budget + check-platform + check-horizon-version-floor + check-jvm-heap + check-es-upgrade-path + check-pgsql-cluster-version + check-core-package-config + check-repository-key + check-sentinel-http-port + check-remotewrite-plugin + check-tarball + check-ci-gates"

deps:
	ansible-galaxy collection install -r requirements.yml

lint:
	ansible-lint

check-credentials:
	tests/check-plaintext-credentials.sh

# Catches a version variable and its URL template disagreeing about a tag
# prefix — a defect ansible-lint cannot see, since the YAML is valid either way.
check-urls:
	ansible-playbook tests/check-download-urls.yml

# Renders role templates against fixture inventories and compares the result to
# recorded expectations. Catches string-level defects in generated configuration
# — quoting, escaping, list joining, ordering, single-node versus cluster shape
# — which ansible-lint cannot see, because the YAML is valid either way.
#
# One ansible-playbook process per fixture, so no fixture can inherit another's
# variables through include_vars.
check-render:
	@set -e; \
	for fixture in tests/render/fixtures/*/; do \
		name=$$(basename "$$fixture"); \
		echo "== render fixture: $$name"; \
		ansible-playbook -i "$$fixture/hosts.yml" tests/check-rendered-config.yml -e "fixture=$$name"; \
	done

# Rewrites the expectations from what the roles currently render. Deliberately a
# separate target: an expectation that updated itself would make the check
# self-confirming, so re-recording is something a person chooses and a reviewer
# sees in the diff.
check-render-record:
	@set -e; \
	for fixture in tests/render/fixtures/*/; do \
		name=$$(basename "$$fixture"); \
		echo "== recording fixture: $$name"; \
		ansible-playbook -i "$$fixture/hosts.yml" tests/check-rendered-config.yml -e "fixture=$$name" -e render_record=true; \
	done

# Catches a tag filter that selects a task but skips what it needs: a value
# registered under narrower tags (#241), or the tasks inside an include whose
# own tags miss theirs (#175, #186). Valid YAML either way, so lint cannot see
# it. PyYAML comes with ansible-core, so the default is the interpreter
# ansible-playbook runs on, read from its shebang; set PYTHON to override.
PYTHON ?= $(or $(shell sed -n '1s/^\#!//p' "$$(command -v ansible-playbook)" 2>/dev/null),python3)
check-tags:
	$(PYTHON) tests/check-tag-reachability.py

# Runs the Core role's Telemetryd tasks against a copy of the stock
# telemetryd-configuration.xml. They edit a packaged file in place, so
# check-render has no template to render; this checks which adapters they
# touch, that a second run changes nothing, and that the switch reverses.
# The second play runs the Sentinel role's adapter cleanup against a scratch
# directory: it deletes files, and may only delete the ones the role wrote.
# The third play runs the Sentinel role's opennms.home task against a scratch
# properties file: it may only touch that one line.
check-flow-adapters:
	ansible-playbook tests/check-flow-adapters.yml
	ansible-playbook tests/check-sentinel-adapter-cleanup.yml
	ansible-playbook tests/check-sentinel-system-properties.yml

# Runs the Kafka role's disk budget guard without facts, on a disk too small
# for a positive retention, and on one that fits. The render harness cannot
# show these, because it stops before rendering.
check-kafka-disk-budget:
	ansible-playbook tests/check-kafka-disk-budget.yml

# Runs the platform check of every role on fake facts, for platforms on both
# sides of what the roles support. The render harness cannot show a refusal,
# because it renders templates and runs no assert.
check-platform:
	ansible-playbook tests/check-platform.yml

# Runs the Horizon version check of Core, Minion and Sentinel with releases on
# both sides of the floor. The render harness cannot show it, because it
# renders templates and runs no assert.
check-horizon-version-floor:
	ansible-playbook tests/check-horizon-version-floor.yml

# Runs the opennms_jvm_heap role on fake RAM facts: the heap it sets for each
# host shape and when it stops the run. The render harness cannot show it,
# because it renders templates and runs no assert. The roles path lets the
# check include the roles by name. The second run is under a tag filter: the
# rule must set the heap there too. The third finds Core's opennms.conf task
# under --tags heap. The loop checks that every component playbook sizes the
# heap, also those that run no common role.
check-jvm-heap:
	ANSIBLE_ROLES_PATH=roles ansible-playbook -i tests/jvm-heap/hosts.yml tests/check-jvm-heap.yml
	ANSIBLE_ROLES_PATH=roles ansible-playbook -i tests/jvm-heap/hosts.yml tests/check-jvm-heap.yml --tags heap
	ANSIBLE_ROLES_PATH=roles ansible-playbook tests/jvm-heap-core-tag.yml --list-tasks --tags heap | grep -q 'Render OpenNMS environment configuration'
	for p in hzn-core-db-deployment.yml hzn-minion-deployment.yml hzn-sentinel-deployment.yml; do \
	  ansible-playbook -i localhost, $$p --list-tasks | grep -q 'Size the JVM heap from host RAM' || { echo "$$p does not size the heap"; exit 1; }; \
	done

# Runs the upgrade-path check of stub_elasticsearch on installed versions,
# cluster sizes and repository overrides on both sides of what the role can
# upgrade in one run, and checks where the 8.19 step waits for the node. The
# render harness cannot show a refusal.
check-es-upgrade-path:
	ANSIBLE_ROLES_PATH=roles ansible-playbook tests/check-es-upgrade-path.yml

# Runs the cluster-version check of stub_pgsql on fake lists of the clusters
# a host holds: a fresh host, the pg_version cluster, both sides of an upgrade,
# and older or newer clusters only. The render harness cannot show a refusal.
# It also checks that the role reaches no OpenNMS package source and installs
# gnupg before it first runs gpg.
check-pgsql-cluster-version:
	ANSIBLE_ROLES_PATH=roles ansible-playbook tests/check-pgsql-cluster-version.yml

# Runs Core's check for configuration files a package upgrade left beside the
# host's own, on fake file lists, and checks that it runs before install -dis
# and the service start. The render harness cannot show a refusal.
check-core-package-config:
	ANSIBLE_ROLES_PATH=roles ansible-playbook tests/check-core-package-config.yml

# Runs the repository_key role on a throwaway key with a subkey, served from a
# local file: which fingerprints it accepts, which it refuses, and that nothing
# reaches the keyring path before the check passed. Needs gpg on the controller.
check-repository-key:
	ANSIBLE_ROLES_PATH=roles ansible-playbook tests/check-repository-key.yml

# Runs the Sentinel role's Karaf HTTP port task against a scratch
# org.ops4j.pax.web.cfg: the default differs from Minion's 8181, only the
# active port line changes, and a second run changes nothing.
check-sentinel-http-port:
	ansible-playbook tests/check-sentinel-http-port.yml

# Runs Core's remote-write plugin cleanup against scratch directories, with a
# fake service manager: it stops Core and deletes the Karaf cache, so it may
# act only on files the role wrote. Also checks that the removed variables are
# refused and that one properties file sets the time-series strategy.
check-remotewrite-plugin:
	ansible-playbook tests/check-remotewrite-plugin.yml

# Runs the refusals of opennms_tarball on fake facts: a host with the
# component's package, a home the shipped unit does not use, and a marker that
# names another build. The render harness cannot show a refusal. Then unpacks
# small fixture tarballs and generates the start script in a scratch folder.
# The loop checks that no component playbook loses the refusal to
# --skip-tags packages or --skip-tags package.
# Needs GNU tar on the controller, on macOS from `brew install gnu-tar`, which
# installs it as `gtar`. Ansible finds `gtar` by itself.
check-tarball:
	ANSIBLE_ROLES_PATH=roles ansible-playbook tests/check-tarball.yml
	for p in hzn-core-db-deployment.yml hzn-minion-deployment.yml hzn-sentinel-deployment.yml; do \
	  for t in packages package; do \
	    ansible-playbook -i localhost, $$p --list-tasks --skip-tags $$t | grep -q 'from a tarball' || { echo "$$p --skip-tags $$t skips the tarball refusal"; exit 1; }; \
	  done; \
	done

# Every check verify runs. CI runs each one as its own step.
VERIFY_TARGETS := lint check-credentials check-urls check-render check-tags check-flow-adapters check-kafka-disk-budget check-platform check-horizon-version-floor check-jvm-heap check-es-upgrade-path check-pgsql-cluster-version check-core-package-config check-repository-key check-sentinel-http-port check-remotewrite-plugin check-tarball check-ci-gates

# Fails when a check in VERIFY_TARGETS has no step in the CI workflow. The
# other lines run the check on fixture workflows and expect it to refuse a
# missing, commented or longer-named step, and a step CI may skip.
check-ci-gates:
	sh tests/check-ci-gates.sh $(VERIFY_TARGETS)
	out=$$(WORKFLOW=tests/ci-gates/anchors.yml sh tests/check-ci-gates.sh present no-such-check commented extra) && exit 1; test "$$out" = 'verify runs these, CI does not: no-such-check commented extra'
	out=$$(WORKFLOW=tests/ci-gates/skipped.yml sh tests/check-ci-gates.sh guarded) && exit 1; case "$$out" in "CI may skip a step or let it fail"*) ;; *) exit 1 ;; esac

verify: $(VERIFY_TARGETS)
