# flutter-ship

Build a Flutter app and upload it to **TestFlight / App Store** and **Google Play**
from the terminal — one command per store, run from anywhere inside the project.
No Xcode, no Android Studio, no Fastlane lanes to write.

```bash
testflight-myapp     # build the iOS app and upload it to TestFlight
playstore-myapp      # build the Android App Bundle and upload it to Google Play
```

It builds your project **exactly as it is on disk** (uncommitted changes
included), picks the next version/build number automatically, shows a live
progress bar, and uploads. It is built for a shared "build Mac", so several
App Store Connect and Google Play accounts can live side by side.

> **Moving the build to a new Mac?** Follow [NEW-MAC.md](NEW-MAC.md) step by step.

## Contents

| Tool | What it does |
|------|--------------|
| `testflight` | Build a Flutter iOS app and upload it to TestFlight / App Store. |
| `playstore`  | Build a Flutter Android app and upload an AAB to Google Play (or an APK to cloud storage). |
| `tf-account` | Helper to create/update/delete App Store Connect account files. |
| `testflight-runner-setup` | Register this Mac as a GitHub Actions self-hosted runner. |
| `testflight-runner` | Turn the runner on/off so builds triggered from GitHub run here. |
| `examples/store-builds.yml` | The central GitHub Actions workflow that builds any repo on the runner. |

## Requirements

- **macOS** (both scripts use macOS/BSD tools; `testflight` needs Xcode).
- **Flutter** on your `PATH`.
- `testflight`: Xcode command-line tools (`xcodebuild`, `pod`), an Apple
  Developer account.
- `playstore`: **Fastlane** (`brew install fastlane`), and **rclone**
  (`brew install rclone`) only if you use `--apk` or `--drive` uploads.

## Install

```bash
git clone https://github.com/akddah/flutter-ship.git
cd flutter-ship
./install.sh
```

This installs `testflight`, `playstore` and `tf-account` into `~/.local/bin`
(use `PREFIX=/usr/local ./install.sh` for a system-wide install). Make sure the
install directory is on your `PATH`. Uninstall with `./install.sh --uninstall`.

---

## Apple — TestFlight / App Store

### 1. Add an App Store Connect account

Create an **App Store Connect API key** (App Store Connect → Users and Access →
Integrations → Keys). You get a Key ID, an Issuer ID, and a one-time
`AuthKey_XXXX.p8` download.

Then register it as an account with `tf-account` (stores the key base64-encoded,
so no loose `.p8` is left lying around):

```bash
tf-account add myapp \
  --issuer <ISSUER_ID> \
  --team   <TEAM_ID> \
  --p8     ~/Downloads/AuthKey_XXXXXXXXXX.p8
# --key-id is read automatically from the AuthKey_<KEYID>.p8 filename
```

This writes `~/.config/testflight/accounts/myapp.env`. You can also write that
file by hand — see **Account file formats** below.

### 2. Create the per-account command

```bash
testflight --link        # creates a `testflight-<account>` command per account
testflight --accounts    # list the accounts
```

### 3. Upload

Run from anywhere inside the Flutter project:

```bash
testflight-myapp                       # build + upload with that account
testflight                             # use the account already set in Xcode
testflight-myapp --no-upload           # build the .ipa only
testflight-myapp --ref origin/stg      # build a git branch instead of the working tree
testflight-myapp --version 1.4.0 --build 140      # force exact version / build number
testflight-myapp --dart-define=API=https://...    # passed to flutter (repeatable)
testflight-myapp --team ABCDE12345 --bundle com.x.y   # overrides
```

**Version handling:** the version and build number are the ones in
`pubspec.yaml` (`1.4.0+12` → 1.4.0 (12)), as written: nothing is looked up on
the App Store or raised by itself (`--version` / `--build` override them). If
Apple rejects them (version already released or closed, build number used),
the build fails and says which one to raise. After upload, Apple processes the
build (~5–15 min) and internal testers get it.

---

## Google — Google Play

### 1. Add the Google key (one for everything)

One Google Cloud **service account** uploads everything: every Google Play
developer account that invited its email, and Google Drive. Create it, download
its JSON key, then:

```bash
mkdir -p ~/.config/playstore
# PLAY_JSON_BASE64 = the service-account JSON, base64-encoded:
printf 'PLAY_JSON_BASE64=%s\n' "$(base64 -i ~/Downloads/play-service-account.json | tr -d '\n')" \
  > ~/.config/playstore/google.env
chmod 600 ~/.config/playstore/google.env
```

In each Play Console (Users and permissions), invite the service account's email
with *Release apps to testing tracks* / *Release to production*.

