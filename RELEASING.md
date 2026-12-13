# Releasing

This document describes how to cut a release of `ansible-opennms`.

## Versioning

Releases follow [Semantic Versioning](https://semver.org/) with tags in the form `vMAJOR.MINOR.PATCH`.

- **MAJOR** — incompatible role or variable changes (e.g., renamed/removed defaults, removed roles, changed playbook entry points).
- **MINOR** — new roles, new opt-in features, or coordinated upstream version bumps that require user action (e.g., Horizon major version, JDK major version).
- **PATCH** — bug fixes and upstream version pins that don't change the user-facing contract.

While the project is `v0.x`, breaking changes may land in MINOR bumps; flag them clearly in the release notes under the `❤️‍🔥 Breaking changes & deprecations` heading.

## Where component versions live

When preparing a release, check these files for any version drift that should be reflected in the release notes:

| Component | File |
|-----------|------|
| OpenNMS Horizon | `roles/opennms_core/defaults/main.yml`, `roles/opennms_minion/defaults/main.yml`, `roles/opennms_sentinel/defaults/main.yml` (`opennms_version`). A new major also moves the floor in `roles/opennms_*/tasks/assert-horizon-version.yml`, the JDK the three roles ask for, the next-major fixtures `tests/render/fixtures/repo-source-nondefault` and `repo-yum-el10`, and the stock file `tests/flow-adapters/telemetryd-configuration.xml` |
| OpenJDK | `roles/openjdk/defaults/main.yml` (`openjdk_version`) and per-role overrides in `roles/opennms_*/tasks/main.yml` |
| PostgreSQL | `roles/opennms_core/defaults/main.yml` and `roles/stub_pgsql/defaults/main.yml` (`pg_version`, the same value in both) |
| Kafka | `roles/stub_kafka/defaults/main.yml` |
| Elasticsearch | `roles/stub_elasticsearch/defaults/main.yml` |
| Grafana | `inventory/group_vars/grafana/vars.yml` (`grafana_version`) |
| Grafana Mimir | inherited from `indigo423.grafana` (`roles/mimir/defaults/main.yml` there); the collection pin is `requirements.yml` |
| Prometheus JMX Exporter | `roles/prom_jmx_exporter/defaults/main.yml` (`prom_jmx_exporter_version`) |
| External collections | `requirements.yml` |

`make check-urls` resolves the download URLs composed in this collection's own role defaults.
Mimir's is not among them since `stub_mimir` delegated its install: the URL is composed in `indigo423.grafana`'s `mimir` role from its pinned version, and that fork's weekly version tracker and role tests are what verify it.
A Mimir version bump therefore reaches this collection through the `indigo423.grafana` pin in `requirements.yml`, not through a URL here.

## Cutting a release

Releases are created from `main` after all intended changes have merged. The repository's branch protection forbids pushing to `main` directly — every change must arrive via a reviewed pull request.

1. **Land the release-prep PR.** Before tagging, `main` must already contain the `galaxy.yml` version bump and a matching `CHANGELOG.md` entry — see [Per-release: bump `galaxy.yml` and update `CHANGELOG.md`](#per-release-bump-galaxyyml-and-update-changelogmd). The `galaxy-release.yml` workflow refuses to publish if `galaxy.yml`'s `version:` field at the tagged commit doesn't match the tag (minus the `v` prefix). Confirm `main` is at the intended commit:

   ```bash
   git checkout main
   git pull --ff-only
   grep '^version:' galaxy.yml          # must read X.Y.Z (no leading v)
   gh pr list --state merged --base main -L 10   # sanity-check what's in
   ```

2. **Review commits since the previous tag.** Conventional Commit prefixes drive the release-note grouping.

   ```bash
   git log --oneline --no-merges $(git describe --tags --abbrev=0)..HEAD
   ```

3. **Decide the version bump** (MAJOR / MINOR / PATCH) using the rules above.

4. **Create the GitHub release.** This both creates the tag at `main`'s HEAD and publishes the release notes. Write the notes with the template in the next section.

   ```bash
   gh release create vX.Y.Z \
     --target "$(git rev-parse origin/main)" \
     --title vX.Y.Z \
     --notes-file release-notes.md
   ```

   Pass `--draft` first if you want to review on github.com before publishing.

5. **Verify** the tag appears in `git tag --sort=-creatordate | head` and the release page renders correctly.

## Release notes template

Every release uses this structure.
Sections keep this order, and a section with no entries is dropped.
The last two sections are specific to this collection and are always present.

Classify every commit and merged PR since the last tag before writing:

| Signal | Section |
| --- | --- |
| `!` after the type, a `BREAKING CHANGE:` footer, or a removed or renamed variable, role or playbook | Breaking changes & deprecations |
| `feat` | New features & enhancements |
| A fix or dependency bump that names a CVE or GHSA id | Security & performance |
| `fix` | Bug fixes |
| `perf`, or a change with a measured improvement | Security & performance |
| `chore`, `ci`, `refactor`, `test`, `docs`, dependency bumps | Maintenance, when a contributor would notice it |

Rules for the entries:

- A breaking change names the exact variable, role or value, and shows a before-and-after snippet in the inventory format the user edits.
- A feature is titled by what the user gets, not by the flag that turns it on, and shows the variable or command that activates it.
- A bug fix states the symptom: `**[role]** Fixed issue where <trigger> caused <behaviour>.`
- A security entry carries the advisory id, its severity and the affected component.
- Dependency bumps share one line in Maintenance.
- Every entry ends with its PR, and the issue it closes when that number differs: `(#332, closes #326)`.
- The TL;DR is written last, one to three bullets, the breaking change first.
- GitHub gives release headings no anchors, so refer to a section by its name, not by a link.
- Thank outside contributors by name in a closing `## 🙏 Thanks` section.

```markdown
# vX.Y.Z (YYYY-MM-DD)

[Full changelog](https://github.com/opennms-forge/ansible-opennms/compare/vPREV...vX.Y.Z)

**TL;DR**

- <Theme 1, one sentence, the user outcome. Point to "⬆️ Upgrading from vPREV" when the first run needs action.>
- <Theme 2>
- <Theme 3>

## ❤️‍🔥 Breaking changes & deprecations

### <Exact variable, role or value> <removed / renamed / now refused / new default>

<What changed, and what happens on the first run without the migration.> (#PR, closes #issue)

Before:

~~~yaml
<old inventory>
~~~

After:

~~~yaml
<new inventory>
~~~

## 🚀 New features & enhancements

### <Outcome the user gets>

<Problem it solves, one sentence. How to turn it on, one sentence.> (#PR, closes #issue)

~~~yaml
<variable, command or output that shows it>
~~~

## 🐛 Bug fixes

- **[<role>]** Fixed issue where <trigger> caused <behaviour>. (#PR, closes #issue)

## 👮 Security & performance

- **<CVE or GHSA id>, <Low / Medium / High / Critical>:** <affected component and scope>. <What the fix does.> (#PR)
- **Performance:** <before and after, with the workload>. (#PR)

## 🧼 Maintenance & under the hood

- <CI, tests, refactoring: one line each, only when a contributor would notice.> (#PR)
- Dependency updates: <name version>, <name version> (#PR, #PR)

## 📦 Component versions

| Component | Version |
| --- | --- |
| OpenNMS Horizon | X.Y.Z (minimum X.Y.Z) |
| PostgreSQL | X |
| Apache Kafka (KRaft) | X.Y.Z |
| OpenJDK | <version per component> |
| Grafana | X.Y.Z |
| Elasticsearch | X.Y.Z |
| Grafana Mimir | X.Y.Z |
| VictoriaMetrics | X.Y.Z |
| Prometheus JMX Exporter | X.Y.Z |
| OpenNMS Prometheus remote-write plugin | X.Y.Z |
| Pyroscope Java agent | X.Y.Z |
| Grafana Pyroscope (server) | X.Y.Z |

<"Changed since vPREV: <component> <old> to <new>, ..." or "No component changed since vPREV.">

## ⬆️ Upgrading from vPREV

<Concrete steps. If a re-run of the playbook is sufficient, say so. List what to check before the first run, then the exact commands, including manual steps such as dpkg recovery or config migration.>

~~~bash
ansible-playbook -i inventory/opennms-stack.yml opennms-playbook.yml
~~~
```

[v0.19.0](https://github.com/opennms-forge/ansible-opennms/releases/tag/v0.19.0) is a filled example.

## Ansible Galaxy publishing

The collection is published to Ansible Galaxy as **`indigo423.opennms`**. Publication happens automatically when a GitHub release is published, via `.github/workflows/galaxy-release.yml`.

### One-time prerequisites

1. **Namespace ownership.** The `indigo423` namespace on https://galaxy.ansible.com must be owned (or co-owned) by the account that generates the API token. New collaborators are added via the *Namespaces* page on galaxy.ansible.com.
2. **API token.** Generate a token at https://galaxy.ansible.com/me/preferences (Preferences → API Key) and store it as the `ANSIBLE_GALAXY_API_KEY` secret under *Settings → Secrets and variables → Actions* for the repo. The token belongs to the user; if it rotates, update the secret.

### Per-release: bump `galaxy.yml` and update `CHANGELOG.md`

Before tagging a release, two files must be updated in the same PR that bumps role defaults:

1. **`galaxy.yml`** — set `version:` to match the intended tag (without the `v` prefix):

   ```yaml
   # galaxy.yml
   version: 0.4.0   # matches the upcoming v0.4.0 tag
   ```

   The release workflow verifies `galaxy.yml`'s `version` equals `<release-tag>` minus the `v` and fails the build otherwise — this guard catches forgotten bumps before the artifact ships.

2. **`CHANGELOG.md`** — add a new `## [X.Y.Z] - YYYY-MM-DD` section at the top with short entries grouped by [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) categories (`Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`, `Security`). Update the link-reference list at the bottom. The file is required by the `galaxy[no-changelog]` ansible-lint rule and is shipped inside the published artifact.

### Release flow with Galaxy

1. Open a PR with all role-default bumps **and** the `galaxy.yml` version bump.
2. Merge to `main`.
3. Create the GitHub release at `main` HEAD (see *Cutting a release* above). The `galaxy-release` workflow fires on the `release: published` event. It runs the same quality gates as pull requests (`quality-gates.yml`) and publishes nothing if one fails. It then runs the version-match check, builds the collection (`ansible-galaxy collection build`), records SLSA build provenance for the tarball, publishes it to Galaxy, and attaches the same tarball to the GitHub release.
4. Verify the new version appears at https://galaxy.ansible.com/ui/repo/published/indigo423/opennms/ within a couple of minutes, and that the tarball is attached to the release.

### Verifying a published tarball

Every tarball the workflow publishes carries a build provenance attestation, signed with the workflow's OIDC identity and stored in the repository's attestation log. Galaxy serves the uploaded bytes unchanged, so the check works on a download from Galaxy or from the GitHub release:

```bash
curl -sLo indigo423-opennms-X.Y.Z.tar.gz \
  "https://galaxy.ansible.com/api/v3/plugin/ansible/content/published/collections/artifacts/indigo423-opennms-X.Y.Z.tar.gz"
gh attestation verify indigo423-opennms-X.Y.Z.tar.gz --repo opennms-forge/ansible-opennms
```

A passing verification proves the file was built by `.github/workflows/galaxy-release.yml` in this repository from the commit the attestation names. It does not sign the Galaxy listing itself; Galaxy has no signature slot for collections.

### Republishing or recovering a failed run

- **CI failed mid-publish (or before the release existed):** edit the GitHub release and click *Publish release* again — this re-fires `release: published` and re-runs the workflow.
- **`galaxy.yml` version doesn't match the tag** (the bump was forgotten): the safe path is **forward-only** — cut the next patch version. Bump `galaxy.yml` and `CHANGELOG.md` on a new PR, merge, then tag and release `vX.Y.(Z+1)`. The failed `vX.Y.Z` release stays in place (delete it on GitHub if you want, but don't rewrite the tag — it's published state). Rewriting a tag is only acceptable when it's minutes old and you can confirm no consumer fetched it; in that narrow case:

  ```bash
  gh release delete vX.Y.Z --yes
  git push origin :refs/tags/vX.Y.Z
  git tag -d vX.Y.Z
  # fix galaxy.yml + CHANGELOG.md on a PR, merge, then re-tag and re-release.
  ```

- **Manual fallback** (e.g., to backfill a tag from before this workflow existed):

  ```bash
  ansible-galaxy collection build --output-path dist/
  ansible-galaxy collection publish \
    --token "${ANSIBLE_GALAXY_API_KEY}" \
    dist/indigo423-opennms-*.tar.gz
  ```

  Run from a clean checkout of the exact tag you want to ship.

### What gets published

`ansible-galaxy collection build` reads `galaxy.yml` and respects the `build_ignore` list there. The published artifact intentionally excludes:

- `inventory/` — deployment harness, not consumable by collection users.
- `CLAUDE.md`, `RELEASING.md` — project-internal docs.

The repo's root-level playbooks (`opennms-playbook.yml`, `site.yml`, `hzn-*-deployment.yml`) are currently included as-is. If the collection should expose playbooks via FQCN (e.g., `indigo423.opennms.opennms`), they need to be moved into a `playbooks/` directory in a future PR — this is intentionally out of scope for the initial Galaxy enablement.
