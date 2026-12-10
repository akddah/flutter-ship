# Setting up a new build Mac

This guide turns a fresh Mac into the team's **build Mac**: the machine that
builds the Flutter apps and uploads them to TestFlight, Google Play, OneDrive
and Google Drive, for builds started from Team Lead Hub (through GitHub Actions)
or by hand in the terminal.

It is written so that someone new to the setup (or Claude Code running on the
new Mac) can follow it from top to bottom. Do the steps in order and check
each one before moving on.

## How it works

```
Team Lead Hub ──(dispatch)──► GitHub Actions: workflow in the org's builds repo
                                   │  runs-on: [self-hosted, macOS, testflight]
                                   ▼
                         The build Mac (self-hosted runner)
                         clones the app repo, then runs
                         testflight-<account>   → TestFlight
                         playstore-<account>    → Google Play
                         playstore --apk        → OneDrive
```

- The hub never talks to the Mac directly. It starts the workflow
  ([examples/store-builds.yml](examples/store-builds.yml)) on GitHub, and
  GitHub sends the job to whichever Mac is registered as a runner with the
  label `testflight`. **Moving to a new Mac means registering the new Mac as
  the runner and unregistering the old one.** Nothing changes in the hub or in
  the app repos.
- All keys live on the Mac under `~/.config`, never in git.

## What stays on the old Mac and what moves

| Item | Where (old Mac) | How it moves |
|------|-----------------|--------------|
| The scripts | `~/.local/bin` | Installed again from this repo (`./install.sh`) |
| App Store Connect accounts | `~/.config/testflight/accounts/*.env` | **Copied by hand** (AirDrop / USB) |
| Google service-account key | `~/.config/playstore/google.env` | **Copied by hand** |
| OneDrive folder + Slack settings | `~/.config/playstore/apk.env` | **Copied by hand** |
| Last uploaded version codes | `~/.config/playstore/version-codes/` | **Copied by hand** (avoids reusing a code Play already saw on a draft) |
| Upload keystores (if any) | `~/.config/playstore/keystores/` | **Copied by hand** |
| OneDrive sign-in | `~/.config/rclone/rclone.conf` | **Copied by hand**, or signed in again (step 6) |
| Apple distribution certificates | Keychain (login) | Optional: export as `.p12` and import (step 5) |
| GitHub runner | `~/actions-runner` | **Not copied**: registered again (step 8) |
| Gradle / Pods / build caches | `~/.gradle`, `~/Library/Caches/...` | Not copied: rebuilt on the first builds |

> **Never** paste keys into a chat, an issue or a commit, and never commit
> anything from `~/.config`. This repository is public.

## 1. Install the tools

```bash
# Xcode from the App Store, open it once, accept the license, install the iOS platform.
xcode-select --install
sudo xcodebuild -license accept

# Homebrew (https://brew.sh), then:
brew install fastlane rclone gh cocoapods git

# Flutter (same channel as the old Mac: stable). Put it on the PATH in ~/.zshrc:
#   export PATH="$PATH:$HOME/Development/flutter/bin"
# Android Studio (it brings the Android SDK and a JDK), then in it:
#   SDK Manager → install the latest platform, build-tools, cmdline-tools, NDK.
flutter doctor --android-licenses
flutter doctor           # everything for iOS and Android must be green
```

Also add `~/.local/bin` to the PATH in `~/.zshrc`:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

## 2. Install the scripts

```bash
git clone https://github.com/akddah/flutter-ship.git
cd flutter-ship
./install.sh
```

Check: `testflight --help`, `playstore --help` and `tf-account --help` print their help.

## 3. Copy the keys from the old Mac

On the **old** Mac, make one archive of the key folders and move it by AirDrop or
USB (not through the internet, not through chat):

```bash
cd ~ && tar czf ~/Desktop/build-mac-keys.tgz \
  .config/testflight .config/playstore .config/rclone/rclone.conf
```

On the **new** Mac:

```bash
cd ~ && tar xzf ~/Downloads/build-mac-keys.tgz
chmod 700 ~/.config/testflight ~/.config/playstore
chmod 600 ~/.config/testflight/accounts/*.env ~/.config/playstore/*.env
rm ~/Downloads/build-mac-keys.tgz     # and delete the copy on the old Mac's Desktop
```

Rules for these files (keep them):

- App Store Connect keys are stored **base64 inside the `.env`**
  (`ASC_KEY_P8_BASE64=`), never as loose `.p8` files. Add new ones with
  `tf-account add <name> --issuer … --team … --p8 AuthKey_XXXX.p8`, then delete the `.p8`.