`playstore` then works on its own; `playstore-<anything>` works too and uses the
same key, unless `~/.config/playstore/accounts/<anything>.env` exists (a
different key for that account, rarely needed; `playstore --link` makes the
commands).

### 2. Signing (upload keystore)

- If the project has `android/key.properties` + keystore, it is used as-is.
- Otherwise keep the app's upload keystore on this Mac, one per package name:

```bash
playstore --add-keystore com.example.myapp ~/path/upload-keystore.jks
# prompts for the key alias and passwords; stored base64 under
# ~/.config/playstore/keystores/<package>.env
```

### 3. Upload

```bash
playstore                              # build AAB + upload to the production track, rolled out
playstore --track internal             # internal | alpha | beta | production
playstore --draft                      # upload without releasing (review waits for you)
playstore --version 1.4.0 --build 140  # force version / version code
playstore --dart-define=mode=dev       # passed to flutter (repeatable)
playstore --no-upload                  # build the .aab only
playstore --apk                        # a release APK uploaded to OneDrive (see below)
playstore --drive <folder-id>          # a release APK uploaded to a Google Drive folder
```

> **"Only releases with status draft may be created on draft app"**: the app
> was never published on Google Play. Upload with `--draft`, finish the app's
> setup in Play Console and send that release for review by hand; normal
> uploads work after the first publish.

**Version handling:** version name comes from `pubspec.yaml`; the version code
is one above the highest code across all Play tracks. A code Play already saw is
bumped and retried automatically.

> **First upload of a brand-new app** must be done once by hand in the Play
> Console before the API will accept uploads.

#### `--apk` cloud uploads (optional)

`--apk` builds a release APK and pushes it to a cloud folder via rclone (handy
for sharing a build without a Play account). Configure once in
`~/.config/playstore/apk.env`:

```bash
APK_REMOTE=onedrive:Applications/auto-upload
# optional: also post the link to Slack
SLACK_BOT_TOKEN=xoxb-...
SLACK_CHANNEL=C0123456789
```

The `onedrive` remote is made once with
`rclone config create onedrive onedrive drive_type=business`, signed in as the
company's Microsoft account (OneDrive does not take Google's service account).
The file is `<project>.apk`; a new build replaces it, so its link stays the same.

#### `--drive <folder-id>` (optional)

Uploads `<project>.apk` to a Google Drive folder with the same key
(`google.env`), through rclone. Before the first upload:

