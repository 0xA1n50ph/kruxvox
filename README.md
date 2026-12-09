<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/mark-dark.svg">
  <img src="docs/mark-light.svg" alt="KRUXVOX logo" width="96">
</picture>

# K R U X V O X

**A procedural 3D video oscillator, driven by sound.**

*From silence to image: every frequency becomes shape, light and motion.*

![Godot](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white)
![Renderer](https://img.shields.io/badge/render-Forward%2B%20%C2%B7%20D3D12-18191B)
![Platform](https://img.shields.io/badge/platform-Windows-0078D6?logo=windows&logoColor=white)
![Status](https://img.shields.io/badge/status-prototype-orange)
![License](https://img.shields.io/badge/license-MIT-18191B)

**[Website](https://0xa1n50ph.github.io/kruxvox/) · [Download for Windows](https://github.com/0xA1n50ph/kruxvox/releases/latest)**

</div>

---

## What is it

**KRUXVOX** is an audio-reactive 3D music visualizer built in Godot. It started from a simple idea: make music in FL Studio and watch it **take shape** as procedurally generated visuals, in real time.

It blends the logic of a **video synthesizer** (oscillators, feedback and modulation, Hydra-style) with a **real 3D scene**: orbs that breathe with the bass, tunnels that pulse on the kick, terrain carved by the spectrogram, and raymarched structures that reveal themselves as the music gets denser.

Everything is a **recipe**. Each scene is a set of parameters that can be randomized, mutated, undone, saved and reproduced from the same *seed*.

> The in-app UI is available in English and Portuguese (Settings → General → Language).

## Highlights

- **8 combinable visual layers**, any number active at once:
  Orb · Oscillator Tunnel · Cube Grid · Shapes · Spectrogram Terrain · Raymarch · Instances A/B
- **64-band audio analysis** (40 Hz – 16 kHz), with bass, mids, highs, level and beat detection.
- **Hydra-style post-processing pipeline**: ping-pong feedback, kaleidoscope, mirror, modulation, pixelation and chromatic aberration. Color grading and anti-whiteout auto-gain run outside the feedback loop.
- **"Sound response" mode**: the scene stays dark during silence, and layers **emerge progressively** as the music's complexity rises (spectral entropy, flux and beat density).
- **RANDOM / MUTATE / UNDO**: explore combinations with one key. The same seed with the same locks always produces the same scene.
- **5 camera modes**: Orbit, Front, Fly, Aerial and Drift.
- **3 audio sources**: file (`.wav` / `.ogg` / `.mp3`), **Windows loopback** (whatever is playing on your PC, including FL Studio) and microphone.
- **Low audio-to-visual latency**: analysis runs before each frame, with a lean FFT and 20 ms WASAPI capture.
- **Built-in scenes** on keys `1`–`9`, plus scenes saved as JSON.
- **Render to video**: record a track with the current scene into a video (16:9, 9:16 for Reels/TikTok/Shorts, 1:1 or 4:5, from 720p to 4K, 30 or 60 fps), offline and frame-exact, with the original audio. MP4 with H.264 by default; MOV, MKV and WebM with HEVC, AV1, ProRes or lossless FFV1 under advanced options.

## Download

Get the installer or the portable build from the [latest release](https://github.com/0xA1n50ph/kruxvox/releases/latest) (64-bit Windows, Direct3D 12). Both include the loopback helper. The builds are not code-signed yet, so Windows SmartScreen may warn on first launch; each release lists the SHA-256 of its files.

## Getting started

### Requirements

- [Godot 4.7](https://godotengine.org/)
- Windows (for loopback capture)
- [.NET 9 SDK](https://dotnet.microsoft.com/), only needed to capture system audio
- [FFmpeg](https://ffmpeg.org/), only needed to render videos when running from source: put `ffmpeg.exe` and its DLLs from an LGPL "shared" build (e.g. [FFmpeg-Builds](https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases)) in `tools/ffmpeg/`, or have `ffmpeg` on your PATH. The installer and the portable build already include it.

### Running

```bash
# Open in the editor
godot --path . -e

# Run
godot --path .

# Run with a song
godot --path . -- path/to/song.wav
```

You can also **drag and drop an audio file** onto the window, or press `O` to open one.

### Capturing your PC's audio (loopback)

Godot can't capture Windows' output audio by itself, so KRUXVOX ships a small .NET helper (NAudio / WASAPI) that streams the sound over local UDP:

```bash
dotnet publish helper/LoopbackCapture -c Release -o tools/loopback
```

Then press `M` with anything playing: FL Studio, Spotify, YouTube…

## Controls

| Key | Action |
|:---:|---|
| `1`–`9` | Built-in scenes |
| `R` | **RANDOM**: generate a new scene |
| `T` | **Mutate**: vary the current scene |
| `Z` | Undo |
| `Tab` | Control panel |
| `V` | "Sound response" mode |
| `P` | Toggle post-processing |
| `C` | Next palette |
| `O` | Open audio file |
| `G` | Render the track to a video |
| `Space` | Pause / resume |
| `←` / `→` | Seek −5 s / +5 s |
| `M` | Source: system loopback |
| `N` | Source: microphone |
| `D` | Next input device |
| `+` / `-` | Input gain (±3 dB) |
| `H` | Toggle HUD |
| `F` | Fullscreen |
| `Esc` | Quit |

### Command-line arguments

Arguments go after `--`:

| Argument | Effect |
|---|---|
| `song.wav` | Play this file on startup |
| `--scene=N` | Load built-in scene N |
| `--seed=N` | Generate the random combination for seed N |
| `--panel` | Start with the control panel open |
| `--response` | Enable "Sound response" mode |
| `--video` | Open the "Render video" window |
| `--loopback` | Start capturing system audio |

### Rendering frames

To inspect or record output without watching it live:

```bash
godot --path . --resolution 960x540 --write-movie out/f.png \
      --fixed-fps 30 --quit-after 120 -- song.wav --scene=3
```

## How it works

```
  audio ──► AudioAnalyzer ──► bands / bass·mid·high / beat / complexity
                                        │
                                        ▼
  state (recipe) ──► 3D layers ──► scene SubViewport
                                        │
                                        ▼
                      ping-pong feedback (Hydra-like)
                                        │
                                        ▼
                      color / auto-gain / vignette ──► screen
```

- **Everything is data.** `main.state` holds layers, camera, post, environment and palette. Each section is described by a **parameter schema**; the control panel, RANDOM and save/load are all generic over those schemas. To add a tweakable parameter, you add one schema entry.
- **Everything is built in code.** `main.tscn` is just an empty `Node3D`.
- **Shaders share Hydra-like helpers** (`hy_osc`, `hy_noise`, `hy_rot`, `hy_palette`…) from `shaders/hydra.gdshaderinc`.

```
scripts/
  main.gd             scene setup, render pipeline, input and history
  audio_analyzer.gd   FFT, bands, beats, complexity, audio sources
  camera_rig.gd       camera modes
  randomizer.gd       RANDOM / mutate / layer compatibility
  presets.gd          built-in and saved scenes
  params.gd           parameter schema system
  visuals/            visual layers
shaders/              layer and post-processing shaders
helper/               .NET loopback capture
```

## Roadmap ideas

### Next

- [x] **Photosensitivity warning**: shown prominently on the opening screen and on the website. (A flash-safe mode shipped in 0.2.0 and was removed: it could not make the visuals safe, and a switch that promises safety without delivering it is worse than a clear warning.)
- [x] **New version notice**: check the latest GitHub release on launch and show a quiet notice (can be turned off in Settings → General).
- [x] **Render a track to video**: pick an audio file, a scene and a format (16:9 for YouTube, 9:16 for Reels and TikTok, 1:1), render offline without dropped frames and mux the audio into an MP4.
- [ ] **BPM detection**: estimate the tempo from the beats already detected, to sync LFOs, transitions and "auto random every N beats".
- [ ] **MIDI**: FL Studio clock sync (through a virtual port such as loopMIDI) and controller mapping for parameters.
- [ ] **Modulation matrix**: link any panel parameter to a source (bass, mids, highs, one band, the kick or a tempo-synced LFO) with an amount, through a "mod" button on each parameter.
- [ ] **More layers**: a growing library of layers to choose from, for example:
  - [ ] physics particles;
  - [ ] imported meshes (`.glb`, `.obj`);
  - [ ] waveform and Lissajous ribbons;
  - [ ] fractal and L-system growth;
  - [ ] point clouds;
  - [ ] an image or logo layer (album art, artist mark) that reacts to the sound.
- [ ] **Loopback helper in Rust** (replaces the .NET helper; same local UDP protocol `LBK1`, so the Godot side only picks the executable per OS)
  - [ ] Windows: WASAPI loopback through `cpal`, with the current behaviour (20 ms buffer, restart on default-device change, exit with the parent process), then remove the .NET helper.
  - [ ] Linux: try PulseAudio / PipeWire "monitor" sources through Godot's own audio input first; if that falls short, a `cpal` backend in the same helper.
  - [ ] macOS: a module on ScreenCaptureKit (macOS 13+) or Core Audio process taps (macOS 14.2+); a virtual device such as BlackHole as the fallback for older systems.
- [ ] **macOS and Linux builds**
  - [ ] Godot launches the right helper for each OS (or none), and the UI hides loopback where it is unavailable.
  - [ ] Export presets for macOS (universal) and Linux (x86_64), checked on Metal/Vulkan (Windows stays on Direct3D 12).
  - [ ] Build workflow: a job per platform, macOS signing and notarization, a `.dmg` for macOS and a `.tar.gz` (or AppImage) for Linux in each release.
  - [ ] Update the website and README requirements once the builds are out.
- [ ] **Smooth scene transitions**: blend between recipes over one to four bars instead of switching at once on `R`, `T` and `1`-`9`.
- [ ] **Clean output**: the image alone on a second window or monitor, for a projector or OBS.

### Later

- [ ] **OSC control**: change scenes and parameters from a phone (TouchOSC), Ableton or any OSC app.
- [ ] **Spout / Syphon or NDI output**: send the image straight to OBS or Resolume without screen capture.
- [ ] **Scene codes**: copy and paste a scene as a short text (seed and locks, or the packed recipe) to share it.

### Project

- [ ] **Automated test in CI**: render a few frames of every built-in scene in the Build workflow and fail on black frames or script errors.

### Done

- [x] Visual identity and UI redesign
- [x] Windows installer and portable build, published by the Build workflow (0.1.0)

## Contributing

Bug reports, ideas and pull requests are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md). Report security problems privately as described in [SECURITY.md](SECURITY.md). Changes are listed in the [CHANGELOG](CHANGELOG.md).

## License

KRUXVOX is released under the [MIT License](LICENSE). It ships with the Godot Engine, NAudio, the .NET runtime and the Geist fonts, each under its own licence: see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

## Support the project

KRUXVOX is free and open source. If it is part of your work and you'd like to contribute, any amount helps: **[support the project on Ko-fi](https://ko-fi.com/ainsoph)**.

<p align="center"><a href="https://ko-fi.com/ainsoph"><img src="docs/support-kofi.svg" alt="Support KRUXVOX on Ko-fi (ko-fi.com/ainsoph)" width="640"></a></p>

---

<div align="center">

**KRUXVOX**: *sound becomes form.*

</div>
