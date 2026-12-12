# stub_pgsql

POC / test stub that deploys PostgreSQL with the OpenNMS database and user provisioned.

> **Not for production.** Use a dedicated PostgreSQL operator, managed service, or a cluster role with backup/HA for real deployments.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

## PostgreSQL version

The role installs PostgreSQL 19 by default, set by `pg_version`.
Set the same `pg_version` for the database host and the Core hosts.
Core passes `pg_version` plus one to the OpenNMS installer as the highest PostgreSQL version it accepts.
Horizon 37 documents PostgreSQL 14 to 18, so 19 is outside the documented range.

The role installs no C `iplike` function.
Horizon 37 translates IPLIKE filters to `inet` predicates, and `install -dis` creates a PL/pgSQL `iplike` for any query that still calls the function.
OpenNMS publishes no `iplike-pgsql19`.
On a host deployed with an earlier version of this role, the `iplike-pgsql*` package and the C function stay where they are.

The role never upgrades or downgrades a cluster.
When the host holds PostgreSQL clusters but none of `pg_version`, the role stops before it changes anything.
To keep the existing cluster, set `pg_version` to its major for both the database and Core hosts.
To move to 19, follow the procedure below.

## OpenNMS package source

The role adds only the PostgreSQL package source.
It used to add the OpenNMS source as well, for the C `iplike` package, and it no longer installs that package.
A host where Core or another OpenNMS component runs still gets the OpenNMS source from that component's role.

On a database host deployed with an earlier version of this role, the OpenNMS source and its key stay where they are.
When no OpenNMS component runs on the host, remove them by hand.
On Debian: `sudo rm /etc/apt/sources.list.d/opennms.list /usr/share/keyrings/opennms-stable-archive-keyring.gpg`, then `sudo apt-get update`.
On EL 10: `sudo rm /etc/yum.repos.d/opennms.repo /etc/pki/rpm-gpg/RPM-GPG-KEY-opennms` and `sudo rpm -e gpg-pubkey-3260d071`, then `sudo dnf clean metadata`.

## Upgrade from PostgreSQL 18 to 19

Measured on Debian 13 with Core and PostgreSQL on one host.
Not measured on EL 10.
Core is down from step 2 to step 7.

1. Back up the database on the database host: `sudo -u postgres pg_dump -Fc -f /var/tmp/opennms.dump opennms_horizon`.
   Replace `opennms_horizon` if you set `opennms_datasource_db_name`.
2. Stop Core: `sudo systemctl stop opennms`.
3. Drop the C `iplike` function: `sudo -u postgres psql -d opennms_horizon -c 'DROP FUNCTION iplike(text,text)'`.
   `pg_upgradecluster` refuses a database that calls a library the new server lacks, and there is no `iplike-pgsql19`.
4. Create the PL/pgSQL `iplike` on the Core host, still against PostgreSQL 18: `sudo -u opennms /opt/opennms/bin/install -dis`.
5. Install PostgreSQL 19 on the database host: `sudo apt-get install postgresql-19`.
6. Upgrade the cluster: `sudo pg_upgradecluster -v 19 -m upgrade 18 main`.
   The 19 cluster takes port 5432, and the 18 cluster stays stopped on another port.
7. Set `pg_version: 19` in the inventory for both the database and Core hosts, and run the playbook.
   The role accepts the host because it now holds a 19 cluster, writes the new version ceiling for the installer and starts Core.
8. When you are satisfied, drop the old cluster and its packages: `sudo pg_dropcluster 18 main` and `sudo apt-get purge iplike-pgsql18 postgresql-18`.

## EL 10

On EL 10 the role installs PostgreSQL from the PGDG yum repository and runs `postgresql-<version>-setup initdb` once, into an empty data directory.
Configuration and data live under `/var/lib/pgsql/<version>/data`, and the unit is `postgresql-<version>`.

The PGDG repository has dnf priority 10, so dnf prefers it over an AppStream package of the same name.
Rocky Linux 10.3 ships `postgresql18-server` in AppStream, in a layout this role does not use.
A host where a run before this priority installed the AppStream packages fails at the cluster init.
Remove them with `dnf -y remove postgresql18 postgresql18-server postgresql18-private-libs`, then run the playbook again.

A host that got PostgreSQL from PGDG before the priority existed still has the old repository file.
Run the role there before the next `dnf upgrade`.
Without the priority dnf offers the AppStream build as an upgrade over the PGDG one.

PGDG signs its RPMs and metadata with `PGDG-RPM-GPG-KEY-RHEL`, verified by fingerprint through `pgsql_rpm_key_fingerprints`.
That key covers x86_64.
PGDG signs aarch64 with `PGDG-RPM-GPG-KEY-AARCH64-RHEL` (`B031F89FC983E98262906B6E177B343BB9738825`), which you set through `pgsql_rpm_key_url` and `pgsql_rpm_key_fingerprints`.

## Variables

See [`defaults/main.yml`](defaults/main.yml).

## Credentials

This role refuses to run while `postgres_password` or `opennms_datasource_db_password` is the sentinel default `__SET_VIA_VAULT__`. Bootstrap real credentials once with:

```bash
ansible-playbook -i <your inventory> indigo423.opennms.init_secrets
```

See the [collection README](../../README.md#-first-time-setup-bootstrap-database-credentials) for the full vault workflow.

## Example

```yaml
- hosts: postgresql
  roles:
    - indigo423.opennms.stub_pgsql
```

## License

GPL-3.0-or-later
