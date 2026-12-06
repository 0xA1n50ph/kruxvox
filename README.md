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

## Download

Get the installer or the portable build from the [latest release](https://github.com/0xA1n50ph/kruxvox/releases/latest) (64-bit Windows, Direct3D 12). Both include the loopback helper. The builds are not code-signed yet, so Windows SmartScreen may warn on first launch; each release lists the SHA-256 of its files.

## Getting started

### Requirements

- [Godot 4.7](https://godotengine.org/)
- Windows (for loopback capture)
- [.NET 9 SDK](https://dotnet.microsoft.com/), only needed to capture system audio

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

- [ ] MIDI / FL Studio clock sync
- [ ] Video export with audio
- [ ] More layers (physics particles, imported meshes)
- [ ] MIDI controller mapping for parameters
- [x] Visual identity and UI redesign

## Contributing

Bug reports, ideas and pull requests are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md). Report security problems privately as described in [SECURITY.md](SECURITY.md). Changes are listed in the [CHANGELOG](CHANGELOG.md).

## License

KRUXVOX is released under the [MIT License](LICENSE). It ships with the Godot Engine, NAudio, the .NET runtime and the Geist fonts, each under its own licence: see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

---

<div align="center">

**KRUXVOX**: *sound becomes form.*

</div>
