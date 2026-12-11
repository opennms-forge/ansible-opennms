# stub_kafka

POC / test stub that deploys Apache Kafka 4.x in KRaft mode for OpenNMS IPC.

> **Not for production.** Use a dedicated Kafka operator or cluster role for real deployments.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

## Variables

See [`defaults/main.yml`](defaults/main.yml).

## JDK

The role installs JDK 21 and sets `JAVA_HOME` to it in the Kafka unit.
Kafka runs on JDK 21 also on a host where Core installs JDK 25 and a bare `java` resolves to JDK 25.

## Disk budget

The role caps Kafka's data at a share of the filesystem that holds the first `log.dirs` entry.
Kafka has no setting for that, so the role sets `log.retention.bytes` and `log.segment.bytes` from the filesystem size in the mount facts.
The play needs gathered facts that include mounts.

| Variable | Default | Meaning |
|---|---|---|
| `kafka_disk_max_percent` | `80` | Share of the filesystem Kafka's data may fill. `0` turns the budget off. |
| `kafka_expected_partitions` | `16` | Delete-policy partitions the budget is split across. |

Each partition gets an equal share: `share = size × kafka_disk_max_percent / 100 / kafka_expected_partitions`.
`log.segment.bytes` is a quarter of the share, kept between 16 MiB and 1 GiB.
`log.retention.bytes` is the share minus one segment, because Kafka keeps the active segment beyond the retention limit.

On a 48 GiB disk each partition gets about 2.4 GB: 644245094-byte segments and 1932735283-byte retention.

Kafka deletes the oldest messages at the cap, whether a consumer read them or not.
`log.retention.hours` still applies, and Kafka deletes at whichever limit it reaches first.
The cap holds only while the broker has at most `kafka_expected_partitions` delete-policy partitions.
Compacted topics such as `__consumer_offsets` fall outside it.

The computed keys override `log.segment.bytes` and `log.retention.bytes` in `kafka_server_properties`.
To keep your own values, turn the budget off:

```yaml
kafka_disk_max_percent: 0
```

The role stops before configuring Kafka when mount facts are missing, when no mount fact with a size covers the log dir, or when the disk is too small for a positive retention.

## Base64 intrinsics

Off by default.
The role sets `KAFKA_OPTS=-XX:-UseBASE64Intrinsics` in the systemd unit.
That is the workaround for CVE-2026-114938, a heap overflow in HotSpot's AVX-512 Base64 decoder on x86-64.
The option is harmless on ARM64 and on CPUs without AVX-512 VBMI.
Once the host runs a fixed JDK (17.0.21.1, 21.0.13.1, 25.0.5.1 or newer), turn the intrinsics back on:

```yaml
kafka_base64_intrinsics: true
```

Changing the value restarts Kafka.

## Example

```yaml
- hosts: kafka
  roles:
    - indigo423.opennms.stub_kafka
```

## License

GPL-3.0-or-later
