# Changelog

All notable changes to the `indigo423.opennms` collection are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Each entry below is a short index; the corresponding GitHub release contains the full notes including the Component Versions table and upgrade instructions.

## [Unreleased]

## [0.23.0] - 2026-12-24

### Fixed
- A `--skip-tags` filter that skips the JDK install on a Minion or Sentinel host also skips the JDK lookup. `--skip-tags minion`, `--skip-tags sentinel` and `--skip-tags java` stopped at the lookup on a host without a JDK. The lookup now carries the tags of the task that reads it.

### Changed
- `--tags opennms` selects every task of `opennms_core`, `opennms_minion` and `opennms_sentinel`, so it brings up all three components on a fresh host. It selected about half of Core's tasks and never started the service. A run with `--tags opennms` now also covers the clock check, the JDK, the firewall and the service start, and `--skip-tags opennms` skips these roles completely. `make check-tags` fails when `opennms` does not reach a task of a component role.
- `stub_pgsql` and `stub_kafka` no longer carry the tag `opennms`. It sat on a part of their tasks, so `--tags opennms` installed PostgreSQL and stopped in the Kafka play on a fresh host. `--tags opennms` now selects the three components only. Use `--tags postgresql` and `--tags kafka` for the two stub roles, also with `hzn-core-db-deployment.yml`, where `--tags opennms` no longer installs PostgreSQL.

## [0.22.0] - 2026-12-24

