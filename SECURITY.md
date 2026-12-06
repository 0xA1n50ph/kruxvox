# Security policy

## Supported versions

Only the latest release gets fixes. Check <https://github.com/0xA1n50ph/kruxvox/releases/latest>.

## Reporting a vulnerability

Please **do not open a public issue** for a security problem. Report it privately through
GitHub: **Security → Report a vulnerability** on this repository
(<https://github.com/0xA1n50ph/kruxvox/security/advisories/new>).

Include what you found, how to reproduce it and the version you used. You will get an answer
within a few days; once a fix is out, the advisory is published with credit to you unless you
ask otherwise.

## Scope

KRUXVOX is a desktop app with no network service of its own. Things worth reporting include:

- the loopback helper (`helper/LoopbackCapture`) and the local UDP link it uses (`127.0.0.1:47321`);
- loading audio files or saved scenes (`user://presets/*.json`) that could crash or misbehave;
- the installer and the release workflow (`.github/workflows/build.yml`).

The executables are not code-signed yet; a SmartScreen warning on first launch is expected and is
not a vulnerability. Verify downloads with the SHA-256 sums in each release's notes.