- the folder must be in a **Shared Drive** (a service account has no storage of
  its own, so Google refuses uploads to someone's My Drive);
- give the service account's email edit access to the folder;
- enable the **Google Drive API** in the service account's Google Cloud project.

The folder ID is the last part of the folder's URL
(`drive.google.com/drive/folders/<folder-id>`). The share link is printed.

#### Older projects and new Flutter versions

A new Flutter refuses projects pinned to an older Kotlin / Android Gradle Plugin /
Gradle. In the build copy only (the repo is never changed), `playstore`:

- raises them to the minimum the installed Flutter accepts (read from Flutter's
  `DependencyVersionChecker.kt`);
- allows the old `android {}` / `kotlinOptions` DSL of `.kts` build scripts, which
  AGP 9 reports as errors, by adding `@file:Suppress("DEPRECATION", "DEPRECATION_ERROR")`;
- removes Gradle downloads that stopped half-way (`zip END header not found`);
- uses a complete Gradle already on the Mac when the wrapper's isn't there.

Builds also post a macOS notification whose text starts with the repo's name.

---

## Monorepos

When several apps share one repo (for example `apps/delivery`, `apps/supervisor` and
`packages/core`), run `testflight` or `playstore` from inside the app's folder:

```bash
cd apps/delivery && testflight-<account>
cd apps/supervisor && playstore --apk
```

Both commands look for the nearest folder above you that has a `pubspec.yaml` and an
`ios/` or `android/app` folder. They copy the whole repo, so path dependencies such as
`../../packages/core` still work. A monorepo APK is named `<repo>-<app folder>.apk`, for
example `wsool-delivery.apk`.

## Run it from GitHub Actions (self-hosted runner)

You don't have to run these commands on your own laptop. Turn one Mac into a
**GitHub Actions self-hosted runner**, and a workflow can build and upload on
that Mac — triggered from the GitHub UI (or from an app like Team Lead Hub) with
no local checkout and nothing to run by hand. Because the runner **is** the Mac
that already holds the signing keys, the store accounts and the build cache, it
uploads directly.

The nice part: **your app repos need no workflow file of their own.** One
central "builds" repo holds a single workflow that takes the target repo as an
input, checks it out on the Mac, and runs `testflight-<account>` /
`playstore-<account>` there.

```
  GitHub (Run workflow ▶)                 Your build Mac (self-hosted runner)
  repo=owner/app, branch=main,  ───────►  git clone owner/app @ branch
  platform=ios, account=myapp             testflight-myapp   (build + upload)
                                          └─ keys & accounts already on the Mac
```

### 1. Turn the Mac into a runner

The runner registers at the **organization** level with the label `testflight`,
so every repo's workflow can build on it:

```bash
# gh must be signed in as an org admin with the admin:org scope:
#   gh auth refresh -h github.com -s admin:org
testflight-runner-setup --org <your-org>        # register + install the service
# or only for one (private) builds repo, so org members cannot start builds:
testflight-runner-setup --repo <owner>/<name>
```

With `--repo`, give the same `--repo <owner>/<name>` to `testflight-runner` (before
`on`/`off`/`status`), or set `TESTFLIGHT_RUNNER_ORG=<owner>/<name>` in `~/.zprofile`
to make it the default.

It is installed **not** to start at login (so builds never run unattended).
Turn it on and off by hand:

```bash
testflight-runner on        # start taking builds
testflight-runner status    # on/off, and whether a build is running
testflight-runner off       # stop (waits for a running build; --force to kill it)
testflight-runner-setup --remove   # unregister and uninstall (add --org/--repo)
```

`playstore` posts APK links to Slack when `apk.env` has the Slack settings;
`PLAYSTORE_NO_SLACK=1` skips it for one run (a workflow can set it per org).

> The default org is `3almya-flutter-team`; override it with `--org` or by
> exporting `TESTFLIGHT_RUNNER_ORG`.

### 2. Add the central workflow

Create one repo in your org (e.g. `store-builds`) and drop
[`examples/store-builds.yml`](examples/store-builds.yml) in
`.github/workflows/`. Add one secret, **`REPOS_TOKEN`** — a token that can read
your app repos (used to check them out on the Mac). The workflow:

- runs on `runs-on: [self-hosted, macOS, testflight]`, i.e. your Mac;
- takes inputs `repo`, `branch`, `platform` (`ios` / `android` / `apk`),
  `account`, `track`, `draft`, `version`, `build_number`, `dart_defines`
  (one `KEY=VALUE` per line; only the keys are logged);
- checks out the target app repo into `apps/<repo>` (kept between runs for a warm
  cache) and runs the matching command:
  - `ios` → `testflight-<account>`
  - `android` → `playstore-<account> --track <track> [--draft]`
  - `apk` → `playstore --apk`

### 3. Trigger a build

- **From GitHub:** Actions tab → *Store builds* → **Run workflow**, fill the
  inputs (repo, branch, platform, account…).
- **From the API / an app:** dispatch the workflow with those inputs
  (Team Lead Hub's *Releases → Upload build* does exactly this). The workflow's
  `::notice` / `::error` annotations report the version, the build commit, and
  any failure reason back to the caller.

If the runner is **off**, the build simply waits in GitHub's queue (up to 24h)
until you run `testflight-runner on`.

## Account file formats

If you prefer to write the account files yourself instead of using the helpers:

**`~/.config/testflight/accounts/<name>.env`**
```env
ASC_KEY_ID=XXXXXXXXXX
ASC_ISSUER_ID=00000000-0000-0000-0000-000000000000
TEAM_ID=XXXXXXXXXX
ASC_KEY_P8_BASE64=<base64 of AuthKey_XXXX.p8>
# or, instead of the base64 line:
# ASC_KEY_PATH=$HOME/.appstoreconnect/private_keys/AuthKey_XXXXXXXXXX.p8
```

**`~/.config/playstore/google.env`** (and, rarely, `~/.config/playstore/accounts/<name>.env`)
```env
PLAY_JSON_BASE64=<base64 of the service-account JSON key>
```

**`~/.config/playstore/keystores/<package>.env`**
```env
KEYSTORE_BASE64=<base64 of the .jks>
KEYSTORE_PASSWORD=...
KEY_ALIAS=...
KEY_PASSWORD=...
```

Each file is created `0600` under your home directory. **Never commit these** —
the `.gitignore` already blocks `*.env` and `*.p8`.

## Built-in help

```bash
testflight --help
playstore  --help
tf-account --help
```

## Security

These tools read private signing keys that live under `~/.config` with
restrictive permissions. This repository ships only the tools, never any key or
account data. Keep your `~/.config/testflight` and `~/.config/playstore`
directories off version control.

## License

MIT — see [LICENSE](LICENSE).
