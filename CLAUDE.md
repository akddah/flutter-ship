# CLAUDE.md

This repo holds the build-Mac tools: `bin/testflight`, `bin/playstore`,
`bin/tf-account`, `bin/testflight-runner`, `bin/testflight-runner-setup`, and the
central GitHub Actions workflow (`examples/store-builds.yml`). They are
installed into `~/.local/bin` with `./install.sh`. README.md documents every
command.

## Setting up this Mac as the build Mac

Follow [NEW-MAC.md](NEW-MAC.md) in order. Before each step, say what you are
about to do; check each step's result before the next one. Steps that need the
user (copying the key archive from the old Mac, Apple/Microsoft/GitHub sign-ins,
Keychain export) are done by the user: tell them exactly what to do and wait.

## Rules

- **Keys never go into git, chat or logs.** They live in `~/.config/testflight`
  and `~/.config/playstore`. This repo is public: never commit a key, an
  account `.env`, a service-account email or a folder ID.
- App Store Connect keys are kept base64 in the account `.env`
  (`ASC_KEY_P8_BASE64`), never as `.p8` files.
- One Google service account (`~/.config/playstore/google.env`) is used for all
  Google uploads (every Play account, Drive). Only iOS has one account per company.
- **Back up any key or `.env` file before editing it**, prepend comments
  instead of replacing lines, and check the file afterwards (grep the key name).
- Script changes are made in this repo's `bin/` and installed with
  `./install.sh`, so the repo stays the source of truth.
- Commits are in the user's name only, with no co-author trailer. Commit and
  push only when the user asks.
- Answer the user in Egyptian Arabic.
