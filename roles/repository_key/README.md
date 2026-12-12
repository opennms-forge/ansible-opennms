# repository_key

Internal role.
It is not meant for direct use, and its interface may change without notice.

`opennms_repositories`, `stub_pgsql`, `stub_elasticsearch` and `openjdk` call it to verify the signing key of their package source before they add the source.

## What it does

1. Installs `gnupg` on Debian and Ubuntu, `gnupg2` on EL.
2. Creates a private 0700 working directory, and removes it again whatever the outcome.
3. Downloads the key with `force: true`, so every run checks what the URL serves today. With `repository_key_sha256` set, the download must match it.
4. Dearmors the key and reads the primary key's fingerprint. A subkey's fingerprint is never accepted.
5. Refuses the key when its fingerprint is not in `repository_key_fingerprints`, or when that value is not a list. The message names the caller's variable. Also refuses a file that holds more than one primary key, since only the first is checked and the install copies the whole file.
6. Installs the keyring on Debian and Ubuntu, or copies the armored key and imports it with `rpm_key` on EL.
   While another rpm transaction holds the lock, as during a first-boot package upgrade, the import retries every 5 seconds for up to 5 minutes.
   Any other import failure stops the run at once.

Steps 3 to 5 also run under `--check`, because a check run that skipped them would report success having verified nothing.

## Interface

| Variable | Meaning |
|---|---|
| `repository_key_label` | Names the key in task names and messages, such as `OpenNMS`. |
| `repository_key_url` | Where the armored key is downloaded from. |
| `repository_key_fingerprints` | Accepted primary key fingerprints, as a list. Spaces and case are ignored. |
| `repository_key_fingerprints_var` | The caller's variable that holds them, named in refusals. |
| `repository_key_sha256` | SHA-256 of the key file, or `null` for no pin. Default `null`. |
| `repository_key_ring_file` | Keyring path on Debian and Ubuntu. |
| `repository_key_rpm_file` | Armored key path on EL. |
| `repository_key_install_gnupg` | Install gnupg first. Default `true`; `make check-repository-key` turns it off. |

## Tags

Every task carries `always`.
The caller's `include_role` carries the caller's tags, and those decide whether the check runs at all.
A dynamic include does not pass its tags on, so once it runs, every step of the check must run with it.

## Test

`make check-repository-key` runs the role on a throwaway key with a subkey, served from a local file.
