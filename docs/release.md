# Release

Oncast's Developer ID build and notarization procedure is in [FORK.md](../FORK.md).
Oncast releases use `oncast-vMAJOR.MINOR.PATCH` tags on `gityeop/tinycast`, with matching app versions
and Developer ID signed DMG and ZIP assets. ZIPs power the in-app updater starting in 0.1.1.
The local DMG command below packages Oncast; the remaining release channels describe upstream Tinycast.

## Oncast license and source delivery

The app bundles LICENSE (AGPL-3.0-or-later), SOURCE_CODE.md, NOTICE.md and the Excalidraw third-party
license file. About has links to these documents. Do not replace the AGPL terms with a restrictive EULA.

`script/build_release.sh` generates the Xcode project, snapshots the current source, then builds the app.
It writes `Oncast-source-<git-tree-id>.tar.gz` and a `.sha256` file into `build/release/`. The snapshot
includes tracked files and non-ignored new files, so local changes such as the embedded editor are
included. It uses a temporary Git index and leaves the real staging area unchanged. Build output,
node_modules and ignored local files are excluded. Do not place private files in tracked or non-ignored
source paths, and do not edit the source while the release build is running.

For a separate local build, generate the project and create its source archive immediately before
building, without editing files between the two steps:

```sh
xcodegen generate
./Scripts/package-source.sh build/source
# Build the app from this same working tree; see FORK.md.
```

Extracting the archive gives an `Oncast-source/` folder. Follow its FORK.md to build the app. The
generated editor resources are included; rebuilding those resources uses the pinned npm dependencies
and instructions in Scripts/excalidraw/README.md.

Before publishing, inspect the source archive, verify its checksum with `shasum -a 256 -c <file>.sha256`,
and attach both files to the same release as the DMG and app ZIP. Include a direct source-archive link
in the approved release notes. Keep the archive available while offering the binary. A link to the
repository's current branch, or GitHub's automatically generated source archive for an older commit,
does not identify a working-tree build's matching source. Source archives use `.tar.gz` because the
Oncast updater treats `.zip` release assets as app updates.

This procedure prepares local artifacts. Uploading source, publishing a release and replacing the
installed app are separate actions.

