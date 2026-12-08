# Releasing MysticalAgriculture-Sunrise on the Sunrise mod registry

Prepared on `lane/s6-release`. **Nothing here has been run that publishes**: no tag, no remote, no push, no
registry issue. Steps marked **[owner]** are for the repository owner only; nothing else may do them.

## What is already in the repo

- `.github/workflows/sunrise-release.yml`: the caller workflow. It runs on `v*` tags and calls
  `sunrise-org/sunrise-mods/.github/workflows/release.yml@release-v1` with `path: .`. `cargo sunrise-mod release`
  rewrites it, so edits to it are replaced.
- `page.toml` (summary, description, categories) and `icon.png` (a copy of the mod's own `textures/item/inferium_essence.png`).
- `CHANGELOG.md` with the `0.1.0-alpha.1` section; edit it to the released version before the release.
- `[package] exclude` in `Cargo.toml` keeps `docs/`, `tests/` and `tools/` out of the `.smod`; `LICENSE` and
  `LICENSE-NOTICE.md` must stay in it (`docs/licence-notes.md` in the coordination checkout has the rules).
- Pin: game 26.3 on Sunrise Dev `814d486a73389a36d02a4e5b1e04e43edd13a439`.

## Before any release (local, read-only)

1. `cargo sunrise-mod check`: no warning about `icon.png` or `page.toml`.
2. `tools/name-gate.sh` exits 0.
3. `tools/licence-gate.sh` exits 0 (add `--smod <built .smod>` once built).
4. Pre-release SemVer: the first version is `0.1.0-alpha.1`. The tag `v<version>` must not already exist.

## Steps **[owner]**

1. **Create the repository** `Nugwa628/MysticalAgriculture-Sunrise` (decision D9: public, created at first ship, with no prior notice to
   the upstream holders; MIT requires none). Enable GitHub Actions on it. Add it as the `origin` remote. **[owner]**
2. **Register once.** Open a "Register a repository" issue on `sunrise-org/sunrise-mods` (or use
   <https://playsunrise.net/mods/submit>) naming `https://github.com/Nugwa628/MysticalAgriculture-Sunrise`, and wait for the registration pull
   request to merge. **[owner]**
3. **Ship gate:** `tools/gate.sh --ship` from the coordination checkout, with the built `.smod`. **[owner]**
4. **Dry run:** `cargo sunrise-mod release 0.1.0-alpha.1 --check` (changes nothing). **[owner]**
5. **Release:** `cargo sunrise-mod release 0.1.0-alpha.1`. It refreshes the caller, commits the version bump, pushes
   the branch, then pushes the tag `v0.1.0-alpha.1`. The shared workflow builds the `.smod` and the page bundle,
   attests them and publishes a GitHub release. **[owner]**
6. The registry bot opens one release pull request for the newest published release and runs hash, attestation,
   scan and build checks; a reviewer then approves.

## Rules that will matter

- **DCO.** Every commit on a registry pull request you make by hand needs `Signed-off-by` (`git commit -s`), or the
  `dco` check fails.
- **Scanner bar.** Run the registry scanner locally on the unpacked `.smod` first; `Hard failures: None.` is the bar.
  It accepts only `.sunrise/sdk/api/crates/sunrise-mod-api` as a path dependency under `.sunrise/sdk`.
- **Never re-tag a failed scan.** If a release fails the scan, fix it and release the next version
  (`0.1.0-alpha.2`); do not move or reuse the tag.
- The repository ID is the repo's own; the watcher follows the ID. Actions must be on, the repo public, the tag new.
- Native mods ship source and `Cargo.lock`; the launcher builds them on the player's computer.
- Mod policy: no Minecraft files or assets, and no tables or values generated from them. `tools/licence-gate.sh`
  hash-audits every tracked file (and, by default, git history) against the pinned client resources.
