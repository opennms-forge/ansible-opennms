# stub_elasticsearch

POC / test stub that deploys a single-node Elasticsearch instance for OpenNMS flow data.

> **Not for production.** This role exists for evaluation and CI scenarios only. Use a dedicated Elasticsearch operator or cluster role for real deployments.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

## Key verification

The role verifies the **fingerprint** of the downloaded signing key, not the SHA-256 of the key file, matching `opennms_repositories` and `stub_pgsql`.

A fingerprint is a hash over the public key packet, so it *is* the key's identity, and it survives re-exports, re-armoring and repository host migrations. A file hash survives none of those, so pinning it produces hard failures on harmless events while never establishing which key was actually trusted.

Verification runs after the key is converted to GPG format and before it is copied into `/usr/share/keyrings/`, so a key that fails the check never reaches a trusted location.

### Provenance of the pinned fingerprint

`46095ACC8548582C1A2699A9D27D666CD88E42B4`

| Property | Value |
|---|---|
| User ID | `Elasticsearch (Elasticsearch Signing Key) <dev_ops@elasticsearch.org>` |
| Algorithm | RSA-2048 |
| Created | 2013-09-16 |
| Subkey | `3B0C6695387682E18F77B489AB6B7FCB60D31954` |

Corroborated by two sources independent of the key file itself:

- `keys.openpgp.org` returns a key under this fingerprint with the same creation timestamp and the same subkey.
- The repository's own `packages/8.x/apt/dists/stable/Release.gpg` is signed by this fingerprint, so it is demonstrably the key that signs the packages.

Change the pinned value only against comparable evidence.

Note that this key is RSA-2048 and dates from 2013, appreciably older than the OpenNMS signing key. A rotation is correspondingly more plausible, which is why the accepted value is a list rather than a single fingerprint.

## Variables

See [`defaults/main.yml`](defaults/main.yml).

| Variable | Default | Purpose |
|---|---|---|
| `es_key_url` | `https://artifacts.elastic.co/GPG-KEY-elasticsearch` | Where the signing key is fetched from. |
| `es_key_fingerprints` | `["46095ACC…D88E42B4"]` | Accepted primary-key fingerprints. Authoritative trust control. |
| `es_key_sha256` | `null` | Optional file-hash pin. Off by default; set it to opt into a second, stricter gate. |
| `es_key_ring_file` | `/usr/share/keyrings/elasticsearch-keyring.gpg` | Where the verified keyring is installed. |
| `es_version` | `9.6.0` | Elasticsearch version to install. |
| `es_repo_base_url` | `https://artifacts.elastic.co/packages` | Base of the package repositories. The role appends `<major>.x/apt` or `<major>.x/yum` for the major it installs, so a mirror needs Elastic's layout below this base. |
| `es_rpm_key_file` | `/etc/pki/rpm-gpg/RPM-GPG-KEY-elasticsearch` | Where the verified key is stored for rpm and dnf (EL 10). |
| `es_jvm_options` | `[]` | Extra JVM options, one `jvm.options` line per item, for example `["-Xms2g", "-Xmx2g"]`. Written to `jvm.options.d/_ansible.jvm.options`; an empty list removes that file. |

Fingerprints are compared case-insensitively with spaces stripped, so a value pasted from `gpg` output in spaced display format also matches.

### Handling a key rotation

`es_key_fingerprints` is a list so that a rotation is an append, not a swap. Verify the new fingerprint out-of-band first, then carry both through the transition:

```yaml
es_key_fingerprints:
  - "46095ACC8548582C1A2699A9D27D666CD88E42B4"  # Elasticsearch Signing Key (2013)
  - "<new fingerprint>"                          # successor key
```

Drop the retired entry once every host has been converged.

## Flow sums without the drift plugin

Horizon 37 computes the sums for flow graphs with a Painless script, which Elasticsearch runs without any configuration.
The role therefore installs no OpenNMS drift plugin, and removes the one earlier versions installed.
Elasticsearch 9 refuses to start while a plugin built for another version is installed.
Every OpenNMS role in this collection refuses Horizon older than 37, so no supported Core needs the plugin.

## Upgrade from Elasticsearch 8

Elasticsearch 9 starts only on data written by 8.19 or later.
On a node with an older 8.x, the role installs the latest 8.19 from the `8.x` repository below `es_repo_base_url`, starts it, waits until it answers, and then installs `es_version`.
That takes one run.
A mirror must serve that `8.x` tree as well as the target major.
Without it the run stops at the 8.19 step, after the role has rewritten the package source, and the node stays on its old 8.x.
Measured on Debian 13 from 8.18.2 to 9.6.0 on a single node: the data stayed intact, and the existing `elasticsearch.yml` and `jvm.options.d` file worked unchanged.

On a cluster, the members of `es_cluster_group`, the upgrade is a full-cluster restart in the same run:

1. Every member below 8.19 installs the latest 8.19 and restarts.
2. Every member waits until `_cluster/health` is yellow or green and `_nodes` lists every member on 8.19.
3. Every member installs `es_version` and restarts at the end of the play, and the role waits until health is yellow or green and `_nodes` lists every member on `es_version`.

The cluster serves no requests while it restarts, so the OpenNMS flow store is down twice for the length of a restart.
Plan the run for a maintenance window.
A run interrupted after step 1 continues: members already on 8.19 skip the install and wait for the others.
A member without Elasticsearch installs `es_version` once the others run 8.19.
The role reads each member's installed version from the facts of this play, so it runs without `serial`, and a new member joins under `--limit` only once the cluster runs 9.

The role refuses the upgrade, before it changes anything, in these cases:

- **Elasticsearch 7.x** on any member. Version 9 cannot read 7.x indices. Follow Elastic's upgrade guide to 8.19 and reindex.
- **A run that does not reach every member** of a cluster with a member on 8.x, for example under `--limit`. Run the role on the whole group.
- **A cluster with security on.** The waits read the cluster without credentials, so the role refuses the step when `xpack.security.enabled` is on or unset in `es_configuration`. Take every node to 8.19 first, one at a time:
  1. Stop Elasticsearch, then remove `/usr/share/elasticsearch/plugins/drift`.
  2. Install the latest 8.19 from the 8.x repository, for example `apt-get install elasticsearch=8.19.*`.
  3. Start Elasticsearch and wait until `_cluster/health` is green, then go to the next node.
  4. Run the role. It installs `es_version` on all nodes.

A node where 9.x was installed by hand straight from an older 8.x does not start, and the role sees 9.x installed.
Install the latest 8.19 over it, start it, then run the role.
The failed start does not change the node's data, so 8.19 starts on it.

## Example

```yaml
- hosts: elasticsearch
  roles:
    - indigo423.opennms.stub_elasticsearch
```

## License

GPL-3.0-or-later
