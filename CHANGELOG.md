# Changelog

All notable changes to KRUXVOX are listed here. Versions follow [Semantic Versioning](https://semver.org/).
Downloads are on the [releases page](https://github.com/0xA1n50ph/kruxvox/releases).

## [Unreleased]

- **Support the project:** a discreet "Support" button in the settings menu opens a window with the project's Ko-fi page (ko-fi.com/ainsoph), which opens in your browser; the link can also be copied.

## [0.2.1] - 2026-12-06

Replaces 0.2.0, which was withdrawn: its flash-safe mode made little difference in practice, and a switch that suggests safety without providing it is worse than a clear warning, so it was removed.

- **Photosensitivity warning:** the opening screen shows it right after the description, in the alert colour with an icon, with advice to consult a doctor first if you or anyone watching has epilepsy or has had seizures, and to stop at once on dizziness, altered vision or twitches. The website shows the same warning in the download section, the FAQ and the footer.
- **Open source:** MIT License, third-party notices (Godot, NAudio, .NET, Geist), security policy, contribution guide, code of conduct and issue templates.
- **Builds:** the installer and the portable build ship `LICENSE`, `THIRD-PARTY-NOTICES.md` and the font licence; the build checks the Godot download against its published SHA-512.
- **Loopback:** the app ignores capture packets with an implausible sample rate, and the helper rejects an invalid port or PID instead of crashing.

## [0.1.0] - 2026-12-06

First public release.

- Eight procedural 3D layers driven by 64 frequency bands, any number at once.
- Nine built-in scenes, reproducible RANDOM scenes from a seed, mutate and undo.
- Audio from a file, Windows loopback or a microphone.
- Sound response mode, control panel, settings menu, English and Portuguese UI.
- Windows installer and portable build.

[Unreleased]: https://github.com/0xA1n50ph/kruxvox/compare/v0.2.1...HEAD
[0.2.1]: https://github.com/0xA1n50ph/kruxvox/compare/v0.1.0...v0.2.1
[0.1.0]: https://github.com/0xA1n50ph/kruxvox/releases/tag/v0.1.0
