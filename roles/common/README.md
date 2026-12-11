# common

Base system configuration (timezone, package cache, common packages) for hosts running OpenNMS components.
It also sizes the JVM heap of Core, Minion and Sentinel from host RAM.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

## Variables

See [`defaults/main.yml`](defaults/main.yml).

## JVM heap

The role sets the fact `opennms_jvm_heap_mb` on every host in the `core`, `minion` or `sentinel` group.
`opennms_core`, `opennms_minion` and `opennms_sentinel` start their JVM with `-Xms` and `-Xmx` at that size.
Run `common` before them, as `opennms-playbook.yml` does. Without it they write no heap setting.

The heap comes from one variable, `opennms_jvm_heap_percent`, default `70`:

```
budget = min(RAM × percent / 100, RAM − 2048 MB)
heap   = min(budget / number of OpenNMS JVMs on the host, 31744 MB)
```

- 2048 MB always stay outside the heap. Metaspace, code cache, thread stacks, direct buffers and the OS need about that much, whatever the host size.
- The budget is split evenly when a host runs more than one of Core, Minion and Sentinel.
- The cap keeps the heap below the size where the JVM turns compressed object pointers off.
- `-Xms` equals `-Xmx`, so the JVM holds its full heap from the start.

What a host with one OpenNMS JVM gets:

| Host RAM | Heap | Left outside the heap |
|---|---|---|
| 4 GB | 2 GB | 2 GB |
| 8 GB | 5.6 GB | 2.4 GB |
| 16 GB | 11.2 GB | 4.8 GB |
| 32 GB | 22.4 GB | 9.6 GB |
| 64 GB | 31 GB | 33 GB |

The run stops before anything is configured when the heap would be below 2048 MB on a Core host, or below 1024 MB on a Minion or Sentinel host.
It also stops when facts were not gathered.

The default of 70 assumes two things.
The JVM is the only process on the host.
Core writes its time series to VictoriaMetrics, Mimir or Cortex, not to local RRD files.
Core with RRD storage needs page cache for the RRD files: set `opennms_jvm_heap_percent` to 40 or 50 on that host.

Set `opennms_jvm_heap_percent: 0` to turn the sizing off. The Horizon defaults then apply: 4096 MB for Core, 25% of RAM for Minion and Sentinel.
Each component role also takes a heap set by hand. Its README says how.
Run with `--tags heap` to apply a changed heap to Core, Minion and Sentinel without the rest of the play. A component whose heap changed restarts once.

## Example

```yaml
- hosts: all
  roles:
    - indigo423.opennms.common
```

## License

GPL-3.0-or-later