- One Google service account uploads to every Play developer account, Drive and
  everything Google: its key is `~/.config/playstore/google.env`
  (`PLAY_JSON_BASE64=`). Only iOS needs a file per company.
- **Back up a key file before editing it** (`cp f f.bak-$(date +%Y%m%d%H%M%S)`), and
  check it after the edit. A careless edit once erased the Google key.

Then make the per-account commands:

```bash
testflight --link        # testflight-<account> for each .env
testflight --accounts
playstore --link         # playstore-<account> commands
```

The workflow calls `playstore-<account>` for Android (default account in the hub:
`alalmiya`); every such command uses `google.env` unless a file for that account
exists in `~/.config/playstore/accounts/`.

## 4. Check the Google and Apple keys

```bash
# Google: the key decodes and is a service account
. ~/.config/playstore/google.env && printf '%s' "$PLAY_JSON_BASE64" | base64 --decode | grep -o '"client_email": *"[^"]*"'

# Apple: build an app without uploading (from inside any app repo)
testflight-<account> --no-upload
```

## 5. Apple signing certificates (optional but recommended)

`testflight-<account>` signs automatically with the account's API key, and Xcode
can create a new **Apple Distribution** certificate when the Mac has none. Apple
allows only a few per team, so it is cleaner to move the existing ones:

- On the old Mac: Keychain Access → login → My Certificates → select the
  "Apple Distribution: …" certificates → Export → `.p12` with a password.
- On the new Mac: double-click each `.p12` and enter the password.

## 6. OneDrive (for `--apk`)

If `rclone.conf` was copied in step 3, check it:

```bash
rclone lsd onedrive:Applications
```

Otherwise sign in again (a browser opens; use the company's Microsoft account):

```bash
rclone config create onedrive onedrive drive_type=business
```

`~/.config/playstore/apk.env` holds `APK_REMOTE=onedrive:Applications/auto-upload`
and, optionally, `SLACK_BOT_TOKEN` / `SLACK_CHANNEL`.

## 7. Try a local build (no upload)

From inside an Android app repo and an iOS app repo:

```bash
playstore --no-upload
testflight-<account> --no-upload
```

Both must end with `✓ Done`. The first Android build downloads Gradle and the
dependencies, so it is slow.

## 8. Move the GitHub runner

On the **new** Mac (gh must be signed in as an admin of the organization):

```bash
gh auth login
gh auth refresh -h github.com -s admin:org
testflight-runner-setup                 # registers this Mac (org 3almya-flutter-team)
testflight-runner on
testflight-runner status
```

On the **old** Mac, when the new one works:

```bash
testflight-runner off
testflight-runner-setup --remove        # unregisters and uninstalls the old runner
```

While both are registered and on, GitHub may send a build to either one, so
remove the old one as soon as the new one has done a successful build.

The runner does not start at login: after a restart run `testflight-runner on`.
Builds started while it is off wait in GitHub's queue (up to 24 hours).

## 9. End-to-end check from the hub

In Team Lead Hub, open a project → Store releases → Upload build:

1. an APK build (fastest check of Android, signing and OneDrive);
2. a TestFlight build;
3. a Google Play build (use the internal track or Draft for a first test).

Each must turn green in the hub, with the link or version shown.

## 10. Clean up the old Mac

When everything works on the new Mac, on the old one:

```bash
./install.sh --uninstall          # from a clone of this repo, or delete ~/.local/bin/{testflight,playstore,...}
rm -rf ~/.config/testflight ~/.config/playstore ~/actions-runner
```

## Known problems and fixes

| Error | Meaning | Fix |
|-------|---------|-----|
| `Only releases with status draft may be created on draft app` | The app was never published on Google Play | Upload with `--draft` (or Draft in the hub), finish the store listing in Play Console and send it for review by hand; later uploads work normally |
| `Script compilation errors … is deprecated` in `build.gradle.kts` | New Flutter forces AGP 9, which rejects the old DSL | Handled by `playstore` in the build copy; make sure the installed script is the latest from this repo |
| `zip END header not found` | A Gradle download stopped half-way | Handled by `playstore` (removes it); or delete that folder under `~/.gradle/wrapper/dists/` |
| Drive upload refused | Folder not shared with the service account, not in a Shared Drive, or Drive API off | See the `--drive` section in the README |
| Joya (or any app) build missing `.env` | The app's git-ignored `.env` is not in the repo the runner clones | Put the file in the app repo, or pass the values as dart-defines from the hub |
