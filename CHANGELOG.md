# Changelog

All notable changes to KRUXVOX are listed here. Versions follow [Semantic Versioning](https://semver.org/).
Downloads are on the [releases page](https://github.com/0xA1n50ph/kruxvox/releases).

## [Unreleased]

## [0.4.0] - 2026-12-09

- **Render to video:** press `G` (or "Render video" in the control panel) to record a track with the current scene into a video file. Pick the format (16:9 for YouTube, 9:16 for Reels, TikTok and Shorts, 1:1 or 4:5 for Instagram) and, separately, the resolution (720p, 1080p, 1440p or 4K), at 30 or 60 fps and four quality levels. Rendering runs offline in its own window with a preview, progress and a cancel button, so no frame is dropped however heavy the scene, and the visuals react as they do live, in sync with the original audio.
- **High-quality encoding:** bitrates are set high on purpose (1080p60 at about 100 Mbps on Maximum), because the visuals' fine per-pixel detail breaks up at the usual streaming rates. The video card's encoder is used when it is available, with the processor as a fallback.
- **Advanced video options:** container (MP4, MOV, MKV, WebM), video codec (H.264, H.265/HEVC, AV1, ProRes for editing, FFV1 lossless), encoder (automatic, video card or processor), automatic or manual bitrate, keyframe interval, and audio codec (AAC, Opus, FLAC, 24-bit PCM) with its bitrate. Options that don't fit the chosen container are disabled, and your choices are remembered.
- **FFmpeg** (LGPL) now ships with the installer and the portable build to encode the videos; its licence is in `THIRD-PARTY-NOTICES.md`.

## [0.3.0] - 2026-12-07

- **New version notice:** on launch the app checks GitHub for a newer release and, if there is one, shows a quiet notice in the top-right corner with a link to what's new; closing it hides that version for good. Settings › General shows the current version, a "Check now" button and a switch to turn the check off. Only the request to GitHub's public API is sent.
- **Support the project:** a discreet "Support" button in the settings menu opens a window with the project's Ko-fi page (ko-fi.com/ainsoph), which opens in your browser; the link can also be copied. The README ends with a support section.
- **Builds:** the release version is written into the app, so it shows in Settings › General and in the executable's file details.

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

[Unreleased]: https://github.com/0xA1n50ph/kruxvox/compare/v0.4.0...HEAD
[0.4.0]: https://github.com/0xA1n50ph/kruxvox/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/0xA1n50ph/kruxvox/compare/v0.2.1...v0.3.0
[0.2.1]: https://github.com/0xA1n50ph/kruxvox/compare/v0.1.0...v0.2.1
[0.1.0]: https://github.com/0xA1n50ph/kruxvox/releases/tag/v0.1.0
