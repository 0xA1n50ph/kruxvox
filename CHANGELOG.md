# Changelog

All notable changes to KRUXVOX are listed here. Versions follow [Semantic Versioning](https://semver.org/).
Downloads are on the [releases page](https://github.com/0xA1n50ph/kruxvox/releases).

## [Unreleased]

## [0.2.0] - 2026-12-06

- Flash-safe mode (Settings → General, off by default): the screen's average brightness may rise at most 0.3 of relative luminance per second, so it cannot flash more than three times a second. The opening screen shows a photosensitivity warning with the switch.
- MIT License, third-party notices, security policy and contribution guide.
- Release builds ship `LICENSE` and `THIRD-PARTY-NOTICES.md`, and the build checks the Godot download against its SHA-512.
- The app ignores loopback packets with an invalid sample rate; the helper rejects invalid arguments.

## [0.1.0] - 2026-12-06

First public release.

- Eight procedural 3D layers driven by 64 frequency bands, any number at once.
- Nine built-in scenes, reproducible RANDOM scenes from a seed, mutate and undo.
- Audio from a file, Windows loopback or a microphone.
- Sound response mode, control panel, settings menu, English and Portuguese UI.
- Windows installer and portable build.

[Unreleased]: https://github.com/0xA1n50ph/kruxvox/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/0xA1n50ph/kruxvox/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/0xA1n50ph/kruxvox/releases/tag/v0.1.0
