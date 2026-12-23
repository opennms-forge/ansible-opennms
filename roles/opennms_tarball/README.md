# opennms_tarball

Installs OpenNMS Horizon Core, Minion or Sentinel from a build tarball in place of the package.
It is a test facility for branch builds, not for production.

Part of the [`indigo423.opennms`](https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/) collection.

`opennms_core`, `opennms_minion` and `opennms_sentinel` include this role themselves.
A playbook never lists it.

The role creates the service user, unpacks the tarball into the home and installs the shipped systemd unit.
For Minion and Sentinel it also creates the start script `bin/<component>` and the environment file in `/etc/default` or, on EL 10, `/etc/sysconfig`.
It does not enable or start the service.
The calling role does that.

## Role Variables

The component role passes all three.

| Variable | Meaning |
|---|---|
| `opennms_tarball_component` | `core`, `minion` or `sentinel` |
| `opennms_tarball_url` | URL of the build tarball, `file://` works too |
| `opennms_tarball_home` | Home of the component, `/opt/opennms`, `/opt/minion` or `/opt/sentinel` |

No other home works, because the shipped unit hardcodes it.

## Logs

| Component | Folder |
|---|---|
| Core | `/opt/opennms/logs` |
| Minion | `/opt/minion/data/log` |
| Sentinel | `/opt/sentinel/data/log` |

## Leave `etc/<component>.conf` alone

The Minion and Sentinel start script reads `<home>/etc/<component>.conf` after the environment file.
The shipped file holds comments only.
A value set there overrides what the component role writes, such as the heap.

## Refusals

A tarball goes onto a fresh host only.
This role stops before it changes anything in these two cases:

- The host has the OpenNMS package of this component installed.
- The home holds another build, unpacked from a different URL. Rebuild the host.

A second run with the same URL changes nothing in this role.

## License

GPL-3.0-or-later