### Fixed
- `pyroscope_agent_sha256` is the digest of agent 2.10.0. The version bump had kept the digest of 2.9.2, so every run that installed the agent stopped at the checksum. `make check-urls` now downloads each file with a pinned `<name>_sha256` and compares the digest, so such a bump fails in CI. (#351)
- `--tags core`, `--tags minion` and `--tags sentinel` each select every task of their role. On a fresh host they skipped the JDK, the package repository, the ICMP setup and the clock check, and Core also its database and web setup, so the run failed with a package that could not be found. `make check-tags` now fails when a task of a component role is not reached by its tag. (#353)
- On EL 10 a Minion or Sentinel installed from the package gets its `PYROSCOPE_*` settings. The RPM's unit reads `<home>/etc/<component>`, which did not exist, so the agent loaded without them. `opennms_minion` and `opennms_sentinel` now link that path to `/etc/sysconfig/<component>` on EL 10 and on a tarball host, and `opennms_tarball` no longer makes the link itself. The first run on an EL 10 package host restarts Minion and Sentinel once. From then on systemd also parses any line written by hand into `/etc/sysconfig/<component>`, which until now only the start script's shell read. (#352)
- A tag filter that writes the `-javaagent` option also installs the jar. The includes of `prom_jmx_exporter` and `pyroscope_agent` in `opennms_core`, `opennms_minion` and `opennms_sentinel` had `apply:` under `vars:`, where it applies no tag. `--tags configuration`, `--tags opennms`, `--tags openjdk` and `--tags heap` on Core, and on Minion and Sentinel the other agent's tag wrote the option and skipped the jar install. `make check-tags` now refuses an `apply` under `vars`. (#355)

### Changed
- On EL 10 `opennms_core` installs `jrrd2` in a task of its own, as on Debian and Ubuntu. An inventory that overrides `opennms_rpm_pkgs` without `jrrd2` now gets it anyway.

### Added
- `opennms_core`, `opennms_minion` and `opennms_sentinel` install from a build tarball when `opennms_core_tarball_url`, `opennms_minion_tarball_url` or `opennms_sentinel_tarball_url` is set, to test a branch build. It needs a fresh host, is not for production, and is described under "Testing a branch build" in the README. The new role `opennms_tarball` does the install. It was run on Debian 13 and Rocky Linux 10 with a `38.0.0-SNAPSHOT` build of develop. (#350)
- `make check-tarball` runs the refusals of `opennms_tarball`, also under tag filters, and the unpack and start script on scratch folders. (#350)

## [0.21.0] - 2026-12-23

### Breaking Changes
- `opennms_minion` always writes `etc/custom.system.properties` and owns all of it. It used to leave the file alone while `opennms_minion_customer_system_properties` was unset, so a property written there by hand is removed on the next run: move it into the variable first. The previous file is kept next to it as a timestamped backup, and so is every later version of it. A Minion restarts once on that run unless its file already held exactly these properties in this order (#346).

### Changed
- `opennms_minion` escapes a backslash and a line break in a value of `opennms_minion_customer_system_properties` for the Java properties format. A value that was escaped by hand in the inventory is now escaped twice: write it as the Minion should read it. A key set to null is left out of the file (#346).
- Pyroscope Java agent 2.10.0 and VictoriaMetrics 1.159.0 (#344, #345).

### Fixed
- `opennms_minion` tells the Minion where `jicmp` and `jicmp6` are. On Debian and Ubuntu the Minion could not load jicmp, logged `no jicmp in java.library.path` and fell back to the JNA pinger, until the inventory set `opennms.library.jicmp` and `opennms.library.jicmp6` by hand. Measured on Ubuntu 26.04: the Minion now selects `Jni6Pinger`. EL 10 `x86_64` selected it before, because `/usr/lib64` is on the JVM's library path. The role now writes both to `etc/custom.system.properties` on every platform: `/usr/lib/jni` on Debian and Ubuntu, `/usr/lib64` on EL 10 `x86_64` and `/usr/lib` on EL 10 `aarch64`. An inventory that carries the two keys in `opennms_minion_customer_system_properties` can drop them, and a key set there still wins (#346).

## [0.20.0] - 2026-12-18

### Breaking Changes
- `opennms_core` uses the Prometheus remote-write plugin that Horizon ships and downloads none. `opennms_remotewrite_version`, `opennms_remotewrite_kar_url` and `opennms_remotewrite_feature` are removed, and an inventory that still sets one is refused before the role changes anything. The next run on a Core that has the plugin KAR from an earlier version stops Core, deletes the KAR and the Karaf cache (`data/cache`, `data/kar`), and starts Core again, unless `skip_startup` is true. A feature installed by hand in the Karaf shell without a boot file in `etc/featuresBoot.d` is lost (#341).
- `opennms_remotewrite.enabled: false` switches the plugin off. It used to leave the plugin running on a Core where the role had enabled it before. A Core that is off in the inventory but still writes to the remote backend moves to the strategy in `opennms_properties_timeseries` on its next run, RRD by default. Its graphs start empty, and the old data stays in the backend. To keep the remote backend, set `enabled: true` (#341).

### Changed
- `_ansible.timeseries.properties` is the only file in which `opennms_core` sets `org.opennms.timeseries.strategy`, and `_ansible.remotewrite.properties` is removed from the host. The role sets `integration` when the plugin is enabled, unless `opennms_properties_timeseries` sets a strategy (#341).
- `opennms_core` drops the defaults `iplike_version` and `iplike_pkg_version`. No task read them (#341).

## [0.19.0] - 2026-12-13

### Breaking Changes
- `opennms_sentinel` serves Karaf's HTTP on its own port, `opennms_sentinel_http_port` (default `8381`), in place of the package default `8181`. Minion and Sentinel packages both use `8181`, so on a host that runs both, whichever started first took the port, and the Minion readiness probe could reach Sentinel and fail the run. Sentinel moves on its next run and restarts once. Anything that reaches Sentinel's REST API or health check on `8181`, such as a monitor or a firewall rule, must move to `8381`, or set `opennms_sentinel_http_port: 8181` on a host without Minion. Minion keeps `8181`. On a host where Sentinel already holds `8181`, the Minion play runs before the Sentinel play and stops before its probe: stop Sentinel and restart Minion (`systemctl stop sentinel && systemctl restart minion`) before the first run (#322).
- `stub_elasticsearch` takes its package source from one base URL, `es_repo_base_url` (default `https://artifacts.elastic.co/packages`), and appends `<major>.x/apt` or `<major>.x/yum` for the major it installs. `es_repo_url` and `es_yum_repo_url` are removed, and an inventory that still sets either is refused before anything changes. A mirror with Elastic's layout now serves the 8.19 step too, so a node behind a mirror no longer needs 8.19 installed by hand. A mirror with another layout cannot be used. A node below 8.19 headed for 9 or later needs the `8.x` tree below the base; without it the run stops at the 8.19 step, after the role has rewritten the package source (#313).
- `stub_elasticsearch` installs Elasticsearch 9.6.0 without the OpenNMS drift plugin, and removes the plugin from hosts that have it. Horizon 37 computes flow sums with a Painless script. A single node on 8.x older than 8.19 is taken through the latest 8.19 in the same run, as Elasticsearch requires. A node on 7.x is refused before anything changes; the role README gives the manual steps. The package source is now one file, `/etc/apt/sources.list.d/elasticsearch.list`, and the file earlier versions wrote is removed (#315).
- `stub_pgsql` and `opennms_core` default to PostgreSQL 19 (`pg_version: 19`), and `stub_pgsql` installs no C `iplike`. Horizon 37 translates IPLIKE filters to `inet` predicates, and its installer creates a PL/pgSQL `iplike` where a query still calls the function. OpenNMS publishes no `iplike-pgsql19`. Horizon 37 documents PostgreSQL 14 to 18. The role never upgrades a cluster: a host that holds PostgreSQL clusters but none of `pg_version` is refused before anything changes. To keep PostgreSQL 18, set `pg_version: 18` for the database and Core hosts. To move to 19, follow the measured procedure in the `stub_pgsql` README. A host that keeps 18 keeps its `iplike-pgsql18` package and C function (#317).
- The roles that carry the platform check refuse Debian older than 13 at the start of a run, before anything is installed. That covers every play of `opennms-playbook.yml`, because `common` runs first, and so also hosts that need no JDK, such as a database or Grafana host on Debian 12. The floor covers Debian itself. A derivative that reports its own name, such as Devuan or LMDE, is not checked against it, also when it is built on Debian 12. Debian testing and unstable report no version number and are accepted. Ubuntu and EL 10 are unaffected. `make check-platform` covers the check (#292).
- `opennms_core`, `opennms_minion` and `opennms_sentinel` refuse an `opennms_version` below 37.0.0 before they install anything. They install JDK 25, and Horizon 36 starts on JDK 21 only. For Horizon 36 stay on collection v0.18.0 (#291).
- A host that takes `opennms_version` from the role default moves to Horizon 37.0.0 and JDK 25 on its next run. **That run does not complete the upgrade.** Measured on Debian 13 from 36.0.6: the Core packages move to 37.0.0, then the run fails at the Core service start and does not reach Minion and Sentinel on the same host. Minion and Sentinel on other hosts are upgraded by the same run, which was not measured. Use `--limit` to upgrade Core first. The package upgrade leaves `.dpkg-dist` files in `/opt/opennms/etc` that the start script refuses to run with, and the role skips `install -dis` on a configured host. Resolve the `.dpkg-dist` files, run `install -dis`, start `opennms` and run the playbook again. The `opennms_core` README has the measured steps. EL 10 was not measured. To stay on 36.0.6, pin collection v0.18.0 (#291).
- `openjdk` installs the Eclipse Temurin JDK from the Adoptium repository in place of the distro OpenJDK, and removes the distro OpenJDK of the same version. On Rocky Linux 10.3 the distro ranks its system JDK 21 above JDK 25, so a bare `java`, Minion and Sentinel would have run on JDK 21. The Temurin packages rank by version on every distribution. **The removal also removes every package that requires that distro OpenJDK package by name**, for example `openjdk-25-jre`, `default-jre-headless` or a tool installed with them. A host without internet access needs a mirror of `packages.adoptium.net/artifactory`, set in `openjdk_repo_url` and `openjdk_key_url` (#295).
- `opennms_core`, `opennms_minion` and `opennms_sentinel` size the JVM heap from host RAM, through the new role `opennms_jvm_heap` and its variable `opennms_jvm_heap_percent` (default `70`). Each component role includes it, so every playbook that runs one gets the same heap (#304). A percent that is not a whole number from 0 to 100 stops the run (#306). The heap is the smaller of 70% of RAM and RAM minus 2048 MB, split across the OpenNMS JVMs on the host, capped at 31744 MB, with `-Xms` equal to `-Xmx`. On the next run Core moves from the stock 4096 MB, and Minion and Sentinel from 25% of RAM, to that value. Each service restarts once. A `JAVA_MIN_MEM` or `JAVA_MAX_MEM` written by hand in the Minion or Sentinel sysconfig file is overridden. A host whose heap would be below 2048 MB for Core or 1024 MB for Minion and Sentinel now fails the run. The default assumes the JVM is the only process on the host and Core stores time series in VictoriaMetrics, Mimir or Cortex. Set 40 to 50 for Core with RRD files, or `0` to keep the Horizon defaults. A heap key in `opennms_jvm_conf` turns the sizing off for Core (#299).

### Changed
- `opennms_minion` checks which service listens on `8181` before its readiness probe. When it is not Minion, the run stops at once with the name of that service and the commands that free the port. It used to retry the probe until it gave up with an HTTP error from the other service (#334).
- One internal role, `repository_key`, now verifies the signing key of every package source: OpenNMS, PostgreSQL, Elasticsearch and Adoptium. The four roles carried their own copies of the same check. Only the primary key's fingerprint is accepted, the key is checked in a private directory before it reaches a trusted path, and `gnupg` is installed first, as before. New: a key file that holds more than one primary key is refused. Before, only the first key was checked and the keyring carried all of them. Each vendor key the collection uses holds one. Each role still decides under which tags the check runs (#303).
- `stub_pgsql` no longer adds the OpenNMS package source and key to a database host. It needed them only for the C `iplike` package, which it stopped installing with PostgreSQL 19. It installs `gnupg` itself for its own key check. Hosts deployed earlier keep the source; the `stub_pgsql` README gives the commands to remove it (#318).
- OpenNMS Horizon 36.0.6 to 37.0.0 in `opennms_core`, `opennms_minion`, `opennms_sentinel` and the repository fallback. A clean deploy was run on Debian 13, Ubuntu 24.04 and Rocky Linux 10.3 (#291).
- Core, Minion and Sentinel install JDK 25. `stub_kafka` still installs JDK 21, and both JDKs stay installed on a host that runs Kafka and Core together. Kafka runs on JDK 21 through `JAVA_HOME` in its unit. The `java` alternative is in auto mode and names the highest JDK, so a bare `java` resolves to JDK 25. A host deployed before this change converts in one run, and Kafka, Core, Minion and Sentinel each restart once onto their Temurin JDK. `opennms_core` restarts Core when `runjava -s` writes another JDK into `java.conf` (#291, #295).
- The 37.0.0 floor replaces Core's check for `scvcli set --from-stdin` (36.0.2), which it covers (#291).

### Added
- `make check-sentinel-http-port` runs the Sentinel Karaf HTTP port task on scratch files, including a check-mode run on a missing file (#322, #334).
- `stub_elasticsearch` upgrades a cluster on 8.x older than 8.19 to 9 in one run, as a full-cluster restart. Every member below 8.19 installs the latest 8.19 and restarts, every member waits until the whole cluster runs 8.19 and its health is yellow, then every member installs `es_version` and restarts, and the role waits for health again. The cluster serves no requests while it restarts, so the flow store is down twice for the length of a restart. A run interrupted after the 8.19 install continues where it stopped. The role refuses the step, before anything changes, when the run does not reach every member while a member runs 8.x, for example under `--limit`, and when `xpack.security.enabled` is on or unset. A member on 7.x is refused by name (#312).
- `make check-pgsql-cluster-version` runs the cluster-version check of `stub_pgsql` on fake cluster lists (#317).
- `make check-jvm-heap` runs the heap rule on fake RAM facts and the Minion and Sentinel heap block on scratch files (#299).
- `--tags heap` applies a changed heap to Core too. It re-renders `opennms.conf`, as it rewrites the heap block of Minion and Sentinel (#305).
- `make check-es-upgrade-path` runs the upgrade-path check of `stub_elasticsearch` on fake installed versions, cluster sizes and repository overrides (#315).
- `make check-horizon-version-floor` runs the version check of the three roles on both sides of the floor (#291).

### Fixed
- The RPM key import of `repository_key` waits up to 5 minutes while another rpm transaction holds the lock. It failed at once with `can't create transaction lock` when the playbook ran on a fresh EL host whose first-boot package upgrade still held it, while the `dnf` tasks before it waited. Any other import failure still stops the run on the first try (#326).
- `stub_pgsql` sets the `postgres_user` password with `postgresql_user` and changes it only when it differs. It ran a raw `ALTER USER` on every run, which reported a change each time and broke on a password with a single quote (#328).
- `opennms_core` stops before `install -dis` and the service start when the package upgrade left configuration files unmerged (`.dpkg-dist`, `.rpmnew`, `.rpmsave` under `etc` or `jetty-webapps`, as `bin/opennms` checks them), and lists each one with the steps to finish. It used to go on to the service start, which OpenNMS refuses while such a file exists, and fail there with a generic systemd error. The check runs under every tag filter, and on every run: a host that keeps such a file on purpose stops there until the file is gone (#294).
- `opennms_core` writes the PostgreSQL version ceiling, `pg_version` plus one, into `ADDITIONAL_MANAGER_OPTIONS` in `opennms.conf`. The installer reads `opennms.conf` after its environment, so the ceiling the role passed as an environment variable never reached it, and a `pg_version` above Horizon's own ceiling failed at `install -dis`. The unused `opennms.properties.d/_ansible.postgres.properties` is removed. `opennms.conf` changes on every Core, so each restarts once on its next run (#311).
- `stub_elasticsearch` restarts Elasticsearch when the package changes. A changed `es_version` used to upgrade the package and leave the old version running until something else restarted it (#315).
- Debian 12 (bookworm) is no longer listed as a platform in the role metadata. It ships neither `openjdk-21-jdk-headless` nor `openjdk-25-jdk-headless`, so Kafka, Core, Minion and Sentinel cannot be installed there (#292).
- `stub_pgsql` gives the PGDG repository dnf priority 10 on EL 10. Rocky Linux 10.3 ships `postgresql18-server` in AppStream, dnf preferred it over the PGDG package, and the cluster init failed because that build has no `/usr/pgsql-18` tree. A host that already has the AppStream packages needs `dnf -y remove postgresql18 postgresql18-server postgresql18-private-libs` before the next run. Run the role on an existing EL 10 database host before the next `dnf upgrade`. Without the priority dnf offers the AppStream build as an upgrade over the installed PGDG one (#293).

## [0.18.0] - 2026-12-06

### Added
- `stub_kafka` caps Kafka's data at `kafka_disk_max_percent` (80) of the filesystem that holds `log.dirs`. It sets `log.retention.bytes` and `log.segment.bytes` from the filesystem size, split across `kafka_expected_partitions` (16) delete-policy partitions. The role stops before configuring Kafka when mount facts are missing, when no sized mount fact covers the log dir, or when the disk is too small. Without the cap a lab broker filled its disk with unconsumed topic data and stopped (#286).
- `make check-kafka-disk-budget` runs that guard on fake mount facts (#286).

### Changed
- Every broker's `log.segment.bytes` and `log.retention.bytes` change on the first run after the upgrade, and Kafka restarts once. The computed values override the ones in `kafka_server_properties`. Set `kafka_disk_max_percent: 0` to keep your own (#286).
- `stub_kafka` needs gathered mount facts. A play with `gather_facts: false`, or a host whose mount facts do not cover the log dir (a ZFS or overlay root), now fails until it gathers facts or sets `kafka_disk_max_percent: 0` (#286).

## [0.17.2] - 2026-12-04

### Changed
- Grafana Mimir 3.2.7, through `indigo423.grafana` 7.6.0 (#284). Run `make deps`.

### Fixed
- `opennms_core` sets `org.opennms.web.graphs.engine` to `backshift` by default, in place of `rrdtool`. With the remote-write plugin enabled the rrdtool engine found no `.rrd` files and every performance graph showed a broken image. Backshift renders graphs from RRD files and from the integration layer alike. To keep rrdtool, set `opennms_properties_timeseries` in inventory (#282). Every Core restarts once on the first run after the upgrade.

## [0.17.1] - 2026-12-04

### Fixed
- `opennms_sentinel` sets the `opennms.home` system property in `etc/custom.system.properties`. It creates the file on a fresh install, where the package ships none, and leaves every other line of an existing file alone. Without it a Sentinel with `opennms_elastic_flows` set reported active and persisted no flows: the Elasticsearch persistence and every flow adapter failed with a `NullPointerException` (#279). Every Sentinel gets the file on the first run after the upgrade and restarts once.

## [0.17.0] - 2026-12-03

### Added
- `opennms_sentinel` writes the telemetry adapter configs for flows from `opennms_sentinel_telemetry_adapters` when `opennms_elastic_flows` is set. Without them a Sentinel consumed no flow messages (#277).
- `make check-flow-adapters` checks the Core flow adapter switch and the Sentinel adapter cleanup against scratch directories (#277).
- `opennms_core_flow_adapters_enabled` switches the Telemetryd adapters on the flow queues off, for a Core whose flows a Sentinel persists. `false` also stops the sFlow host metrics of `SFlow-Telemetry`, which the Sentinel default does not take over (#277).

### Changed
- A Sentinel with `opennms_elastic_flows` set: the role now owns `etc/org.opennms.features.telemetry.adapters-{netflow5,netflow9,ipfix,sflow}.cfg` and overwrites them. Move hand-made settings in those files into `opennms_sentinel_telemetry_adapters` before upgrading. Adapter files under other aliases are not touched (#277).

## [0.16.3] - 2026-12-01

### Changed
- OpenNMS Horizon 36.0.6 (#271).
- Grafana 13.3.2 (#272).
- Grafana Pyroscope server 2.4.4 (#270).
- `community.crypto` 3.6.0, `community.general` 13.5.2, `community.postgresql` 5.1.3 (#273). Run `make deps`.

## [0.16.2] - 2026-11-18

### Changed
- Grafana 13.3.1 (#267).
- `community.postgresql` 5.1.2 (#266). Run `make deps`.

### Security
- `opennms_core`, `opennms_minion`, `opennms_sentinel`, `stub_kafka`: the JVMs start with `-XX:-UseBASE64Intrinsics`, the workaround for CVE-2026-114938 (Java4Shell) on x86-64 hosts with AVX-512 VBMI. Core gets it in front of `ADDITIONAL_MANAGER_OPTIONS`, Minion and Sentinel in `EXTRA_JAVA_OPTS`, Kafka through `KAFKA_OPTS` in its unit. The next run restarts each service once. On a Minion or Sentinel the `java-agents` block now exists even with no agent enabled. It replaces an `EXTRA_JAVA_OPTS` you set in the sysconfig file yourself, so move those flags to `JAVA_OPTS`. Set `opennms_<component>_base64_intrinsics: true` or `kafka_base64_intrinsics: true` on a fixed JDK (17.0.21.1, 21.0.13.1, 25.0.5.1 or newer). A Kafka unit change now restarts Kafka.

## [0.16.1] - 2026-11-11

### Changed
- Grafana Pyroscope server 2.4.3 (#264).
- Grafana Mimir 3.2.4, through `indigo423.grafana` 7.5.0. `community.crypto` 3.5.1, `community.general` 13.5.1, `community.postgresql` 5.1.1 (#263). Run `make deps`.

## [0.16.0] - 2026-11-05

### Changed
- **BREAKING** `opennms_core`: the web UI is served over HTTPS on 8443 by default, with a generated self-signed certificate or one you supply through `opennms_tls_cert_path` and `opennms_tls_key_path`. Plaintext 8980 binds to `127.0.0.1` and the host firewall opens it only for a non-loopback `opennms_web_http_host`. An upgraded host loses its old 8980 rule unless `opennms_core_firewall_ports` lists it. `opennms_web_http_host: 0.0.0.0` restores the old reachability, and `opennms_web_https_enabled: false` turns HTTPS off. `opennms_properties_webapp` defaults to `{}`. The run fails when it holds `opennms.web.base-url`, `org.opennms.netmgt.jetty.host`, `org.opennms.netmgt.jetty.port` or any `org.opennms.netmgt.jetty.https-*` key, and the message names the new variable. It also fails when `etc/jetty.xml` has changes the role did not make and the role would replace it. Any keystore or `jetty.xml` change restarts OpenNMS.
- `community.crypto` is a new collection dependency. Run `make deps`.

## [0.15.0] - 2026-11-03

### Added
- `opennms_core`, `opennms_minion`, `opennms_sentinel`: the JMX Prometheus exporter is loaded by one port variable per role, `opennms_<component>_jmx_exporter_port`. `0`, the default, leaves it off and downloads nothing. A port installs the pinned exporter in the component's `agent/` directory and loads it into the JVM: Core appends it to `ADDITIONAL_MANAGER_OPTIONS` in `opennms.conf` after the operator's options, Minion and Sentinel write it into `EXTRA_JAVA_OPTS`. Core and Minion open the port as TCP in their default firewall list (closes #258).
- `prom_jmx_exporter`: new role holding the exporter's version, checksum and config, which moved from `opennms_core` under the same names. Like `pyroscope_agent`, it does no JVM wiring.

### Changed
- `opennms_minion`, `opennms_sentinel`: `EXTRA_JAVA_OPTS` moved out of the `pyroscope` block into a new `java-agents` block that lists every enabled agent on one line, because systemd keeps only the last assignment. The `pyroscope` block holds only the `PYROSCOPE_*` keys.
- **Breaking** `opennms_core`: the exporter is no longer installed unless `opennms_core_jmx_exporter_port` is set. A `-javaagent` for it in `opennms_jvm_conf.ADDITIONAL_MANAGER_OPTIONS` fails the run and names the new variable.
- Grafana 13.3.0, VictoriaMetrics 1.155.0, Grafana Pyroscope server 2.4.2.

### Removed
- **Breaking** `prom_jmx_exporter_owner`, `prom_jmx_exporter_group`, `prom_jmx_exporter_home`. The jar and config are root-owned in each component's `agent/` directory; setting any of the three fails the run. `/opt/prom-jmx-exporter` is no longer read.

### Fixed
- `opennms_minion`, `opennms_sentinel`: a tag filter such as `--tags configuration` could write the Pyroscope `-javaagent` option without installing the jar. The agent installs now run under every tag of the task that loads them.

## [0.14.1] - 2026-10-29

### Added
- `make check-tags`, part of `make verify` and the CI quality gates, fails when a tag filter can select a task without what it depends on: a value registered under narrower tags (#241), or the tasks inside an include whose tags miss theirs (#175, #186) (closes #250).
- `opennms_core`: the firewall ports come from the new `opennms_core_firewall_ports` (default: the web port, `10162/udp`, `9999/udp`) instead of literals. The web port, in that default and in the readiness wait, follows `org.opennms.netmgt.jetty.port` in `opennms_properties_webapp`, so moving Jetty no longer leaves the rule on 8980 or fails the run at the wait. When `org.opennms.netmgt.jetty.https-port` is set, the default list opens it too. Entries are checked for the `port/proto` form, port bounds and range order before `opennms_core` installs anything (closes #249).

### Fixed
- `opennms_icmp`, `stub_pgsql`, `stub_kafka`, `opennms_core`, `opennms_minion`: `--tags repository` did not reach the OpenNMS repository role through `opennms_icmp` and `stub_pgsql`, and `--tags java` did not reach `openjdk` through `stub_kafka`, because their `include_role` tasks lacked those tags. Found by the new `make check-tags`.
- `opennms_minion`: a port range in `opennms_minion_firewall_ports` (`start-end/proto`) passed the check but reached UFW as `start-end`, which UFW rejects. It is written as `start:end` now, and entries are checked for port bounds and range order.

## [0.14.0] - 2026-10-29

### Added
- `opennms_minion`: manages its host firewall like `opennms_core`. It adds UFW rules on Debian and Ubuntu when UFW is installed, and firewalld rules on EL 10 when firewalld is running, for the ports in the new `opennms_minion_firewall_ports` (default `1162/udp`, `1514/udp`, `9999/udp`). `tasks/50-firewall.yml` had never been included, and it named Core's ports 10162 and 10514 instead of Minion's. Behaviour change: a Minion host with UFW installed or firewalld running gets these allow rules on its next run (closes #243).
- EL 10 support: every role in `opennms-playbook.yml` runs on CentOS Stream 10, Rocky Linux 10 and AlmaLinux 10 as well as Debian and Ubuntu. Roles dispatch on `os_family` and refuse other RedHat-family majors before installing anything. `opennms_repositories` writes a per-major yum repo from `opennms_version`, with the same fingerprint check and `repo_gpgcheck=1`. The OpenNMS roles pin with DNF versionlock, one block per role; Core locks the new `opennms_core_rpm_pinned_packages` because its RPMs are split differently. Core opens its ports with firewalld when it is running. `stub_pgsql` installs PostgreSQL from PGDG and leaves iplike to the OpenNMS installer's PL/pgSQL fallback, since OpenNMS publishes no `iplike-pgsql18` for EL 10. `ansible.posix` is a new dependency. Debian and Ubuntu output is unchanged (closes #55).

### Changed
- `stub_pyroscope`: the release package is unsigned, so the role now downloads it, verifies it against the release's `checksums.txt` (`pyroscope_checksums_url`) and installs the verified file. Before, apt installed the `.deb` from its URL unchecked. EL 10 installs the `.rpm` the same way.

### Fixed
- `stub_elasticsearch`: setting `es_jvm_options` failed the run with `'es_jvm' is undefined`. It is now a list of literal `jvm.options` lines, default `[]`, such as `["-Xms2g", "-Xmx2g"]`. `{}`, `null` and `''` still mean no options. A non-empty mapping, a string or an item that is not a single-line string fails the run before anything is installed; a non-empty dict never rendered, so no working inventory breaks. An empty list removes the options file (closes #244).
- `stub_kafka`: every rerun reported `Set ownership and permissions` as changed. It set mode `0755` recursively on the data directory while Kafka kept writing new files there, and made those files executable. The task is gone; the storage format hands the data directories to `kafka_user` once, when it runs (#50). New files keep the modes Kafka gives them; files on upgraded hosts keep `0755` until removed. The role now creates every directory in the effective `log.dirs`, creates `kafka_user` and `kafka_group` from their variables and runs the unit as `kafka_user`, and writes the format marker only after a successful format (closes #242).
- `opennms_core`, `opennms_minion`, `opennms_sentinel`: a tag-filtered run failed on an undefined variable when it selected a task whose input was registered by an untagged probe. `--tags opennms` failed on `initialized_schema`, `--tags core` on `java_conf`, `--tags opennms` on Debian on `ufw_binary_check`, and `--tags configuration` on the Minion and Sentinel JDK home. The five read-only probes are now tagged `always`, and the command probes run under `--check` too. `which ufw` no longer reports a change or an ignored failure, `java.conf` reports changed when `runjava -s` first writes it, and the Minion and Sentinel JDK lookup fails instead of writing `JAVA_HOME=/usr` when no JDK is installed (closes #241).

## [0.13.1] - 2026-10-28

### Changed
- Renovate: the Grafana pin in `inventory/group_vars/grafana/vars.yml` carries a `# renovate:` marker and the file is in the regex manager's patterns, so Grafana releases are proposed like the role versions (#238). The Python 3.15 hold from #218 matched a datasource Renovate never assigns and let #224 through; it now matches depName `python` and names its lift condition, ansible-core 2.22.0 or later in `requirements-dev.txt` (#237).

### Fixed
- `opennms_core`: the readiness wait returned once `login.jsp` answered, about 20 s before Manager had started every service on Horizon 36. The role now also runs `bin/opennms -v status` until it exits 0, which is the launcher's own check that every enabled service reports `running`. Same `opennms_startup_retries` and `opennms_startup_delay` budget (#236, closes #234).

## [0.13.0] - 2026-10-26

### Added
- `opennms_core`: `opennms_remotewrite` accepts the remote-write plugin 2.2.0 write settings: `async_writes`, `call_timeout_ms`, the `batch*` keys and the `external_tags*` keys. Each renders only when set, so existing inventories get a byte-identical file. An unknown key fails the run. Two render fixtures pin the default and the fully tuned output (#227, closes #220).

### Fixed
- `opennms_minion`, `opennms_sentinel`: the restart queued by the configuration tasks ran at the end of the play, after the role had started the service, so a fresh install started the JVM twice and the role finished while it restarted. Pending handlers now run before the start. `opennms_minion` also waits for its local health probe, tunable with `opennms_minion_startup_retries` (30) and `opennms_minion_startup_delay` (10 s). `opennms_sentinel` has no readiness wait yet: its package does not boot the health REST feature (#233, closes #230).
- `opennms_core`, `opennms_minion`, `opennms_sentinel`, `stub_kafka`: the `skip_*_startup` toggles compared against the string `"false"`, so a YAML boolean `false` skipped startup and Core's readiness wait while the role reported success. They are now read through `bool` and declared in each role's defaults. Core, Minion and Sentinel reject a non-boolean value at role entry, and `stub_kafka`'s restart handler now honours its toggle (#232, closes #229).
- `opennms_core`: the role waited for the web UI before running the `Restart opennms` handler its own configuration tasks had queued, so on a fresh install it reported success while Core was restarting for several minutes. Pending handlers now run before the readiness wait (#228, closes #223).
- `opennms_core`: the secure-vault `set` tasks passed the password as a positional argument, so a value starting with `-` was parsed as an option and the role failed behind `no_log`. The password now goes to `scvcli set --from-stdin` via stdin, which keeps every value - whatever it starts with - out of argv (#222, closes #221).
- `opennms_core`: `scvcli set --from-stdin` only exists from Horizon 36.0.2, so the role now fails early with a clear message when `opennms_version` is older (#226, closes #225).

## [0.12.2] - 2026-10-24

### Changed
- **OpenNMS Prometheus remote-write plugin 2.1.0 to 2.2.0** in `opennms_core`. Writes are synchronous by default from 2.2.0, so a rejected write now reaches OpenNMS instead of looking healthy; the role's config template exposes no `asyncWrites` knob yet (#216).
- **Apache Kafka 4.2.0 to 4.4.0** in `stub_kafka`. The pin now carries a `# renovate:` marker, so Renovate tracks it like the other role versions; 4.2.2, 4.3.x and 4.4.0 had shipped unnoticed (#213).
- **Grafana 13.2.1 to 13.2.4** in `inventory/group_vars/grafana/vars.yml`, matching the pin `indigo423.grafana` 7.4.1 carries (#212).
- **Prometheus JMX Exporter 1.6.0 to 1.7.0**, checksum updated (#217). **VictoriaMetrics 1.154.0 to 1.154.1** (#214).
- CI: setup-python 7.1.0 and zizmor-action 0.8.0. The runner interpreter stays on Python 3.14, held there by a Renovate rule, because ansible-core 2.21.5 fails to import on 3.15 (#218).

### Security
- **Grafana Pyroscope server 2.3.1 to 2.4.1** in `stub_pyroscope`. 2.4.1 is upstream's security release: it takes `kin-openapi` to 0.149.0, closing a set of high-severity validation-bypass and panic advisories (CVE-2026-100349 through CVE-2026-100354) in the server's OpenAPI request filtering, and rebuilds on Go 1.26.10 (#215).

## [0.12.1] - 2026-10-23

### Changed
- **OpenNMS Horizon 36.0.4 to 36.0.5** in `opennms_core`, `opennms_minion`, `opennms_sentinel` and the repository fallback; the three apt pin fixtures are re-recorded (#207).
- **Collection dependencies:** `community.postgresql` 5.0.0 to 5.1.0, which quotes every identifier it interpolates into SQL (#211); `indigo423.grafana` 7.4.0 to 7.4.1, whose Mimir pin moves from 3.2.1 to 3.2.2, inherited by `stub_mimir` (#211); `community.general` 13.4.0 to 13.5.0 (#206). VictoriaMetrics 1.152.0 to 1.154.0 in `stub_victoriametrics` (#204). Tooling: ansible-core 2.21.5 (#205), ansible-lint 26.10.1 (#208).
- `RELEASING.md` no longer tells a releaser to keep a Component Versions table in `CLAUDE.md`; that table left in #192 (#203).

### Fixed
- `opennms_core`: the Liquibase lock task passed `db:` to `community.postgresql.postgresql_query`, an alias community.postgresql 5.0.0 removed, so the role failed on 5.x with the error hidden by `no_log`. It now uses `login_db:`, which 4.x accepts too (#210, closes #209).

## [0.12.0] - 2026-09-28

### Changed
- **`stub_mimir` delegates the Mimir lifecycle to `indigo423.grafana.mimir`.** The collection already depended on that fork for Grafana, and the fork's `mimir` role does the same install, config render, restart and readiness wait this role carried its own copy of. What stays here is what the fork's generic role does not know: the systemd start-limit drop-in laid down before the package, the explicit address in every ring and the query-frontend, the cluster shape derived from `mimir_cluster_group`, multitenancy off, the OpenNMS limits, and the two assertions. The rendered `/etc/mimir/config.yml` carries every setting it did before, in the fork's section order, plus the paths and URLs the fork always writes. Needs `indigo423.grafana` 7.2.0, which added the top-level passthrough, the readiness knobs, the `target` line and the config file mode this wrapper uses; the file keeps its 0640 and Mimir keeps running `target: all`. The drop-in's ordering argument is unchanged and was re-verified across a package upgrade (#186).
- **Grafana Mimir 3.0.4 to 3.2.1**, inherited from the fork's pin. The collection no longer declares `mimir_version`; set it in inventory to pin a different one, the name is the same in both roles (#186).
- **`make check-render` covers `stub_mimir`** with a single-node and a cluster fixture as a pair. They pin the dicts the wrapper hands to the fork rather than the file the fork renders from them, since that file is the fork's contract and the fork's test. `make check-urls` no longer covers the Mimir package URL, which is now composed in the fork; the fork's own role tests verify it (#186).
- **Collection dependencies:** `community.postgresql` 4.2.0 to 5.0.0 (#200), `community.general` 13.3.0 to 13.4.0 (#195), `indigo423.grafana` 7.0.0 to 7.4.0 (#196, #199); the `galaxy.yml` floor is `>=7.2.0` (#186). VictoriaMetrics 1.151.0 to 1.152.0 (#197). Tooling: ansible-lint 26.9.0 (#194, #198).
- **The quality gates are defined once and the release runs them.** `quality-gates.yml` is a `workflow_call` with four jobs (`ansible-lint`, `download-urls`, `render-config`, `workflows`) that `ci.yml` runs on every pull request, push to main and weekly. The fourth job lints the workflows with actionlint and zizmor. The credential grep is now `make check-credentials`, part of `make verify`, and the Python pins live in `requirements-dev.txt` (#187). `galaxy-release.yml` calls the same gates and publishes nothing if one fails; the tarball gets SLSA build provenance before it reaches Galaxy and is attached to the GitHub release, verifiable with `gh attestation verify` (#189). The gate jobs run on Ubuntu 26.04 runners (#201).
- **Every source file carries an SPDX header** (`GPL-3.0-or-later`, holder Ronny Trommer); Jinja templates carry it in a `{# … #}` block that renders to nothing. `CLAUDE.md` is trimmed to what an agent cannot read from the tree (#192).
- **`SUPPORT.md` and `CODE_OF_CONDUCT.md` added; the README carries CI, release, Galaxy and license badges** and a capability list that matches the tree (#188).

### Removed
- **Breaking: `mimir_http_port`, `mimir_data_dir`, `mimir_arch` and `mimir_pkg_url` are gone from `stub_mimir`.** The first two are renamed to the fork's `mimir_http_listen_port` and `mimir_working_path`, same values. The architecture is derived from facts. A mirror sets the fork's `mimir_download_url_deb` directly. Setting any of the four fails the run naming the replacement, as #182 did for the pinning variables (#186).

### Security
- **CVE-2026-11332 (GHSA-w8p5-mx5w-cpqj), High, ansible-core below 2.20.7.** Argument injection in `ansible-galaxy role install` could run arbitrary code. Affects the tooling pin in `requirements-dev.txt` that CI and a contributor's shell run, not anything the roles deploy. Bumped to 2.20.7 (#190), since moved to 2.21.4 (#193).

## [0.11.0] - 2026-09-11

### Changed
- **The Grafana collection is now `indigo423.grafana` 7.0.0, a fork of `grafana.grafana`, replacing `grafana.grafana` 6.1.0.** The role name in `opennms-playbook.yml` changes from `grafana.grafana.grafana` to `indigo423.grafana.grafana`, and `galaxy.yml` declares the new dependency. Playbooks of your own that call `grafana.grafana.grafana` need the same rename. The fork pins every role to a version by default instead of installing the newest release at run time, and its plugin-install task runs `grafana-cli` from `/usr/share/grafana`, which is the homepath problem that kept `grafana_version` at 12.x. (#184).
- **Grafana 12.4.3 to 13.2.1**, the newest version the Grafana APT repository serves. The 12.x pin existed only because of the plugin-install failure above. Exercised against a fresh Ubuntu 24.04 host: the collection installs `opennms-opennms-app` under 13.2.1 and Grafana reports the plugin enabled (#184).
- **`common` installs `python3-debian`.** The Grafana role adds its APT source with `deb822_repository` on Debian 12 and Ubuntu 24.04 or newer, and that module needs the package on the target. Nothing in the collection installed it, so the Grafana play failed on those releases before the first package was installed. This predates the collection switch; it was found while exercising it (#184).

## [0.10.0] - 2026-09-10

### Added
- **The pinning variables are declared in `meta/argument_specs.yml`.** All three installing roles now declare their package list, `opennms_pin_origin` and `opennms_unattended_upgrade_blacklist` with types and descriptions, so `ansible-doc -t role` shows the interface and a value of the wrong type fails before any task runs. `opennms_minion` gains its first `argument_specs.yml`. Note that validation rejects an unconvertible value but does not write coerced values back into play scope, so `| bool` is still load-bearing in the tasks (#170).
- **The preferences file and the unattended blacklist are covered by `make check-render`.** Three fixtures, one per installing role, recording both files. They exist as a set: the point is that the roles render different content from the same templates, so covering one would pass while the values reaching the other two were wrong (#170).
- **`stub_pyroscope` deploys a Grafana Pyroscope server to receive the profiles.** The collection configured Core, Minion and Sentinel to push continuous profiles and could not deploy anything to push them to. In scope by the collection's own rule, since OpenNMS has a wire to it, and a stub by the same standard as the others: local disk, no object store, no retention, no auth. Three things needed thought rather than copying — the managed config writes only the settings the role owns rather than the 28 KB of commented defaults the package ships, the data location is the unit's `WorkingDirectory` because v2 resolves five paths relative to it, and the role waits on `/ready` because Pyroscope serves nothing for about 90 seconds of a cold start while its components report ready in series (#177).
- **A pinned Pyroscope Java agent for all three components.** The collection shipped no agent of its own: Core got one from its package, but Horizon 36 builds against 0.13.1, and Minion and Sentinel got none at all. A `pyroscope_agent` role now installs a checksummed pyroscope-java 2.9.2 jar, and each component role wires it in — Core over the packaged jar at the path `bin/opennms` hardcodes, Minion and Sentinel through `EXTRA_JAVA_OPTS` rather than `JAVA_OPTS`, which is the knob the pristine file documents for heap. Core's install is unconditional and inert until `PYROSCOPE_AGENT_ENABLED` is set; Minion and Sentinel have no launcher toggle, so a populated `opennms_minion_pyroscope` or `opennms_sentinel_pyroscope` dict is the toggle and an empty one downloads nothing (#173).

### Changed
- **Breaking: `opennms_pinned_packages` is now named per role.** Use `opennms_core_pinned_packages`, `opennms_minion_pinned_packages` or `opennms_sentinel_pinned_packages`. All three roles held a different list under one name, so a single `group_vars` entry replaced every role's list: a Minion host then pinned Core's four packages, none of which it installs, while `opennms-minion` got no entry at all and sat unpinned at priority 500. Measured on a colocated host, where `apt-cache policy` reported `opennms-common` at 1001 and `opennms-minion` at 500. Setting the old name now fails the run with a message naming the replacement (#170).
- **Breaking: the two APT file paths are no longer settable from inventory.** `opennms_apt_preferences_file` and `opennms_unattended_blacklist_file` are gone from `defaults/`; each role derives its own from an `opennms_component` constant in `vars/`. Under one shared name, a single override pointed all three roles at one file and the last to run decided its contents, which is exactly the collision the per-role naming exists to prevent. Setting either now fails the run. A per-role path is the mechanism, not a preference, so there is no replacement variable (#170).
- **The per-role guarantee now holds for the variables, not only for the defaults.** #169 corrected the READMEs to say the guarantee applied to the defaults, which was accurate but described a shape that could still be broken from inventory. It cannot be now (#170).
- **A host carries one OpenNMS major, and the collection now says so.** When a second role in the same run asks for a different major, the run fails naming both roles and both majors, instead of the last role to run silently deciding the major for the whole host. The packaging does not prevent the mixed case — `opennms-minion` and `opennms-sentinel` depend on nothing from OpenNMS — but all three roles write one sources file, so the others' pins would stop matching anything fetchable. The check compares against a fact recorded during the run, so a deliberate major upgrade needs no exemption, and it is per host, so a distributed topology never triggers it (#170).
- **The APT source line is covered by `make check-render`.** It is written from a template rather than inline content so the harness can reach it, and two fixtures record it: one at a major the role's fallback does not name, which is the only kind that can detect this class of defect, and one with no caller version at all, which pins the fallback path (#170).
- **`make check-render` compares rendered configuration to recorded expectations.** Renders role templates against fixture inventories and asserts the output byte for byte, with no hosts, no services and no network. It exists for the class of defect `ansible-lint` cannot see, because the YAML is valid either way: two shipped in one afternoon — values written unquoted into a file that systemd parses *and* a shell sources, then a fix for that which emitted doubled backslashes. Five fixtures cover the escaping-sensitive `opennms.conf`, the Minion and Sentinel Pyroscope stanzas that both defects shipped in, the one existing inventory-derived address (three brokers, joined and sorted), and the single-node versus cluster shapes of `stub_kafka` as a pair, since either alone would pass while the shape logic was broken. Re-record an intended change with `make check-render-record`, which is a separate target so the new expectation appears in the diff. Runs in CI as the `render-config` check.
- **The Pyroscope environment stanza is rendered from a template file.** `opennms_minion` and `opennms_sentinel` previously built it inline in the `blockinfile` task, which put the escaping — the part that had already broken twice — somewhere no check could reach. The body now lives in each role's `templates/pyroscope-env.j2` and is applied with `lookup('template', ...)`. Rendered output is byte-identical, verified against the previous inline form before the roles were touched, so no deployed file changes and no variable moves.
- **`unattended-upgrades` no longer moves OpenNMS on a host that runs it.** The APT preferences file cannot express *prefer exactly this version, and if it is gone, do nothing*, so two of its tiers admitted a version an unattended host would move to with nobody watching: tier 1 matches any Debian revision of the configured release, so a reissued `-2` moved and restarted the service on a day nothing in the playbook changed, and tier 2 admitted a newer patch once the configured version left the repository. Both were measured moving. `opennms_core`, `opennms_minion` and `opennms_sentinel` now each write `/etc/apt/apt.conf.d/51-opennms-<role>-blacklist`, adding their pinned packages to `Unattended-Upgrade::Package-Blacklist` — a gate separate from candidate selection, so deliberate installs are untouched. **On an existing host running `unattended-upgrades`, a re-run stops movement that previously happened.** The cost is that an OpenNMS patch which is also a security fix will not land unattended; take it by changing `opennms_version` and re-running. Set `opennms_unattended_upgrade_blacklist: false` to opt out, which re-exposes both moves and does not affect the cross-major protection (#167).
- **Breaking: `opennms_jvm_conf` merges over the role's JVM defaults instead of replacing them.** `opennms_env` already merged over its defaults; this dict did not, two lines away in the same template, so tuning the heap silently dropped the profiling configuration and turning profiling on silently dropped anything else. The `group_vars` example needed a warning saying so, which is the wrong shape for a knob. Setting `PYROSCOPE_AGENT_ENABLED: 1` alone is now enough. **An inventory that set the dict in order to omit the three `PYROSCOPE_*` keys will see them rendered again**, at their inert defaults, and the duplicate-key guard now compares against the merged dict, so a `PYROSCOPE_*` default restated in `opennms_env` aborts the run naming the key. Scoped deliberately to this one dict; issue #4 covers the same wart elsewhere, where merging would change what a half-filled dict means (#176).
- **`inventory/opennms-stack.yml` is a genuinely distributed reference topology.** It declared eight host entries under four cosmetic names that all resolved to one address, and `inventory/group_vars/opennms_stack/vars.yml` shipped the values that would fix that commented out. Database, broker, Core and Minion now sit on distinct hosts with every endpoint and reachability value filled in, each derived value carrying the literal alternative commented beneath it. The colocated arrangement moves to `inventory/simple-stack.yml`, labelled a test rig with a note that a colocated Minion has no segment to isolate. Endpoints are declared in the inventory rather than derived in the roles, because past the POC case a service endpoint is a VIP, a pooler or a DNS name and not a host in the inventory; cluster shape stays derived from group membership, because there the group is the answer (#180).
- **OpenNMS Horizon 36.0.3 to 36.0.4.** Not a routine bump: the `opennms-36` dist serves one point release at a time, so 36.0.3 stopped having an installation candidate and a fresh deploy failed at the package install with `no available installation candidate`. Every package the roles install was verified at `36.0.4-1` against the repository index rather than inferred (#178).
- **VictoriaMetrics 1.150.0 to 1.151.0** in `stub_victoriametrics` (#172).

### Removed
- **Breaking: `opennms_repo_major` is gone.** The dist in `/etc/apt/sources.list.d/opennms.list` now derives from the caller's `opennms_version`, so the APT source and the version pin resolve from one fact and cannot name different majors. Set `opennms_version` — for the host or for the whole stack — and the repository follows. If you overrode `opennms_repo_major` to point at a mirror whose layout differs, use `opennms_repo_dist`, which is unchanged and has always been the documented variable for that. Lands in a MINOR bump under the `v0.x` rule in `RELEASING.md`, and belongs under `### Breaking Changes` in the release notes (#170).

### Fixed
- **The APT source will no longer be left at the previous major when the OpenNMS release moves.** `opennms_icmp` includes `opennms_repositories` on its own account, to install `jicmp` and `jicmp6`, and it passed no major — so it resolved a default that nothing kept current and rewrote the source *after* the calling role had written the right one. The last writer in every `opennms_core` and `opennms_minion` play was therefore the wrong one. It is invisible today only because that default happens to equal the shipped release's major, and the next major is where it stops being invisible: Renovate moves every `opennms_version` carrying a `# renovate:` annotation and left `opennms_repo_major` behind, so the version PR would have been green and the break would have arrived at the first deployment after the merge. Measured by pinning a major the default does not name: the source was written at the previous dist while the preferences file pinned the requested release, and the install then failed with `no available installation candidate` on a fresh host, or passed silently on a host that already carried the packages (#170).

- **The collection's task tags were unreachable.** Every tag defined only inside a dynamically included file was dead, because a dynamic include is entered only when the include task itself matches the tag filter and none of these includes carried tags. `--tags kafka`, `firewall`, `database`, `timeseries`, `java`, `icmp`, `repository`, `timesync` and nine others selected nothing at all — and exited 0, which is the bad part: a no-op that looks like a successful deployment. Each dynamic include now carries the union of the tags used inside what it pulls in, at every level, since a tagged include holding an untagged one is still a dead end. Inner tasks keep being filtered by their own tags, measured rather than assumed, so the union widens what can be reached and never what runs. The credentials-check includes are now tagged `always`, matching what their inner tasks already claimed, and a `firwall` typo on two Core tasks is corrected (#175).
- **`opennms_sentinel` pins `JAVA_HOME`,** as Minion already did. Both run upstream's `container.init`, which calls `find-java.sh 17.0 21.9999` and takes the *first* JDK in range, so a host carrying both 17 and 21 is a coin toss that can hand Karaf a JDK other than the one the `openjdk` role installed. The pin buys determinism. Minion's comment claiming the range rejects JDK 21 and aborts startup was measured false on 36.0.4 and is corrected, because left standing it tells the next reader the pin is load-bearing for startup and would justify tasks that are not needed (#174).

## [0.9.1] - 2026-08-26

A patch release of fixes, three of them for failures that only showed up on
particular inventories or at particular moments in a repository's lifecycle.
Nothing here requires user action. The pinning change alters what `apt upgrade`
does on an unchanged host, but only to restore a guarantee 0.9.0 stated and
could not keep.

### Changed
- **The OpenNMS package pin no longer expires, and its guarantee is now stated accurately.** 0.9.0 said `apt upgrade` no longer moves OpenNMS packages. That held only while the repository still carried the pinned version — and it serves one point release per dist, so the pin stopped matching on the next point release, after which the preferences file behaved exactly like no file at all, including permitting a jump to a different *major*. The pin is now written in three tiers: the configured release at 1001, the same major at 900, every other major at -1. So `apt upgrade` never moves OpenNMS across a major; it may move it to a newer patch of the same major once the configured release is withdrawn from the repository. `opennms_core`, `opennms_minion` and `opennms_sentinel` (#160).

### Fixed
- The version pin matched more releases than the one configured. `Pin: version <version>*` is an fnmatch glob over the whole version string, so `opennms_version: 36.0.1` also matched 36.0.10 through 36.0.19 — at priority 1001, which apt applies as a forced change. Now `<version>-*`, matching only Debian revisions of the configured release (#160).
- `stub_mimir`: intermittent deploy failures on clustered beds. The Mimir `.deb` starts `mimir.service` from its `postinst` against the effectively empty config it ships, and the unit declares `Restart=always` with no start-limit override, so systemd's default of five starts in ten seconds is exhausted in about two seconds and the unit is locked out before the role writes any configuration. Whether a deploy failed was a race against inventory size, and the symptom pointed at a configuration error in a configuration that was correct (#156, #159).
- `stub_mimir`: Mimir was left to guess the address it advertises to the ring on every clustered deployment outside the benchmark lab. Its lifecycler resolves its own address by looking for an interface with a private address and falling back to a literal `[eth0, en0]`; this role exists to take that guess away, but all six places it wrote an address were gated so that they applied almost nowhere (#158, #165).
- `opennms_repositories`: the role appended a new sources file per dist instead of owning one. With no explicit `filename:`, Ansible derived the name from the repo line, dist included, so changing `opennms_version` across a major left the previous dist's source file in place and enabled two majors at once (#157, #161).

### Documentation
- Corrected the pinning exclusion rationale in the three role READMEs. `jrrd2` and `iplike` are published only by `debian.opennms.org` and exist in no Debian suite, so the claim that excluding them preserves their security updates was true only of `rrdtool` (#160).
- The three role READMEs now state what `unattended-upgrades` does with the pin, measured rather than inferred. It never moves OpenNMS across a major. On a stock Ubuntu host the pin is not what protects you — the distribution's own origin allowlist is, and that ends when an operator widens it. Two within-major moves *are* permitted and happen with nobody watching: a newer patch once the configured version is withdrawn, and a new Debian revision of the configured version at any time. `Unattended-Upgrade::Package-Blacklist` stops both, and the READMEs give the entry (#163, #166).

## [0.9.0] - 2026-08-25

Repository keys, download URLs and now host clocks are verified before a
deployment proceeds. Two changes alter what an unchanged playbook does on an
unchanged host — `apt upgrade` no longer moves OpenNMS packages, and a host with
an unsynchronised clock now fails the run. Both are deliberate and both have an
escape hatch; see **Changed**.

### Added
- New `timesync` role, included by `opennms_core`, `opennms_minion` and `opennms_sentinel`: verifies the host clock is synchronised before a component is deployed. **A deployment against a host whose clock is not synchronised now fails where it previously proceeded** — set `timesync_required: false` to override. The check asserts `NTPSynchronized` rather than requiring an NTP client, so a VM synchronised by its hypervisor (`NTP=no`, `NTPSynchronized=yes`) passes correctly. Optional chrony installation via `timesync_install_chrony`, off by default so the role never displaces working synchronisation (#31).
- `opennms_minion`: per-module Kafka configuration via `opennms_minion_kafka_sink`, `_rpc` and `_twin`, each rendering its own Karaf PID file, so sink, rpc and twin can target different brokers. Empty by default — a deployment that does not opt in renders exactly as before. Each module dictionary must define `bootstrap.servers`: OpenNMS selects a whole config file rather than merging keys, so a module file without it is ignored entirely and the module silently falls back to the common configuration. The role fails rather than rendering one (#49).

### Changed
- **`apt upgrade` no longer moves OpenNMS packages.** `opennms_core`, `opennms_minion` and `opennms_sentinel` write an APT preferences file pinning the OpenNMS packages to `opennms_version`. To upgrade deliberately, change `opennms_version` and re-run — the pin is rewritten before installation, so the new version is permitted in the same run. `rrdtool`, `jrrd2` and `iplike` are not pinned (#38). *Corrected in 0.10.0: only `rrdtool` has a Debian security stream to preserve.*
- `opennms_repositories`: the APT source targets an explicit per-major dist (`opennms-36`) instead of the floating `stable` alias, derived from `opennms_version`. `stable` resolves to `opennms-36` today but has moved before, so a plain `apt upgrade` could have offered a major version jump once it follows `opennms-37`. Also silences apt's `Conflicting distribution` warning (#38).

### Fixed
- `opennms_core`: installing or reconfiguring the JMX Prometheus exporter now restarts OpenNMS. The agent is loaded at JVM start, so a new jar or changed config previously took effect only when someone restarted by hand. The commented `ADDITIONAL_MANAGER_OPTIONS` example that wires the agent in is also corrected — it used shell assignment syntax inside a YAML mapping, paths this role never writes to, and a version six releases stale, so copying it produced a JVM that failed to start (#57).

### Documentation
- Added `CONTRIBUTING.md` (DCO sign-off and the `Assisted-by` AI-assistance policy), `SECURITY.md` (private vulnerability reporting and scope), issue forms and a pull request template, and a License section in the README (#149).

## [0.8.0] - 2026-08-24

Repository signing keys are verified by fingerprint, and composed download URLs
are checked in CI. Two independent defects made v0.7.0 impossible to install on
a fresh host: the OpenNMS key pin no longer matched the bytes upstream serves,
and the JMX exporter URL was composed with a `v` prefix that upstream does not
use. Both are fixed, and the class of defect is closed off rather than patched
case by case.

### Security
- `opennms_repositories`, `stub_pgsql`, `stub_elasticsearch`: verify the repository signing key by **fingerprint** rather than by the key file's SHA-256. A fingerprint is the key's identity, so it survives re-exports and host migrations that change the file's bytes without changing the key; a file hash breaks on those and never establishes which key was trusted. Verification runs between the dearmor and the install, so a rejected key never reaches `/usr/share/keyrings/` (#141, #146).
- `stub_elasticsearch`: previously installed its key with `apt_key` straight from a URL, with no verification at all. This was the collection's last `apt_key` call, a module scheduled for removal in `ansible.builtin` 2.25 (#146).

### Added
- `*_key_fingerprints` in all three repository roles — a list, so a key rotation is an append rather than a swap. Pinned values are documented in each role's README with the evidence corroborating them (#141, #146).
- `make check-urls` and a `download-urls` CI workflow that render every `*_url` variable in role defaults and verify each resolves. `ansible-lint` validates YAML shape and cannot see a 404, which is how all of these shipped green. Runs on push, PR and weekly, since upstream can break the collection with no commit here (#145).
- `es_drift_plugin_url` in `stub_elasticsearch`, moved out of an inline task so the URL check covers it (#145).

### Fixed
- `opennms_core`: the JMX exporter URL added a `v` prefix for versions `>= 1.6.0`, but upstream tags every 1.x release bare, so the default 404'd and every fresh Core deploy failed. Upstream carries a stray `v1.6.0` git tag with no release attached, which is what the conditional was written from (#135, #143).
- `stub_victoriametrics`: Renovate wrote a `v`-prefixed tag into a variable the URL template already prefixed, composing `download/vv1.150.0/…`. The role had been uninstallable since 2026-08-14 (#143).
- `opennms_core`: `opennms_remotewrite_version` gained `extractVersion`, so the next Renovate bump cannot break its URL the same way (#143).
- All three repository roles: the private key working directory is now removed even when verification fails, instead of accumulating on every failed run (#147).

### Changed
- **`victoriametrics_version` now holds a bare version** (`1.150.0`, not `v1.150.0`); the URL template supplies the prefix. A `v`-prefixed override still resolves identically, because the value is normalised where it is consumed (#143).
- `opennms_key_sha256` and `pgsql_key_sha256` default to `null` and are omitted rather than shipping a pinned hash. The fingerprint check is the authoritative control; a shipped hash pin breaks on harmless re-exports. Existing overrides continue to work (#141).
- Upstream: OpenNMS Horizon 36.0.3, VictoriaMetrics 1.150.0, `community.general` 13.3.0.

## [0.7.0] - 2026-07-28

Multi-node support for the stub infrastructure roles and Sentinel. Every role
derives its cluster shape from inventory group membership, so scaling a
deployment is the only change required, and a single-member group renders
exactly as before — `baseline`, `es-nostore`, `vm-cluster-es`, `mimir-single`
and `vm-single` are unaffected.

### Added
- `stub_elasticsearch`: derive discovery from `es_cluster_group` — `discovery.type: single-node` for one member, `discovery.seed_hosts` and `cluster.initial_master_nodes` for two or more. The two forms are mutually exclusive in Elasticsearch, so clustering strips `discovery.type` from whatever `es_configuration` resolves to rather than assuming it is absent (#130).
- `stub_kafka`: form a KRaft cluster from `kafka_cluster_group` — positional `node.id`, full `controller.quorum.voters`, per-broker `advertised.listeners`, and replication scaled to the member count capped at 3. The cluster ID is established once for the cluster and reused from disk on re-runs; previously each host generated its own, so brokers would have formed separate clusters and refused to join with `INCONSISTENT_CLUSTER_ID`. Derived values apply only at two or more members, leaving deliberate single-broker configuration untouched (#131).
- `opennms_sentinel`: default `bootstrap.servers` from `sentinel_kafka_group` instead of `localhost:9092`, which is never correct when Sentinel and Kafka are separate nodes. Controller ids already derive per host, and the shared `group.id` is what makes several Sentinels split the flow workload rather than each processing every record (#132).
- `stub_mimir`: distributed mode — memberlist rings across the member group, replication scaled to the member count, and generic S3 blocks/ruler/alertmanager storage via `mimir_s3_endpoint`, which works against AWS S3, MinIO, RustFS or anything else that speaks S3. Clustered with no endpoint is asserted rather than left to surface as unexplained query gaps, because the filesystem backend is per-node and cannot be shared (#133).

### Fixed
- `stub_elasticsearch`: grant `LimitMEMLOCK` via a systemd drop-in when `bootstrap.memory_lock` is set. Single-node Elasticsearch skips bootstrap checks, so the setting had been inert; a cluster enforces them and refused to start (#130).
- `stub_mimir`: give clustered components an explicit `instance_addr`, and the query-frontend an `address`. Mimir resolves its own address by probing interfaces `[eth0, en0]`, which modern predictable names do not match (#133).
- `galaxy.yml`: exclude gitignored working directories from `build_ignore`, so they no longer reach the published artifact (#123).

### Changed
- CI runs `ansible-lint` on pull requests, with pushes scoped to `main` (#124).

## [0.6.0] - 2026-07-25

### Added
- `opennms_core`: persist metrics to any Prometheus remote_write backend (Mimir, VictoriaMetrics, Cortex, Thanos) via the `opennms-prometheus-remotewrite-plugin`. New `22-timeseries-plugin.yml` downloads the plugin KAR, boots the Karaf feature, and templates the `org.opennms.plugins.tss.prometheus` PID; the time-series strategy is switched to `integration` through the existing `opennms_properties_timeseries` mechanism. Opt-in via `opennms_remotewrite.enabled` (default `false`), with `write_url`/`read_url`/`organization_id` and a Renovate-managed `opennms_remotewrite_version` (`2.1.0`) (#118).
- `stub_victoriametrics`: new stub role deploying single-node VictoriaMetrics (`1.148.0`) as a remote_write backend, with a systemd unit, configurable `victoriametrics_http_port` (8428), `victoriametrics_data_path`, and `victoriametrics_retention` (#119).

### Fixed
- `stub_mimir`: ship a working single-node monolithic config. The role installed the Mimir `.deb` and left its empty default config in place, so Mimir started with `replication_factor: 3` against a single ingester and answered every request with `too many unhealthy instances in the ring` / HTTP 503 — never a usable backend. Now templates `/etc/mimir/config.yml` (the path the deb's unit reads) with in-memory rings, `replication_factor: 1`, and per-component filesystem storage in distinct directories. New `mimir_http_port`/`mimir_data_dir` defaults and a `Restart mimir` handler (#120).
- `opennms_core`, `stub_victoriametrics`: make version bumps actually take effect. The plugin KAR was downloaded to a version-independent filename, so `get_url` skipped the download once the file existed and raising `opennms_remotewrite_version` was a silent no-op; the KAR filename is now versioned and superseded KARs are removed. `stub_victoriametrics` had the same trap in its `creates:` guard — the tarball now unpacks into a version-scoped directory with a symlink into `PATH`, so a bump re-extracts (#121).
- `stub_mimir`: raise the per-tenant limits (`ingestion_rate`, series caps) for the `anonymous` tenant. Mimir's defaults returned HTTP 429 and dropped samples under a 10k-node load, skewing cross-engine comparisons against VictoriaMetrics (#121).
- `stub_mimir`, `stub_victoriametrics`: tag the `Restart mimir` and `Restart victoriametrics` handlers so `--tags`-filtered runs still restart the service after a config change (#121).
- `opennms_core`: tighten the remote_write plugin's cfg/boot/KAR files to `0640` to match sibling managed files, correct a stale header comment, and order the `21-kafka`/`22-timeseries-plugin` includes to match their numeric task-file prefixes (#121).

## [0.5.0] - 2026-07-25

### Added
- `opennms_core`: wait for Core to answer on `http://localhost:8980/opennms/login.jsp` after the systemd unit starts, instead of returning as soon as systemd accepts the start. Core needs minutes to serve and can exit mid-startup, so the play previously reported success on a Core that was already going down. Tunable via `opennms_startup_retries` (30) and `opennms_startup_delay` (10s, ≈5 min total); skipped when `skip_startup` is set (#112).

### Fixed
- `opennms_core`: fail the play when `bin/install -dis` fails. The task ran with `changed_when: rc != 0` and no `failed_when`, so a successful schema migration reported *ok/unchanged* and a **failed** one never failed the play — the role went on to start OpenNMS against a half-migrated database, surfacing later as a 5-minute Liquibase-lock hang and `System.exit(1)` with nothing pointing at the real cause (#111).
- `opennms_core`: clear a stale Liquibase changelog lock before startup. An interrupted `install -dis` or Core start can leave `databasechangeloglock` held, making the next start wait out Liquibase's 5-minute default and then `System.exit(1)` — the deploy hung until someone cleared the lock by hand. The role now resets a stale lock after schema init, guarded by a `DO` block so it is a no-op when the table is absent and idempotent otherwise. Adds `python3-psycopg2` to the Core host for the query (#113).

## [0.4.7] - 2026-07-17

### Changed
- Bump OpenNMS Horizon to `36.0.2` and Prometheus JMX Exporter to `1.6.0`; both are now Renovate-managed so future bumps arrive automatically (#107, #108).
- `stub_kafka`: download Kafka from `archive.apache.org` instead of `dlcdn.apache.org`. The CDN drops superseded releases, so any pinned `kafka_version` starts 404ing as soon as upstream moves on — `4.2.0` was already gone (#109).

### Fixed
- `opennms_repositories`: install `gnupg`. Minimal cloud images ship without it, and every repository-key task needs it; standard server images masked the gap. Installed here rather than in `common` so the targeted `hzn-*-deployment.yml` playbooks and standalone Galaxy consumers are covered too (#109).
- `opennms_core`: run `scvcli` through `bash`. The packaged script reads `java.conf` with the bash-only `$(<file)` expansion under a `#!/bin/sh` shebang, which yields an empty Java path on Debian/Ubuntu where `sh` is dash — breaking vault init with `-jar: not found` (#109).

## [0.4.6] - 2026-05-29

### Fixed
- `opennms_minion`: pin `JAVA_HOME` in `/etc/default/minion`. Unlike `opennms_core` (which runs `runjava -s`), the Minion role never told the service where Java is, so it fell back to karaf's `bin/find-java.sh`, whose max-version cap rejects current JDKs (e.g. 21) and aborted startup with `JAVA_HOME is not valid: No match found!` — `minion.service` failed to start. The role now resolves the installed JDK (`readlink -f /usr/bin/java`) and writes `JAVA_HOME` into the unit's EnvironmentFile, bypassing the broken auto-detection.

## [0.4.5] - 2026-05-29

### Fixed
- `opennms_core`: keep the `opennms.conf` header on its own line. The leading `{%-` on the first `set` ate the newline after the `######` header, gluing it onto the first `opennms_jvm_conf` key — so `JAVA_HEAP_SIZE` rendered as `######JAVA_HEAP_SIZE="..."` and was silently commented out. With only `JAVA_INITIAL_HEAP_SIZE` (`-Xms`) active and no `-Xmx`, the JVM aborted at startup with `Initial heap size set to a larger value than the maximum heap size` on any host whose default max heap was below the configured initial heap. Dropped the `-` so the header keeps its trailing newline.

## [0.4.4] - 2026-05-29

### Fixed
- `opennms_core`: export the env-var and service entries in `opennms.conf` so they reach the JVM. `bin/install` (`. opennms.conf`) and `bin/opennms` (`__onms_read_conf`) both source the file without auto-export, so the unexported `POSTGRES_HOST`/`POSTGRES_PORT`/`OPENNMS_DBNAME` (and `CORE_SERVICE_*_ENABLED`) entries stayed shell-local and never reached the JVM. The `${env:...}` placeholders in the pristine `opennms-datasources.xml` then fell back to their literals — every deployment with a non-`localhost` database failed at `install -dis` and at runtime with `Connection to localhost:5432 refused`. JVM tunables (`JAVA_HEAP_SIZE`, `ADDITIONAL_MANAGER_OPTIONS`) remain unexported as they are read as shell variables.

## [0.4.3] - 2026-05-29

### Fixed
- `opennms_icmp`: stop defaulting `jicmp_version`/`jicmp6_version` to the stale `3.*` major. On a host that already carries the newer libraries a later Horizon release pulls in (e.g. `4.0.0-1` under Horizon 36), `apt` treated `3.*` as a downgrade and aborted with `E: Packages were downgraded and -y was used without --allow-downgrades`. The defaults now use `*`, which resolves to the configured repo's candidate and stays idempotent. Consumers needing a frozen build can still override these.

## [0.4.2] - 2026-05-28

### Fixed
- `grafana_provisioning`: install `opennms-opennms-app` via `grafana-cli` before dropping the provisioning file that enables it. Previously the role copied a provisioning entry referencing the plugin but never installed it, so `grafana-server` failed to start with `Failed to provision plugins: plugin not installed: "opennms-opennms-app"` whenever the role ran against a fresh host. README and `meta/main.yml` updated to reflect the role's expanded scope.

## [0.4.1] - 2026-05-28

### Fixed
- `opennms_core`: replace `scvcli show` with `scvcli get` in the post-credential verification step. `scvcli` has no `show` subcommand; the supported verbs are `set`, `get`, `get-all`, `list`, `delete`. Every deployment failed immediately after `init_secrets` populated the SCV vault with `Error: "show" is not a valid value for "ACTION"`. `get ALIAS` has the same signature and returns the stored entry, satisfying the existing `failed_when` guard (#93).

## [0.4.0] - 2026-05-28

### Added
- `opennms_core`: drive datasource configuration via env vars in `opennms.conf` instead of mirroring `opennms-datasources.xml`. Signature-based migration restores the deb-shipped pristine XML for hosts whose file still carries the old "Ansible managed template" marker, and leaves user-customized XML untouched. New `opennms_datasource_ssl_mode` (`prefer`) and `opennms_datasource_ssl_factory` (`org.postgresql.ssl.LibPQFactory`) variables match the pristine XML defaults (#90).
- `playbooks/init_secrets.yml`: bootstrap playbook for initial SCV/datasource credentials, including a non-comment placeholder regex (`changeme`, `password123`, etc.) to catch accidentally-committed defaults. Documents `-i` inventory expectations and the `secrets_dest_dir` override for multi-inventory setups (#90).
- Pre-flight `00-credentials-check.yml` tasks for `opennms_core`, `opennms_sentinel`, and `stub_pgsql` — fail-fast SCV credential validation before any service-impacting step runs (#90).
- Role argument validation via `meta/argument_specs.yml` for `opennms_core`, `opennms_sentinel`, and `stub_pgsql` (#90).
- README: "Install from Ansible Galaxy" section covering `ansible-galaxy collection install`, a pinned `requirements.yml` example, and FQCN role references (`indigo423.opennms.<role>`) (#89).

### Changed
- Inventory restructure: `group_vars/grafana/vars.yml` and `group_vars/opennms_stack/vars.yml` moved under `inventory/group_vars/` to match Ansible's expected layout (#90).
- `opennms_core`: render `opennms.conf` from a new `05-opennms-conf.yml` so env vars land on disk before `scvcli set` and `install -dis` run. `opennms.conf.j2` now emits `opennms_env` and `opennms_services` (`CORE_SERVICE_*_ENABLED` toggles) with shell-safe double-quoting and lowercase booleans; fails fast on duplicate keys across the three dicts (#90).
- CI lint workflow expanded (`.github/workflows/ansible-opennms-lint.yml`, +30 lines) (#90).

### Removed
- `opennms_core`: dropped eight inert variables — `opennms_datasource_opennms_admin_*` and `opennms_datasource_opennms_monitor_*`. They were only consumed by the deleted `opennms-datasources.xml.j2`; the pristine Horizon XML hard-codes these pool values without env-var placeholders, so the vars never reached the running config (#90).
- `opennms_core`: deleted `templates/etc/opennms-datasources.xml.j2`. Hosts that had the old template applied are migrated to the pristine deb XML automatically; see Breaking Changes for the customization path (#90).

### Breaking Changes
- New credential pre-flight: the `00-credentials-check.yml` tasks will halt the run if required SCV credentials are missing. Existing inventories must define them before re-running, or use the new `playbooks/init_secrets.yml` to bootstrap.
- Inventory path move: any local override referencing `group_vars/{grafana,opennms_stack}/vars.yml` at the repo root must be updated to `inventory/group_vars/...`.
- Removed variables: if your inventory set `opennms_datasource_opennms_admin_*` or `opennms_datasource_opennms_monitor_*`, those keys are now unknown to `argument_specs.yml` and will fail validation. Delete them — they were never wired up to a runtime config.

## [0.3.2] - 2026-05-25

### Added
- Per-role `meta/main.yml` (galaxy_info: author, GPL-3.0-or-later license, min_ansible_version `2.15`, Debian bookworm/trixie + Ubuntu jammy/noble platforms, galaxy_tags) and `README.md` for all 12 roles (#87). This is the minimum metadata Galaxy's importer requires; v0.3.1 was rejected on upload because it was missing.

### Notes
- First release that actually lands on https://galaxy.ansible.com/ as `indigo423.opennms`. v0.3.1 stays in the GitHub release history as a record of the failed Galaxy publish.

## [0.3.1] - 2026-05-25

### Changed
- First release published automatically to Ansible Galaxy as `indigo423.opennms` via the `galaxy-release` workflow introduced in #85. No role or runtime changes from v0.3.0.

## [0.3.0] - 2026-05-25

### Changed
- Bump OpenNMS Horizon from `35.0.5` to `36.0.0` for the `opennms_core`, `opennms_minion`, and `opennms_sentinel` roles.
- Bump OpenJDK from `17` to `21` across all OpenNMS roles (Horizon 36's dpkg postinst fails on JDK 17). The `openjdk` role default also flips to `21`.
- Bump the `grafana.grafana` collection to `6.1.0` and `community.general` to `12.6.0`.

### Fixed
- `opennms_minion`: allow inbound syslog on `10514/udp` (#82).
- `grafana`: pin `grafana_version` to `12.4.3` pending the upstream Grafana 13 plugin-install fix (#81). Tracks https://github.com/grafana/grafana-ansible-collection/issues/497.

## [0.2.0] - 2026-04-17

### Changed
- `grafana`: bump `grafana_version` from `12.4.2` to `13.0.1` (#80) to track the upstream APT repo's current stable.

## [0.1.0] - 2026-04-10

### Added
- Initial release of the collection. Deploys OpenNMS Horizon Core, Minion, and Sentinel on Debian/Ubuntu, with stub roles for PostgreSQL, Kafka, Elasticsearch, and Grafana Mimir.
- Grafana integration via the upstream `grafana.grafana` collection plus an `opennms-opennms-app` provisioning role (replaces the prior `stub_grafana` role).
- `opennms_repositories` migrated to `debian.opennms.org` with non-interactive GPG dearmor.
- Per-role JDK pinning to prevent `include_role` variable bleed.
- Renovate configuration for automated Ansible Galaxy collection updates.
- CI on standard GitHub-hosted runners with SHA-pinned actions and Dependabot.

[0.23.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.23.0
[0.22.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.22.0
[0.21.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.21.0
[0.20.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.20.0
[0.19.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.19.0
[0.18.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.18.0
[0.17.2]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.17.2
[0.17.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.17.1
[0.17.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.17.0
[0.16.3]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.16.3
[0.16.2]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.16.2
[0.16.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.16.1
[0.16.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.16.0
[0.15.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.15.0
[0.14.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.14.1
[0.14.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.14.0
[0.13.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.13.1
[0.13.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.13.0
[0.12.2]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.12.2
[0.12.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.12.1
[0.12.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.12.0
[0.11.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.11.0
[0.10.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.10.0
[0.9.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.9.1
[0.9.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.9.0
[0.8.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.8.0
[0.7.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.7.0
[0.6.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.6.0
[0.5.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.5.0
[0.4.7]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.7
[0.4.6]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.6
[0.4.5]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.5
[0.4.4]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.4
[0.4.3]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.3
[0.4.2]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.2
[0.4.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.1
[0.4.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.4.0
[0.3.2]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.3.2
[0.3.1]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.3.1
[0.3.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.3.0
[0.2.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.2.0
[0.1.0]: https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.1.0
