# 🚀 Deployment of OpenNMS with Ansible ✨

[![CI](https://github.com/opennms-forge/ansible-opennms/actions/workflows/ci.yml/badge.svg)](https://github.com/opennms-forge/ansible-opennms/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/opennms-forge/ansible-opennms)](https://github.com/opennms-forge/ansible-opennms/releases/latest)
[![Ansible Galaxy](https://img.shields.io/ansible/collection/v/indigo423/opennms)](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/)
[![License](https://img.shields.io/github/license/opennms-forge/ansible-opennms)](LICENSE)

An Ansible collection that deploys OpenNMS Horizon on Debian 13, Ubuntu and EL 10 (CentOS Stream 10, Rocky Linux 10, AlmaLinux 10): Core, Minion and Sentinel, plus the system-level configuration that wires them to PostgreSQL, Kafka, Elasticsearch and a Prometheus remote_write store.

The roles configure only what cannot be set from the OpenNMS web UI or its APIs. The collection drives lab deployments and the OpenNMS benchmark rigs; it is still `v0.x` and not yet production-ready, and breaking changes land in minor releases and are called out in the release notes.

🕹️ What it does today:

* Installs Horizon Core, Minion and Sentinel at a pinned version, on one host or spread across several, with the package sources, JVM tuning, Kafka IPC, database initialisation and firewall rules each one needs
* Ships a reference distributed topology and a colocated test rig as inventories
* Provides stub roles for PostgreSQL, Kafka, Elasticsearch, Mimir, VictoriaMetrics and Pyroscope so a complete stack comes up on a sandbox host. None of them is production-grade
* Generates and vaults database credentials on first use instead of shipping defaults
* Is tested against the current Ubuntu LTS cloud image

🦄 What it does not do yet:

* Back up, restore or upgrade an existing OpenNMS Horizon installation
* Support EL 9 or older, or Fedora

![Repobeats analytics](https://repobeats.axiom.co/api/embed/f81f303e61554ad2e9f66b54cc8e847e593984f8.svg "Repobeats analytics image")

## 📦 Install from Ansible Galaxy

The collection is published as [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/).

```bash
ansible-galaxy collection install indigo423.opennms
```

Or pin a specific version via `requirements.yml`:

```yaml
collections:
  - name: indigo423.opennms
    version: "0.12.0"
```

Reference roles by their fully-qualified name (`indigo423.opennms.<role>`). The three production OpenNMS components each get their own play:

```yaml
- name: Horizon Core
  hosts: core
  become: true
  roles:
    - indigo423.opennms.common
    - indigo423.opennms.opennms_core

- name: Horizon Minion
  hosts: minion
  become: true
  roles:
    - indigo423.opennms.common
    - indigo423.opennms.opennms_minion

- name: Horizon Sentinel
  hosts: sentinel
  become: true
  roles:
    - indigo423.opennms.common
    - indigo423.opennms.opennms_sentinel
```

Each component role pulls in `openjdk`, `opennms_repositories`, `timesync`, `opennms_jvm_heap` and `opennms_tarball` via `include_role`, so those don't need to be declared explicitly.
`opennms_core` and `opennms_minion` pull in `opennms_icmp` the same way.
Per-role docs live in `roles/<name>/README.md`; configurable variables in `roles/<name>/defaults/main.yml`.
See [`RELEASING.md`](RELEASING.md) for the publish flow.

> **`timesync` can fail a deployment.** Unlike the other auto-included roles, it verifies the host clock is synchronised and stops the play when it is not — clock skew between components breaks Kafka RPC expiry, flow timestamps and time-series data. Set `timesync_required: false` to proceed anyway. See [`roles/timesync/README.md`](roles/timesync/README.md).

### 🧪 Non-production testing

For evaluation and CI the collection ships stub roles that stand up the services OpenNMS talks to. **None of these are production-grade** — they're convenient for a working stack on a single sandbox host.

- `indigo423.opennms.stub_pgsql` — PostgreSQL with the OpenNMS database and user provisioned.
- `indigo423.opennms.stub_kafka` — Apache Kafka 4.x in KRaft mode for OpenNMS IPC.
- `indigo423.opennms.stub_elasticsearch` — single-node Elasticsearch for flow data.
- `indigo423.opennms.stub_mimir` — Grafana Mimir for time-series storage. Installs through `indigo423.grafana.mimir` and adds what OpenNMS needs on top.
- For Grafana, install the [`indigo423.grafana`](https://galaxy.ansible.com/ui/repo/published/indigo423/grafana/) collection, a fork of `grafana.grafana`, and run `indigo423.opennms.grafana_provisioning` afterwards to enable the OpenNMS plugin. There is no `stub_grafana` — that role was replaced by the external collection.

For real deployments, plug in your own PostgreSQL, Kafka, Elasticsearch, and Grafana roles instead of the stubs.

## 🌿 Testing a branch build

CircleCI publishes only tarballs for a develop or feature branch of OpenNMS Horizon.
`opennms_core`, `opennms_minion` and `opennms_sentinel` can install such a tarball in place of the package.
This is a test facility and not for production.
The build must be Horizon 37.0.0 or later, because the roles install JDK 25.
A build of an older branch cannot be deployed with this collection.

### Get the URLs

Open the `tarball-assembly-only` job of the branch in CircleCI.
Its Artifacts tab lists the files under `tarballs/`.
Copy the link of each file you need from that tab.
For Core take `opennms-<version>.tar.gz` or `opennms-<version>-core.tar.gz`.
Both hold the same files.

### Set the variables

Set the URL of each component you want from the build in your inventory.
A component without a URL installs its package.

```yaml
opennms_version: 38.0.0
opennms_repo_dist: opennms-37   # no opennms-38 repository exists before 38 is released
opennms_core_tarball_url: https://output.circle-artifacts.com/output/job/<job-id>/artifacts/0/tarballs/opennms-38.0.0-SNAPSHOT.tar.gz
opennms_minion_tarball_url: https://output.circle-artifacts.com/output/job/<job-id>/artifacts/0/tarballs/minion-38.0.0-SNAPSHOT.tar.gz
opennms_sentinel_tarball_url: https://output.circle-artifacts.com/output/job/<job-id>/artifacts/0/tarballs/sentinel-38.0.0-SNAPSHOT.tar.gz
```

`opennms_version` is the base version of the build, without the `-SNAPSHOT` suffix.
The repository is still needed for native packages such as `jicmp` and `jrrd2`.
To mix a branch build with released packages, put them on separate hosts and set `opennms_version` and `opennms_repo_dist` only for the branch build hosts.

Then run your playbook as usual.
Keep the URLs in the inventory for every later run.

### Fresh hosts only

A tarball goes onto a host without the OpenNMS package of that component.
A new build means a new host.
There is no move to another build in place and no way back to the package.

The run stops in these cases:

- The URL is set and the OpenNMS package of that component is installed.
- The URL is set and the home is not `/opt/opennms`, `/opt/minion` or `/opt/sentinel`, because the shipped unit hardcodes it.
- The host holds a build and the URL is another one or empty.
  Set the variable to the URL the message names, or rebuild the host.
- The tarball is not the one of that component.
  The home then holds its files, so rebuild the host.

The record of the build is the file `.ansible-tarball-url` in the home.

### Logs

Logs stay under the home.

| Component | Folder |
|---|---|
| Core | `/opt/opennms/logs` |
| Minion | `/opt/minion/data/log` |
| Sentinel | `/opt/sentinel/data/log` |

### Limits

- The tarball is not verified.
  There is no checksum or signature check.
- CircleCI deletes artifacts after its retention period.
  A host that already holds the build does not download it again, but a new host needs a URL that still answers.
- If a tarball install fails half way, `.ansible-tarball-url` is not written.
  Run again with the same URL to finish it, or rebuild the host.
  Do not run that host without the URL, because the role would not refuse to install the package.
- `--skip-tags always` also skips the refusal of a run without the URL, as it skips every `always` guard.

The [`opennms_tarball`](roles/opennms_tarball/README.md) README says what the role does on the host.

## 🗺 Shipped inventories

Four inventories ship with the source repository.

| File | What it is | What it expects of you |
|---|---|---|
| `inventory/opennms-stack.yml` | **The reference topology.** Database, Kafka broker, Core and Minion on four separate hosts, with every endpoint and reachability value filled in. Deploys unedited once the addresses are yours. | Replace the four `ansible_host` addresses; narrow `postgres_hba_permissions_v4` to your network. |
| `inventory/simple-stack.yml` | A test rig that colocates every service on one host. Every endpoint stays at `localhost`, so it needs no name resolution. A colocated Minion has no segment to isolate, so this is not a deployment pattern. | Replace the one `ansible_host` address, and set a Grafana admin password (`grafana_ini.security.admin_password`) or drop the `grafana` group. |
| `inventory/minion.yml` | A Minion on its own, for adding a site to a Core that already exists. | Replace the address and point the Minion's Kafka bootstrap servers at your broker. |
| `inventory/smoke-orbstack.yml` | A local single-machine smoke test against an OrbStack machine. | Nothing, if you have OrbStack; it is not meant as an example. |

Endpoints are declared in the inventory, next to the hosts they name, rather than derived inside the roles.
Each role keeps a literal default, so a role installed on its own from Galaxy behaves the same whether or not an inventory group of a given name exists.
Cluster *shape* is the opposite case and is derived by the roles from group membership, because the group is the only thing that knows which hosts are members.

Each dependency endpoint has one variable that carries it:

| Dependency | Consumed by | Variable | Role default |
|---|---|---|---|
| PostgreSQL | `opennms_core`, `opennms_sentinel` | `opennms_datasource_db_host` (plus `_port`, `_name`) | `localhost` |
| Kafka | `opennms_core` | `opennms_properties_message_broker["org.opennms.core.ipc.kafka.bootstrap.servers"]` | `localhost:9092` |
| Kafka | `opennms_minion` | `opennms_minion_kafka["bootstrap.servers"]` | `localhost:9092` |
| Kafka | `opennms_sentinel` | `opennms_sentinel_kafka["bootstrap.servers"]` | derived from the `message_broker` group |
| Elasticsearch | `opennms_core` or `opennms_sentinel` | `opennms_elastic_flows.elasticUrl` | unset — flows off |
| Mimir / VictoriaMetrics | `opennms_core` | `opennms_remotewrite.write_url`, `.read_url` | `http://localhost:8080/…`, disabled |

Two server-side settings decide whether those endpoints work at all, and both live with the service rather than with its client:
`postgres_listen_addresses` and `postgres_hba_permissions_v4` on the database host, and `kafka_server_properties["advertised.listeners"]` on the broker.
The broker's is an *advertise* address — the one it hands back to a client, which then reconnects to it — so leaving it at `localhost` sends every remote client back to itself.

## 🔐 First-time setup: bootstrap database credentials

The collection ships no plaintext database passwords. Before your first deployment, run the bootstrap playbook against your inventory to generate strong random credentials and store them in an Ansible Vault file:

```bash
ansible-playbook -i <path-to-your-inventory-file> indigo423.opennms.init_secrets
```

Pass a single inventory **file** (not a directory). For multi-inventory setups, run the bootstrap once per inventory, or pass `-e secrets_dest_dir=<path>` to choose where the vault lands explicitly.

The bootstrap:

- Writes a vault password file at `~/.config/ansible-opennms/vault-pass` (mode `0600`). **This file is the master key — back it up to a password manager.** Losing it leaves your encrypted vault unrecoverable.
- Generates random 32-character passwords for `opennms_datasource_db_password` and `postgres_password`.
- Writes them to `<inventory_dir>/group_vars/opennms_stack/vault.yml` (encrypted) and `vars.yml` (references). Commit both files to your inventory.
- Prints the recommended `ansible.cfg` snippet at completion. Add this line under `[defaults]` in your project's `ansible.cfg`, your `~/.ansible.cfg`, OR set it via the `ANSIBLE_VAULT_PASSWORD_FILE` env var:

  ```ini
  [defaults]
  vault_password_file = ~/.config/ansible-opennms/vault-pass
  ```

After this one-time setup, every `ansible-playbook` invocation resolves the vault password automatically — no `--ask-vault-pass` flag required.

### Migration

- **Already overriding credentials in your inventory?** No action required. Your overrides take precedence over the role defaults (which are now sentinel strings that fail the play if not overridden).
- **Relied on the shipped defaults (`p4a55word!`/`oth3rP455w0rd!`)?** Run the bootstrap once. The next playbook run will rotate PostgreSQL via `ALTER USER` and re-populate the OpenNMS Secure Credential Vault.
- **Source-repo developers:** `group_vars/` moved to `inventory/group_vars/`. Re-run the bootstrap if you had committed values in the old location.

### Rotation

Re-run the bootstrap with `-e force_rotate=true` to regenerate the credential values (the vault password file is preserved):

```bash
ansible-playbook -i <inventory> indigo423.opennms.init_secrets -e force_rotate=true
```

Then re-run the deployment playbook to propagate the new values to every consumer:

- `stub_pgsql` (or your own PostgreSQL role) — `ALTER USER` runs against the admin and application roles.
- `opennms_core` — `scvcli set postgres` and `scvcli set postgres-admin` rewrite SCV.
- `opennms_sentinel` — the distributed datasource config file is rewritten.
- The Grafana data source (provisioned via the upstream collection) — re-provisioned with the new value.

### Recovery from a lost vault password file

If `~/.config/ansible-opennms/vault-pass` is gone and you have no backup, the encrypted vault is unrecoverable. Run the bootstrap with `-e force_reinit=true` to regenerate everything:

```bash
ansible-playbook -i <inventory> indigo423.opennms.init_secrets -e force_reinit=true
```

This destroys the existing `vault.yml`. After it completes, you must also reset the PostgreSQL admin password before re-running the deployment, because the database still holds the now-lost password:

- For `stub_pgsql` on a host you control: `sudo -u postgres psql -c '\password postgres'` and enter the new value at the prompt. The prompt takes any character, a quote included. Read the new value via `ansible-vault view --vault-password-file ~/.config/ansible-opennms/vault-pass <vault.yml path>`.
- For external PostgreSQL: ask your DBA to reset the admin password to match the new vault value, or accept a database wipe.

## 🏷 Tags

`--tags core`, `--tags minion` and `--tags sentinel` each bring up their component on a fresh host.
The tag selects every task of its role, from the JDK and the package repository to the firewall.
`--tags opennms` does the same for all three components in one run.

Neither a component tag nor `opennms` deploys what the components talk to.
Run the plays for PostgreSQL and Kafka first, or run once without a tag filter.

Every other tag, such as `kafka`, `configuration` or `firewall`, selects a part of a role.
Use those on a host that already had a full run.

## 🎯 Scope

* Gives users the possibility to deploy the components following best-practices
* Given the current contribution and resources, adding OS variants is not such a high priority right now

We are open and welcome constructive contributions. See [CONTRIBUTING.md](CONTRIBUTING.md) for how to get a change merged — commits need a DCO sign-off (`git commit -s`), and AI-assisted work needs an `Assisted-by:` trailer. Questions go where [SUPPORT.md](SUPPORT.md) says; everyone taking part is bound by the [Code of Conduct](CODE_OF_CONDUCT.md).

Found a security issue? Please don't open a public issue — see [SECURITY.md](SECURITY.md).

## 🗺 Design principle

* Only allow configuration of system configuration files that can't be modified from the web user interface or external APIs
* function > variation, better having a smaller crowd with happy people using Debian/Ubuntu as a base OS, than a larger unhappy crowd with support for many other operating systems

## 👋 Say hello

You are very welcome to join us to make this repo a better place.
You can find us at:

* Public OpenNMS [Mattermost Chat](https://chat.opennms.com/opennms/channels/opennms-discussion)
* If you have longer discussions to share ideas use our [OpenNMS Discourse](https://opennms.discourse.group) and tag your post with `sig-ansible`
* If you want to get an idea of what we are working on, have a look at the public [Project board](https://github.com/orgs/opennms-forge/projects/4)

## 📄 License

GPL-3.0-or-later — see [LICENSE](LICENSE).
