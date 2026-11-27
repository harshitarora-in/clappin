# Stable local signing

`scripts/build_app.sh` signs with a self-signed identity stored in its own keychain at
`~/.clappin-signing/clappin.keychain-db` (cert "Clappin Local Signing"). It is separate from your login keychain.

Why: ad-hoc signing changes the app's fingerprint on every build, and macOS then silently drops grants such as
Input Monitoring (the toggle can still look on). A stable identity keeps grants across rebuilds.

If the keychain is missing, the build falls back to ad-hoc signing.
