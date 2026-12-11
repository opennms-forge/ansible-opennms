# opennms_jvm_heap

Sizes the JVM heap of OpenNMS Core, Minion and Sentinel from host RAM.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

`opennms_core`, `opennms_minion` and `opennms_sentinel` include this role themselves, before they install anything, and start their JVM with `-Xms` and `-Xmx` at the size it computes.
There is nothing to add to a playbook, and every playbook that runs a component role gets the same heap.

## Role Variables

See [`defaults/main.yml`](defaults/main.yml).
The component role passes `opennms_jvm_heap_component` (`core`, `minion` or `sentinel`); you do not set it.

## The rule

The heap comes from one variable, `opennms_jvm_heap_percent`, default `70`:

```
budget = min(RAM × percent / 100, RAM − 2048 MB)
heap   = min(budget / number of OpenNMS JVMs on the host, 31744 MB)
```

- 2048 MB always stay outside the heap. Metaspace, code cache, thread stacks, direct buffers and the OS need about that much, whatever the host size.
- The OpenNMS JVMs on the host are those its `core`, `minion` and `sentinel` groups name, plus the component being deployed. A host in none of these groups still counts that one.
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

The run stops before anything is installed when the heap would be below 2048 MB on a host that runs Core, or below 1024 MB on a host that runs only Minion or Sentinel.
It also stops when facts were not gathered, and when `opennms_jvm_heap_percent` is not a whole number from 0 to 100.

## When to change the default

The default of 70 assumes two things.
The JVM is the only process on the host.
Core writes its time series to VictoriaMetrics, Mimir or Cortex, not to local RRD files.
Core with RRD storage needs page cache for the RRD files: set `opennms_jvm_heap_percent` to 40 or 50 on that host.

Set `opennms_jvm_heap_percent: 0` to turn the sizing off. The Horizon defaults then apply: 4096 MB for Core, 25% of RAM for Minion and Sentinel.
Each component role also takes a heap set by hand. Its README says how.

Run with `--tags heap` to apply a changed heap to Core, Minion and Sentinel without the rest of the play. A component whose heap changed restarts once.

## License

GPL-3.0-or-later
