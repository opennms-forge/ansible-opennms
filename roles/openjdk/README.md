# openjdk

Installs the Eclipse Temurin JDK used by OpenNMS Horizon components, from the Adoptium package repository.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

## Variables

See [`defaults/main.yml`](defaults/main.yml).

The default is JDK 21, which `stub_kafka` uses. `opennms_core`, `opennms_minion` and `opennms_sentinel` ask for JDK 25, the only JDK Horizon 37 starts on.

## Package source

The role adds the Adoptium repository and installs `temurin-<version>-jdk`.
A JDK, not a runtime, because the OpenNMS installer needs the `jdk.attach` module.
It checks the repository signing key against `openjdk_key_fingerprints` before it trusts it, like the other repository roles of the collection.
On Debian and Ubuntu it writes the source as `/etc/apt/sources.list.d/adoptium.sources` in deb822 format, and installs `python3-debian` for that.
The Adoptium signing key is checked by the internal `repository_key` role, as every package source in this collection is.
On EL the repository checks the signatures of the packages and of the repository metadata.
On a host without internet access, set `openjdk_repo_url` to a mirror of `https://packages.adoptium.net/artifactory`.
The key comes from the Artifactory API path `api/gpg/key/public`, which a plain mirror does not serve, so also set `openjdk_key_url` to where the mirror keeps the Adoptium key.

Earlier releases installed the distro OpenJDK.
The role removes the distro OpenJDK of the version it installs, once the Temurin JDK is in place.
That also removes every package that requires that distro OpenJDK package by name.
On EL the distro registers its system JDK with a `java` alternative priority far above any other JDK, and on Debian the distro JDK ranks only one point below Temurin.

## Java alternative

The role puts the `java` alternative in auto mode, where the OS ranks the highest installed JDK first.
The Temurin packages rank by version on every supported distribution.
On a host with JDK 21 and JDK 25, a bare `java` resolves to JDK 25, and every run leaves that choice unchanged.
A host that had the alternative set by hand moves to auto mode on the next run.

After the role runs, `openjdk_java_home` holds the home of the JDK it installed, for example `/usr/lib/jvm/temurin-21-jdk-amd64` on Debian or `/usr/lib/jvm/java-21-temurin-jdk` on EL.
The fact is set under any tag filter.
A service that needs a lower JDK than the highest one names it with that fact, as `stub_kafka` does with `JAVA_HOME` in its unit.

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
