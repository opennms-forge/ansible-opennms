# opennms_minion

Deploys and configures the OpenNMS Minion agent for monitoring isolated network segments.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

## Package version pinning

On Debian and Ubuntu, this role writes an APT preferences file pinning the OpenNMS packages it installs.
EL 10 uses DNF versionlock instead; see [EL 10](#el-10).

**A routine `apt upgrade` will never move OpenNMS across a major release.** While the configured `opennms_version` is still carried by the repository, `apt upgrade` will not change the installed versions at all. That is deliberate: OpenNMS upgrades need a planned maintenance window.

Once the repository supersedes that exact version, `apt upgrade` may move OpenNMS to a newer patch *of the same major*. The repository serves one point release per dist, so this happens on the next OpenNMS point release — it is not a remote possibility. It is the deliberate cost of a pin that does not expire: a lone exact-version pin stops matching anything the moment its version is withdrawn, and a preferences file whose only entry has expired behaves exactly like no file at all, including permitting a jump to a different major.

The pin is therefore written in three tiers, most specific first:

| Tier | Matches | Priority | Effect |
|---|---|---|---|
| `version <opennms_version>-*` | the configured release, any Debian revision | 1001 | preferred; above 1000 so a deliberate downgrade is performed rather than ignored |
| `version <major>.*` | the same major | 900 | the fallback once the configured release is withdrawn |
| `release o=OpenNMS` | every other major | -1 | never selected automatically |

Tier 1 ends in `-*`, not a bare `*`: the pin is an fnmatch glob over the whole version string, so `36.0.1*` would also match `36.0.10` through `36.0.19` and — at priority 1001 — apt would apply that as a forced upgrade.

Order is load-bearing: APT applies the **first** matching entry, not the highest-priority one. `apt-cache policy <package>` reports the effective priority per available version and is the way to read the result.

The `-1` tier is not a lock. An explicit `apt-get install <package>=<version>` installs through it, which is why this role's own versioned install is unaffected.

To upgrade deliberately, change `opennms_version` and re-run the role. The pin is rewritten before the packages are installed, so the new version is permitted in the same run; there is no separate unpin step.

For a new Horizon major, upgrade Core first. A re-run against a host that also runs Core stops at the Core service start and does not reach this role, see the [`opennms_core`](../opennms_core/README.md) README. On a host without Core the same run upgrades Minion even when Core failed, so use `--limit` to hold it back. Measured from 36.0.6 to 37.0.0 on one host with Core: once Core was up, this role moved Minion to the new release and to JDK 25 without a manual step.

| Variable | Purpose |
|---|---|
| `opennms_minion_pinned_packages` | The OpenNMS packages covered by the pin. Named for the role, so setting it for a host that runs several OpenNMS roles reaches this one only. Every entry must be a package whose versions track `opennms_version`: all three tiers key on it and the last gives every other version from the OpenNMS origin priority -1, so adding `jrrd2` or `iplike` leaves them with no installation candidate rather than a pin. |
| `opennms_pin_origin` | The repository's published `Origin` field, which the exclusion tier keys on. Not a hostname, so a mirror does not silently disable it. |

`rrdtool`, `jrrd2` and `iplike` are deliberately **not** pinned, though for different reasons. `rrdtool` is an ordinary Debian package and pinning it would block security updates to protect something that is not OpenNMS — the wrong trade. `jrrd2` and `iplike` are published only by `debian.opennms.org` and exist in no Debian suite, so there is no security stream to preserve for them; they are excluded because they are not OpenNMS itself. Whether they should be pinned anyway is an open question.

The APT source also targets an explicit per-major dist (`opennms-37`) rather than the floating `stable` alias, so a major-version jump cannot happen even if the pin is removed. See [`opennms_repositories`](../opennms_repositories/README.md).

### Unattended upgrades

`unattended-upgrades` is not a wrapper around `apt upgrade`.
It applies its own origin allowlist and its own package blacklist, and only part of its version selection consults APT policy.
Its behaviour against this pin was therefore measured rather than inferred, on Ubuntu 24.04 with `unattended-upgrades` 2.9.1 and Debian 13 with 2.12.

**A cross-major move never happens.** With the preferences file present, no OpenNMS package was selected for a major upgrade, including on a host whose origin allowlist had been deliberately widened to admit `o=OpenNMS`. `unattended-upgrades` defers to APT policy when it picks a version, so the other major sitting at `-1` is never chosen.

**On a stock host, the pin is not what protects you.** Both Ubuntu's and Debian's default allowlists admit only their own origins, so a default host never considers `o=OpenNMS` packages and the pin is never reached. That protection belongs to the distribution's configuration, not to this collection, and it ends the moment an operator adds an origin pattern of their own.

**Two within-major moves are prevented by default.** The preferences file cannot express *prefer exactly this version, and if it is gone, do nothing*: a `-1` on everything would say it, but it leaves the package with no installation candidate and breaks a deliberate install. So two of its tiers admit a version an unattended host will move to, and both were measured moving:

| Path | When it fires |
|---|---|
| tier 1 at 1001 | a new Debian revision of the configured version ships, because the tier matches `<version>-*`. The exact version you pinned moves and the service restarts, on a day nothing here changed |
| tier 2 at 900 | the configured version is withdrawn from the repository and a newer patch of the same major is available |

Each installing role therefore also writes `/etc/apt/apt.conf.d/51-opennms-<role>-blacklist`, adding its `opennms_minion_pinned_packages` to `Unattended-Upgrade::Package-Blacklist`. That is a gate separate from candidate selection, so it stops both moves without touching what APT will install when asked directly.
Both file paths are fixed per role and are not settable from inventory. They were `defaults/` variables sharing one name across the three OpenNMS roles, so a single `group_vars` entry pointed all of them at one file and the last role to run decided its contents. Measured on a colocated host: one override, three roles, one file. They now derive from an `opennms_component` constant in each role's `vars/`, where an inventory cannot reach them, because a per-role path is the whole mechanism that keeps the roles from overwriting each other.

To add a package to this role's pin, set `opennms_minion_pinned_packages` to the list you want, including the packages already there. Pick only packages whose versions track `opennms_version`; anything on its own version line, such as `jrrd2` or `iplike`, is caught by the negative tier and ends up with no installation candidate.


| Variable | Purpose |
|---|---|
| `opennms_unattended_upgrade_blacklist` | Whether to write the blacklist. Default `true`. Setting it `false` removes the file and re-exposes **both** moves above. |

Several OpenNMS roles on one host each write their own file, at the per-role default paths. APT accumulates list entries across `apt.conf.d` rather than letting the last definition win, so the effective blacklist is the union of their package lists.

If you previously followed this section's earlier advice and hand-wrote `/etc/apt/apt.conf.d/51-opennms-blacklist`, remove it. The roles do not manage that path, so it survives `opennms_unattended_upgrade_blacklist: false` and would keep blacklisting after you opted out.

**The cost.** An OpenNMS patch that is also a security fix will not land unattended. To take it, change `opennms_version` and re-run: the blacklist gates `unattended-upgrades` and not APT, so a deliberate `apt-get install <package>=<version>` and this role's own versioned install both go through it untouched.

Turning the blacklist off does not affect the cross-major protection. That is the preferences file's `-1` tier, and it was measured to govern `unattended-upgrades` on its own.

Not measured: `unattended-upgrades` releases other than the two named above. If you run something else, the property to check is whether its candidate selection defers to APT policy.

### EL 10

On EL 10 the role holds its packages with the DNF versionlock plugin.
It owns one marked block in `/etc/dnf/plugins/versionlock.list`, with one `<name>-0:<opennms_version>-*` entry per package in `opennms_minion_pinned_packages`.
Other roles on the same host keep their own blocks.
The block is rewritten before the packages are installed, so changing `opennms_version` and re-running moves the packages in the same run.

A lock admits exactly the configured version.
There is no same-major fallback like the APT tier 2.
Once the repository drops the configured version, the installed packages stay where they are and a fresh install fails at the install task.

`dnf upgrade` and `dnf-automatic` both honour the lock, so EL 10 needs no unattended-upgrades blacklist.
`opennms_unattended_upgrade_blacklist` and `opennms_pin_origin` have no effect there.

## Kafka IPC configuration

`opennms_minion_kafka` is the **common** configuration, rendered to `etc/org.opennms.core.ipc.kafka.cfg`. The sink, rpc and twin modules all use it unless given their own configuration.

To point a module at a different broker, set its dictionary. Each renders its own Karaf PID file, and each is written only when non-empty:

| Variable | Renders |
|---|---|
| `opennms_minion_kafka` | `org.opennms.core.ipc.kafka.cfg` |
| `opennms_minion_kafka_sink` | `org.opennms.core.ipc.sink.kafka.cfg` |
| `opennms_minion_kafka_rpc` | `org.opennms.core.ipc.rpc.kafka.cfg` |
| `opennms_minion_kafka_twin` | `org.opennms.core.ipc.twin.kafka.cfg` |

### A module configuration is complete, not a delta

This is the part that surprises people, and the upstream documentation is misleading about it. The docs say module values *"take precedence over common configuration values"*, which sounds like a key-level override. It is not. OpenNMS selects a **whole file**:

```
module file HAS bootstrap.servers    →  module file used in full, common file ignored
module file LACKS bootstrap.servers  →  module file ignored in full, common file used
```

`OsgiKafkaConfigProvider` reads the module PID and checks for `bootstrap.servers`; if it is absent it discards those properties entirely and falls back to the common PID. So a module file containing only `group.id` has **no effect at all** — the module silently keeps using the common configuration.

Because of that, every module dictionary must repeat `bootstrap.servers` even when it matches the common one. That duplication is a runtime requirement, not a quirk of this role. The role refuses to render a module file without it, rather than let the misconfiguration pass silently:

```
`opennms_minion_kafka_sink` is set but does not define `bootstrap.servers`. …
A module file without it has no effect at all.
```

Note also that module settings cannot be expressed as prefixed keys inside the common dictionary — in Karaf the `.cfg` filename *is* the PID, so `org.opennms.core.ipc.sink.kafka.group.id` placed in the common file is just an oddly-named property that nothing reads.

### Example: sink and rpc on different clusters

```yaml
opennms_minion_kafka:
  "bootstrap.servers": kafka.example.org:9092

opennms_minion_kafka_sink:
  "bootstrap.servers": sink-kafka.example.org:9092   # required, even to repeat
  "group.id": HQ-Minion-Sink

opennms_minion_kafka_rpc:
  "bootstrap.servers": rpc-kafka.example.org:9092
  "group.id": HQ-Minion-RPC
```

Twin is left unset here, so it keeps using the common configuration.

### Going back to the common configuration

Remove the module's variable and re-run. The role deletes that module's `.cfg` file, so the module falls back to the common PID.

Deleting the file matters: a leftover module file still defines `bootstrap.servers`, and OpenNMS would keep selecting it in full — leaving the module pointed at a broker you thought you had removed, with the Ansible run reporting clean.

## Continuous profiling

The Minion package ships no profiling agent and its launcher has no `PYROSCOPE_*` handling, so this role installs the [pinned Pyroscope Java agent](../pyroscope_agent/README.md) itself and loads it into the Karaf JVM.

Populate `opennms_minion_pyroscope` to turn it on:

```yaml
opennms_minion_pyroscope:
  PYROSCOPE_APPLICATION_NAME: Horizon-Minion
  PYROSCOPE_SERVER_ADDRESS: http://pyroscope.example.org:4040
```

That installs the jar at `{{ opennms_minion_home }}/agent/pyroscope-agent.jar` and writes two managed blocks into `/etc/default/minion` (`/etc/sysconfig/minion` on EL 10). The `java-agents` block loads the agent, and is shared with the [JMX Prometheus exporter](#jmx-prometheus-exporter):

```
# BEGIN ANSIBLE MANAGED BLOCK: pyroscope
PYROSCOPE_APPLICATION_NAME='Horizon-Minion'
PYROSCOPE_SERVER_ADDRESS='http://pyroscope.example.org:4040'
# END ANSIBLE MANAGED BLOCK: pyroscope
# BEGIN ANSIBLE MANAGED BLOCK: java-agents
EXTRA_JAVA_OPTS='-javaagent:/opt/minion/agent/pyroscope-agent.jar'
# END ANSIBLE MANAGED BLOCK: java-agents
```

The agent takes no command-line arguments — everything is read from the environment, so any other `PYROSCOPE_*` key from [upstream's list](https://github.com/grafana/pyroscope-java) goes in the same dict. Values are written single-quoted, because this file is both parsed by systemd and sourced as shell by `container.init`; a JSON value such as `PYROSCOPE_HTTP_HEADERS` would otherwise break both. Neither consumer expands anything inside single quotes, so spaces, double quotes and `$` all pass through as written. A value containing a single quote is rejected with an explicit error — there is no escape for one inside single quotes in shell.

Three details worth knowing:

- **The `java-agents` block owns `EXTRA_JAVA_OPTS`.** It is written as a plain assignment, so an `EXTRA_JAVA_OPTS` you had set in this file is replaced. Put your own JVM flags in `JAVA_OPTS` instead: `container.init` folds it into `EXTRA_JAVA_OPTS` alongside the agent, so both survive. That is also why the role stays off `JAVA_OPTS` itself. It is the knob the pristine file documents for heap and friends.
- **There is no enable flag.** Loading the agent is what enables it, so an empty dict means no jar is downloaded and no agent option is set. Emptying it again removes the agent's option, and restarts the Minion.
- **Do not add `PYROSCOPE_AGENT_ENABLED`.** Core carries it in `opennms_jvm_conf` because `bin/opennms` reads it as a number. Here it reaches the agent, which parses it as a boolean — so the `1` that means "on" for Core reads as `false`, and the agent disables itself right after attaching with a single INFO line to say so.

## Base64 intrinsics

Off by default.
The role writes `-XX:-UseBASE64Intrinsics` into `EXTRA_JAVA_OPTS` in the `java-agents` block of the sysconfig file, ahead of any agent.
That is the workaround for CVE-2026-114938, a heap overflow in HotSpot's AVX-512 Base64 decoder on x86-64.
The option is harmless on ARM64 and on CPUs without AVX-512 VBMI.
Once the host runs a fixed JDK (17.0.21.1, 21.0.13.1, 25.0.5.1 or newer), turn the intrinsics back on:

```yaml
opennms_minion_base64_intrinsics: true
```

Changing the value restarts the Minion.

## JMX Prometheus exporter

Off by default.
Set the port the exporter should listen on:

```yaml
opennms_minion_jmx_exporter_port: 9299
```

The role installs the pinned [`prom_jmx_exporter`](../prom_jmx_exporter/README.md) jar and config in `{{ opennms_minion_home }}/agent`, adds its `-javaagent` option to the `java-agents` block, opens the port in the host firewall, and restarts the Minion.
Metrics are then at `http://<minion>:9299/metrics`.
With Pyroscope enabled as well, both agents share one `EXTRA_JAVA_OPTS` line:

```
# BEGIN ANSIBLE MANAGED BLOCK: java-agents
EXTRA_JAVA_OPTS='-javaagent:/opt/minion/agent/pyroscope-agent.jar -javaagent:/opt/minion/agent/jmx_prometheus_javaagent.jar=9299:/opt/minion/agent/jmx-prometheus-exporter.yaml'
# END ANSIBLE MANAGED BLOCK: java-agents
```

One line, because systemd keeps only the last `EXTRA_JAVA_OPTS` in this file and does not expand `$EXTRA_JAVA_OPTS`.
Setting the port back to `0` removes the option and restarts the Minion once.
The jar stays on disk, unloaded.
On a host that also runs Core or another component, give each its own port.

## Heap

The role writes the heap the [`opennms_jvm_heap`](../opennms_jvm_heap/README.md) role sized from host RAM into the sysconfig file, in a block of its own:

```
# BEGIN ANSIBLE MANAGED BLOCK: heap
JAVA_MIN_MEM='5734m'
JAVA_MAX_MEM='5734m'
# END ANSIBLE MANAGED BLOCK: heap
```

`container.init` turns the two keys into `-Xms` and `-Xmx` when it starts Minion.
The block comes after any line of yours, so a `JAVA_MIN_MEM` or `JAVA_MAX_MEM` you wrote in the file yourself is overridden.
An `-Xmx` in `JAVA_OPTS` still wins, because `container.init` places it after the block's options.
It must not be smaller than the block's `-Xms`, or the JVM does not start.
To size the heap fully by hand, set `opennms_jvm_heap_percent: 0`. The block is then removed.

## Startup readiness

After starting `minion.service`, the role polls `http://localhost:8181/minion/rest/health/probe?tag=local` until it returns 200. The `local` tag limits the probe to Karaf's bundle check, so a Minion deployed before Kafka or Core is reachable still passes. The role fails when the probe never succeeds.
Before the probe, the role checks which service listens on 8181. When it is not `minion.service`, for example Sentinel on a host deployed before Sentinel moved to 8381, the run stops at once and names the service and the commands that free the port.

| Variable | Purpose |
|---|---|
| `opennms_minion_startup_retries` | Polls before failing. Default `30`. |
| `opennms_minion_startup_delay` | Seconds between polls. Default `10`. |
| `skip_minion_startup` | Leave Minion stopped and skip the probe. Default `false`. |

## System properties

The role always writes `etc/custom.system.properties` in the Minion home and restarts the Minion when it changes.
It owns the whole file: a property written there by hand is removed, and the previous file is kept next to it as a timestamped backup.
Every later change to the file leaves another backup, each with the property values of its time.
The role removes none of them, so delete the ones you no longer need.

It sets `opennms.library.jicmp` and `opennms.library.jicmp6` to where the platform's packages install the libraries.
The Minion has no installer step that records them.
Without them a Minion on Debian or Ubuntu cannot load jicmp, logs `no jicmp in java.library.path` and falls back to the JNA pinger.
On EL 10 `x86_64` the JVM finds the libraries in `/usr/lib64` by itself, and the role sets the paths there too so every platform is configured the same way.

| Platform | Directory |
|----------|-----------|
| Debian, Ubuntu | `/usr/lib/jni` |
| EL 10, `x86_64` | `/usr/lib64` |
| EL 10, `aarch64` | `/usr/lib` |

Add your own properties in `opennms_minion_customer_system_properties`.
A key set there wins over the role's value, the two library paths included:

```yaml
opennms_minion_customer_system_properties:
  org.opennms.snmp.snmp4j.forwardRuntimeExceptions: "true"
```

A key set to null is left out of the file.
That is how you remove one of the library paths, for example to keep a Minion on the JNA pinger:

```yaml
opennms_minion_customer_system_properties:
  opennms.library.jicmp: null
  opennms.library.jicmp6: null
```

A backslash or a line break in a value is escaped for the Java properties format, so write the value as the Minion should read it.

## Host firewall

Minion opens its listener ports in the host firewall, the same way `opennms_core` opens its own.
On Debian and Ubuntu it adds UFW allow rules when UFW is installed.
On EL 10 it adds firewalld rules in the default zone, permanent and immediate, when firewalld is running.
A host with neither is left alone.

The ports come from `opennms_minion_firewall_ports`, default `1162/udp` (traps), `1514/udp` (syslog) and `9999/udp` (single-port flows).
When `opennms_minion_jmx_exporter_port` is set, the default list adds it as TCP. Setting the list replaces it entirely.
The role does not configure those listeners, so if you move one, change the list to match.
Rules are only added, as for Core: removing an entry from the list does not remove its rule, so close a port you no longer use yourself.

## Variables

See [`defaults/main.yml`](defaults/main.yml).

| Variable | Purpose |
|---|---|
| `opennms_minion_tarball_url` | Install a Minion build tarball in place of the package, to test a branch build. Default `""`, which installs the package. The host must be fresh, and `opennms_version` still has to name the base version of the build. A host installed this way refuses a later run with an empty or other value. See [`opennms_tarball`](../opennms_tarball/README.md). |

## Example

```yaml
- hosts: opennms_minion
  roles:
    - indigo423.opennms.opennms_minion
```

## License

GPL-3.0-or-later