Starting in 0.2.1 the API Keys extension ships inside the app, in `Resources/BundledExtensions/`, and
Oncast installs or updates it on its own once extensions are enabled; see
[Bundled extensions](features/extensions.md#bundled-extensions). Its signed and notarized
`OncastKeychain.app` stores keys in iCloud Keychain, so they sync between Macs signed in to the same
Apple Account, and it asks for macOS authentication before reading a key. No user keys belong in the
bundle. Releases up to 0.2.0 attached it separately as `Oncast-API-Keys-<version>-arm64.tar.gz`; a
release may keep attaching that archive for older apps. Keep extension archives in `.tar.gz` format:
the app updater considers `.zip` assets to be app updates.

How a build reaches a user. The local development loop is in [development.md](development.md);
the signing identity itself is in [signing.md](signing.md).

## Packaging a DMG locally

```sh
./Scripts/build-dmg.sh            # -> build/Oncast-<version>.dmg (version from project.yml)
./Scripts/build-dmg.sh 0.5.7      # -> build/Oncast-0.5.7.dmg
```

It builds a Release `Oncast.app` signed with `Tinycast Self-Signed` and packs it with an
`/Applications` symlink. Official per-channel releases are built by CI, below.

## Signing & Gatekeeper

Both local builds and CI releases sign with the same stable `Tinycast Self-Signed` identity, not an
Apple Developer ID — so macOS quarantines a directly-downloaded DMG. The Homebrew cask strips that
automatically; direct downloaders run `xattr -dr com.apple.quarantine "…/Tinycast.app"` once. Full
details in [signing.md](signing.md).

## How the in-app updater consumes a release

Every release publishes two assets from one build: `Tinycast-<version>.dmg`, which people download by
hand and which the cask installs, and `Tinycast-<version>.zip`, which the in-app updater installs. The
zip is produced with `ditto -c -k --keepParent --sequesterRsrc` — the only zip that leaves the code
signature verifiable, which matters because the updater refuses any bundle whose signature does not
prove it is ours.

A stable release publishes two more from the `universal` job, `Tinycast-Universal-<version>.dmg` and
`.zip`, built from the same commit at the same version and bundle id but with both slices. They are
uploaded *after* the thin pair, which keeps the thin zip first in the asset list so builds predating
architecture-aware selection keep choosing it.

Three things a release must keep true, or the updater skips it:

- **It carries a `.zip` asset this Mac can run.** A DMG-only release is not installable and is not
  offered, and an Intel build is offered nothing rather than a thin arm64 zip.
- **The tag parses as `vMAJOR.MINOR.PATCH` or `vMAJOR.MINOR.PATCH-beta.N`,** and agrees with the
  `prerelease` flag. A tag of any other shape is treated as mis-published and skipped.
- **It is not a draft.**

**Both casks declare `auto_updates true`.** That is Homebrew's flag for an app that manages its own
version, and it is what keeps `brew update && brew upgrade` from fighting an app that updated itself:
brew never reports Tinycast outdated, never re-downloads it, and never rolls a self-updated copy back.
Removing that line would reintroduce exactly those three problems. See
[features/updates.md](features/updates.md).

## Pull request review

There is no CI workflow. CodeRabbit reviews every PR against `.coderabbit.yaml`: it runs SwiftLint
with `.swiftlint.yml`, annotates the diff and applies the pre-merge checks. It is a reviewer, not a
gate — it neither runs the harnesses nor builds the app, so the whole bar in
[testing.md](testing.md#definition-of-done) is run locally before a PR is opened.

## Releasing

`.github/workflows/release.yml` builds and publishes a DMG from GitHub Actions, no local machine
needed. Run it from the **Actions** tab (`Release` → **Run workflow**) and pick:

- **channel** — `beta` or `stable`. Each builds a distinct app (`Tinycast Beta.app` / `Tinycast.app`)
  with its own bundle id, alongside the local `Tinycast Dev.app`. Beta gets an auto-incrementing
  `-beta.N` suffix (`N` = the Actions run number) so re-running never collides; stable ships the
  version as-is.
- **version** — base semver, e.g. `0.2.0`.

It builds on a `macos-26` runner with Xcode 26 and publishes a GitHub Release tagged
`v<full-version>` with a versioned DMG and zip asset, marked prerelease for beta. On success it also
bumps the matching cask in the tap and announces the release on Discord.

A stable run then fans out to a second job, `universal`, which rebuilds the same commit with
`ARCHS="arm64 x86_64"` and attaches `Tinycast-Universal-<version>.dmg` / `.zip` to the release the
first job created, then bumps `tinycast-universal`. macOS 26 is the last release that boots on Intel,
and those Macs need both slices. Both jobs pin `ARCHS` explicitly and assert the slices on *every*
shipping binary — the app and the bundled `ClipboardTextHelper`: trusting `ARCHS_STANDARD` is what
shipped a thin arm64 build to Intel users once already, and it also keeps the Apple silicon download
from silently gaining a slice it never needs. A thin helper inside a universal app is the quiet form
of the same bug: the app boots on Intel and only clipboard OCR stops working.

### Release notes

`Scripts/release-notes.sh` composes the release body, and CI runs it just before `gh release create`.
It is safe to run by hand against any tag — it only reads:

```sh
CHANNEL=beta TAG=v0.9.13-beta.61 ./Scripts/release-notes.sh /tmp/body.md /tmp/discord.md
```

The changelog itself comes from GitHub's own release-notes API, which lists every merged PR with its
author and number — so contributors are credited without anyone maintaining a `CHANGELOG.md`, and
without Conventional Commits. **Nothing is ever committed to this repo**: the tag is created
server-side by `gh release create`, and no release, bot or version-bump commit exists.

Two details the script exists for:

- **The previous tag is picked per channel.** Beta and stable tags interleave on `main` — the same
  commit can carry both — so "the previous release" is only ever right within one channel. A stable
  release therefore spans every beta since the last stable.
- **The body is split by `<!-- tinycast:install -->`.** Everything above it is the changelog;
  everything below is the Homebrew and quarantine text, which only a download page needs. The update
  window cuts at that marker — see [features/updates.md](features/updates.md). Full PR URLs are
  shortened to `#304`, which still autolinks on the web and fits a 460pt window.

The Discord announcement carries the same changelog, truncated to fit Discord's component limit, and
pings `@everyone`.

### Homebrew tap automation

Each job's final step rewrites the `version` + `sha256` of its cask (`tinycast`, `tinycast@beta` or
`tinycast-universal`) in the [`homebrew-tinycast`](https://github.com/abue-ammar/homebrew-tinycast) tap
and pushes. It needs a `HOMEBREW_TAP_TOKEN` repo secret — a fine-grained PAT with **Contents:
read/write** on the tap repo. Without the secret the step logs a warning and skips; the release still
publishes. The `sed` is anchored to `^  version` / `^  sha256`, so a cask's two-space indent on those
lines is load-bearing.

Both stable casks install `Tinycast.app` under `com.tinycast.app`, so they `conflicts_with` one
another and Homebrew routes each Mac by `depends_on`: `tinycast` requires `arch: :arm64`, and
`tinycast-universal` takes the Intel Macs.
