# Contributing to KRUXVOX

Thanks for wanting to help. Bug reports, ideas and pull requests are all welcome.

## Before you start

- **Bugs and ideas:** open an issue with the templates (Issues → New issue). For a security
  problem, follow [SECURITY.md](SECURITY.md) instead.
- **Larger changes:** open an issue first so we can agree on the approach.
- Be kind: this project follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Running the project

- [Godot 4.7](https://godotengine.org/) (other versions may rewrite `project.godot`; avoid committing that).
- Windows for loopback capture, plus the [.NET 9 SDK](https://dotnet.microsoft.com/) to build the helper:
  `dotnet publish helper/LoopbackCapture -c Release -o tools/loopback`
- Run: `godot --path .` (or `godot --path . -- path/to/song.wav`).
- Check visuals without watching: `godot --path . --resolution 960x540 --write-movie out/f.png --fixed-fps 30 --quit-after 120 -- song.wav --scene=3`

## How the code is organised

The short version is in the README ("How it works"); `CLAUDE.md` has the full architecture notes.
The points that trip people up:

- Everything visual is data in `main.state`, described by parameter schemas (`scripts/params.gd`).
  To add a tweakable parameter, add a schema entry; the panel, RANDOM and save/load pick it up.
- Layers must honour `reveal` (Sound response) or they show during silence.
- UI strings are written in Portuguese in the code and act as translation keys: **every new UI
  string needs a `[pt, en]` pair in `scripts/i18n.gd`**.
- Colour operations belong in `shaders/post_color.gdshader`, outside the feedback loop.

## Pull requests

- One topic per pull request, with a short description of what changed and how you tested it
  (a few `--write-movie` frames for visual changes help a lot).
- Keep files UTF-8 with LF line endings (`.editorconfig`, `.gitattributes`).
- Keep `*.import` files next to their assets; never commit `.godot/`, `build/` or `tools/loopback/`.
- Note user-facing changes under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md).
- By contributing, you agree that your work is released under the project's [MIT License](LICENSE).

## Releases (maintainers)

1. Move the `## [Unreleased]` notes under `## [X.Y.Z] - date` in `CHANGELOG.md` and push.
2. Actions → Build → Run workflow, mode `release`, version `X.Y.Z`. It refuses a version without its changelog section or one already released, then publishes the installer, the portable zip and the notes.
