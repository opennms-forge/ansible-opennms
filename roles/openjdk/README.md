# openjdk

Installs and configures the OpenJDK runtime used by OpenNMS Horizon components.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

## Variables

See [`defaults/main.yml`](defaults/main.yml).

The default is JDK 21, which `stub_kafka` uses. `opennms_core`, `opennms_minion` and `opennms_sentinel` ask for JDK 25, the only JDK Horizon 37 starts on.

The role points the `java` alternative at the JDK it installed, so on a host with several JDKs the last caller decides what a bare `java` resolves to. On a host that runs Kafka and Core together, every playbook run sets the alternative to JDK 21 in the Kafka play and back to JDK 25 in the Core play, and reports both as changed. Kafka has no `JAVA_HOME`, so it starts on whichever JDK the alternative names at that moment. Measured with Kafka 4.4.0: after a restart it ran 240 seconds on JDK 25 with no ERROR line and one `sun.misc.Unsafe` deprecation warning.

## Example

```yaml
- hosts: all
  roles:
    - role: indigo423.opennms.openjdk
      vars:
        openjdk_version: 25
        openjdk_pkg_version: "25*"
```

## License

GPL-3.0-or-later
