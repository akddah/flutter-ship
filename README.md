# tf-account

A tiny CLI to manage **App Store Connect / TestFlight upload accounts** on a build Mac.

Each account is a single `.env` file at
`~/.config/testflight/accounts/<name>.env`, written in the exact format the
build/upload script expects:

```env
ASC_KEY_ID=XXXXXXXXXX
ASC_ISSUER_ID=00000000-0000-0000-0000-000000000000
TEAM_ID=XXXXXXXXXX
ASC_KEY_P8_BASE64=<base64 of your AuthKey_XXXX.p8>
```

The App Store Connect API key (`.p8`) is stored **base64-encoded inside the
`.env` file** — not as a loose `.p8` file. You only need the `.p8` on disk at
the moment you add the account.

## Install

```bash
git clone <your-repo-url> tf-account
cd tf-account
./install.sh
```

By default it installs to `~/.local/bin/tf-account`. To install system-wide:

```bash
PREFIX=/usr/local ./install.sh   # may require sudo
```

Make sure the install directory is on your `PATH` (the installer tells you if
it is not). Uninstall with `./install.sh --uninstall`.

> Requirements: `bash`, `base64` (both ship with macOS and Linux).

## Usage

```bash
# Add or update an account. Overwrites an existing account of the same name.
# The KEY_ID is read automatically from an AuthKey_<KEYID>.p8 filename.
tf-account add <name> --issuer <ISSUER_ID> --team <TEAM_ID> --p8 <path/AuthKey_XXXX.p8>

# Set the key id explicitly, or pass a base64 value instead of a file:
tf-account add <name> --key-id <KEY_ID> --issuer <ID> --team <ID> --p8-base64 <BASE64>

tf-account list              # list account names
tf-account show <name>       # show an account (secrets masked)
tf-account show <name> --raw # show full values
tf-account rm <name>         # delete an account (no error if missing)
tf-account rm --strict <name># delete, but fail if it does not exist
tf-account --help
```

### Example

```bash
tf-account add hopon \
  --issuer cf81239c-0000-0000-0000-000000000000 \
  --team   X9L33G82AB \
  --p8     ~/Downloads/AuthKey_63U9BBHS84.p8

tf-account list
# hopon

tf-account show hopon
# ASC_KEY_ID=63U9BB…[masked]
# ASC_ISSUER_ID=cf8123…[masked]
# TEAM_ID=X9L33G…[masked]
# ASC_KEY_P8_BASE64=LS0tLS…[masked]
```

## Behavior notes

- **Override by default:** `add` overwrites an existing account with the same
  name (written atomically, so an interrupted run never leaves a half file).
- **Auto key id:** when `--p8` points at `AuthKey_<KEYID>.p8`, the `KEY_ID` is
  parsed from the filename; `--key-id` overrides it.
- **Name rules:** `<name>` must match `[A-Za-z0-9_-]` and be ≤ 50 characters.
- **Permissions:** the accounts directory is created `0700` and each account
  file is written `0600`.
- **Custom location:** set `TESTFLIGHT_ACCOUNTS_DIR` to use a different
  directory instead of `~/.config/testflight/accounts`.

## Security

These files contain a private App Store Connect API key. They live under your
home directory with restrictive permissions and should **never** be committed to
a repository. This repo ships only the tool, not any account data.

## License

MIT — see [LICENSE](LICENSE).
