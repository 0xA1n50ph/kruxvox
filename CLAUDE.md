# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project state

**KRUXVOX** — a **Godot 4.7** prototype of an audio-reactive procedural 3D music visualizer (see `project-idea.md`: the user produces music in FL Studio and wants 3D visuals driven by it). UI text is in Portuguese.

## Architecture

- `main.tscn` is just a `Node3D` with `scripts/main.gd`; **everything is built in code**. Don't expect nodes in the `.tscn`.
- **Everything visual is data in `main.state`** (a "recipe"): `state.layers[id]`, `state.camera`, `state.post`, `state.env`, `state.palette`. Each section is described by a **parameter schema** (`scripts/params.gd`: `P.f/i/b/e/c(id, label, ..., {rmin, rmax, p_default, no_random, ...})`). The control panel, RANDOM/mutate and save/load are all generic over those schemas — to add a tweakable parameter, add a schema entry and read it from the dict; UI and random come for free. Schemas live in: each layer's `schema()` (+ `visual.gd`'s `common_schema()`), `camera_rig.gd`, `scene_schema.gd` (post, env, palette, audio).
- Layers (`scripts/visuals/*.gd`, extend `visual.gd` by path, no `class_name`) are registered in `main.gd`'s `LAYERS` (`instances.gd` is used twice: `inst_a`, `inst_b`). Any number can be active at once. `cfg` is the same dict object as `state.layers[id]` — never replace these dicts, mutate in place (`P.reset`, `merge`, `P.coerce`). `apply_config()` runs after every change, so `_apply()` must be cheap and rebuild meshes only when a structural "signature" string changes. Layers must not touch the camera; use the `bass()/mid()/high()/band(i)/kick()` helpers (already scaled by the layer's `react`). Set `uses_transform = false` in `_init()` (not `_build`) for layers positioned in shader/world space (tunnel, raymarch).
- `camera_rig.gd` owns the camera (modes Órbita/Frontal/Voo/Aérea/Deriva). "Voo" sits at the origin looking −Z (made for tunnel/raymarch corridor). `randomizer.gd::fix_compat` keeps combos sane (tunnel → Voo, pushes transform layers to −Z in Voo, sets raymarch corridor/clear radius).
- `randomizer.gd`: RANDOM resets each unlocked section to defaults before sampling so **a seed is reproducible** (same seed + same locks = same scene). `main.push_history()` snapshots state as JSON before random/mutate/scene loads; `undo()` pops it. `presets.gd`: built-in scenes (keys 1–9) are partial recipes applied over defaults; saved scenes are JSON in `user://presets/` (Colors encoded as `#rrggbb`, ints come back as floats → always `P.coerce` after loading).
- Render pipeline (`main.gd`): all 3D lives in `scene_vp` (SubViewport) → `shaders/post_feedback.gdshader` (Hydra-style feedback, kaleid, mirror, modulate, pixelate, chroma) in two ping-pong SubViewports → full-screen `TextureRect` → a `ColorRect` with `shaders/post_color.gdshader` that reads the screen texture (mipmapped) for **auto-gain/anti-whiteout** plus posterize/contrast/saturation/invert/vignette. Color ops must stay in `post_color`, outside the feedback loop, or they compound every frame.
- **"Resposta ao som" mode** (`state.response`, key `V`, user arg `--response`): the analyzer computes `complexity_raw` (weighted: spectral spread = normalized band entropy, active bands, spectral flux per second, beat density — weights calibrated with a staged test track) and `level_raw`. `main._update_presence` turns it into `presence` (0 below the silence threshold, `floor..1` with sound, linear grow/fade). Each enabled layer gets `reveal = smoothstep(appear_at, appear_at + span, presence)`; layers with `reveal == 0` are hidden and not updated. Inside a layer, elements appear progressively via `appear(u)` (CPU) or the same formula in shaders (`clamp((reveal*1.15 - u)/0.15, 0, 1)`, with `u` stored in `INSTANCE_CUSTOM.z/w` for grid/instances) or dissolve/discard (tunnel, terrain) or raymarch density. A new layer must honor `reveal` or it will show during silence. Like the palette, `response` is not randomized and not reset when loading recipes that don't include it; RANDOM staggers `appear_at` across the enabled layers.
- `raymarch.gdshader` is a full-screen quad (`POSITION = vec4(VERTEX.xy, 1, 1)`) that rebuilds rays from camera matrices and **writes `DEPTH`** (misses → `DEPTH = 0.0`, far plane in reverse-Z) so it composites with other layers.
- Shaders share Hydra-like helpers from `shaders/hydra.gdshaderinc` (`hy_osc`, `hy_noise`, `hy_rot`, `hy_palette`, `hy_thresh`); `set_common_uniforms(mat)` pushes `t, bass, mid, high, level, kick, react, intensity, color_a/b/c, bg_color, bands_tex`.
- Brightness gotcha: feedback blends with `max` and the Environment has additive glow, so bright albedo + hue-rotated feedback washes out to pastel/white. Keep unshaded albedo mostly < 1, keep random ranges (`rmin/rmax`) conservative, and check frames from several seeds.
- `scripts/audio_analyzer.gd` (loaded via `preload`, no `class_name`) owns audio: it creates two buses at runtime — `VizFile` (spectrum analyzer, audible) and `VizLive` (spectrum analyzer followed by a -80 dB amplify so mic/loopback input is analyzed but not played back). It exposes `bands` (64 log-spaced bands, 40 Hz–16 kHz, smoothed 0..1), `bass`/`mid`/`high`/`level`, `gain_db`, and a `beat(strength)` signal from bass-energy-vs-rolling-average detection.
- **Latency (audio → visual)**: the analyzer has `process_priority = -100` so it runs before `main._process` (otherwise visuals use last frame's analysis). Spectrum is FFT 1024 with `tap_back_pos = 0` (set only if the property exists — Godot 4.7 removed it); beats require a rising bass edge (`rising > 0.06`) so long kick tails don't re-trigger ~200 ms later; default attack is 60. Live input keeps ≤ `LIVE_MAX_QUEUE` (40 ms) queued in the generator, and the helper captures with a 20 ms WASAPI buffer (`LowLatencyLoopback`). Changing FFT size shifts the entropy-based complexity — recalibrate `target_spread` with the staged ramp track if you touch it.
- **App settings** (ESC menu, `scripts/ui/settings_menu.gd`; model in `scripts/app_settings.gd`): video/graphics/sound schemas in `main.settings`, applied per key via `AppSettings.apply(main, settings, section, key)` and saved to `user://settings.cfg` (with `main.audio` as `[analysis]`) on menu close and `_exit_tree`. Not part of recipes. Ignored entirely under `--write-movie` (frames stay reproducible), and window mode/size are not applied when Godot window args like `--resolution` are given. Graphics settings act on `scene_vp` (scaling_3d, MSAA, screen AA, TAA) and `main.post_scale` (feedback buffer resolution). While the menu is open, `main._unhandled_input` ignores all hotkeys except ESC.
- Audio tuning (`state`-independent, not saved in recipes) lives in `main.audio` and is copied to the analyzer each frame (`attack_speed`, `release_speed`, `beat_ratio`, `beat_floor`, `gain_db`).
- Other shaders: `blob.gdshader` (simplex-noise vertex displacement with finite-difference normals), `glow.gdshader` (unshaded HDR color × instance `COLOR`), `particle.gdshader` (additive billboard), `instances.gdshader` (per-instance band/phase/color in `INSTANCE_CUSTOM`, all animation on GPU).
- Audio sources (`AudioAnalyzer.Source`): `FILE` (runtime-loaded `.wav`/`.ogg`/`.mp3` via drag-and-drop, `O` dialog, or first user arg after `--`), `LOOPBACK` (key `M`, or `-- --loopback`), `MIC` (key `N`; needs `audio/driver/enable_input=true`, set in `project.godot`).
- **Loopback** (capturing what plays on Windows' default output) is not possible in Godot itself, so `helper/LoopbackCapture` (.NET 9 console app, NAudio WASAPI loopback) captures it and sends UDP packets to `127.0.0.1:47321`: `"LBK1"` + int32 sample rate + interleaved float32 stereo frames. Godot launches it with `OS.create_process(exe, [port, godot_pid])`, pushes the frames into an `AudioStreamGenerator` on the silenced `VizLive` bus, and kills it on exit; the helper also exits when the Godot PID dies and restarts capture when the default output device changes. Windows sends no packets during silence, so "no packets" is normal.
- `helper/` and `tools/` contain `.gdignore` so Godot doesn't import .NET files.

## Engine configuration (from `project.godot`)

- Renderer: Forward Plus; Windows rendering driver: Direct3D 12
- 3D physics engine: Jolt Physics
- Window stretch: mode `canvas_items`, aspect `expand`
- Main scene: `res://main.tscn`; window 1600×900

## Commands

Assuming the Godot 4.7 executable is on `PATH` as `godot`:

- Open in editor: `godot --path . -e`
- Run the project: `godot --path .` (or `godot --path . res://path/to/scene.tscn` for a specific scene)
- Re-import assets / rebuild the `.godot/` cache headlessly: `godot --path . --headless --import`

- Run with an audio file: `godot --path . -- path/to/song.wav`
- Build the loopback helper (required for `M`; output is gitignored): `dotnet publish helper/LoopbackCapture -c Release -o tools/loopback`
- Visual check without watching: `godot --path . --resolution 960x540 --write-movie out/f.png --fixed-fps 30 --quit-after 120 -- song.wav --scene=3` writes PNG frames you can inspect. User args: `--scene=N` (built-in scene, 1-based), `--seed=N` (random combination), `--panel` (open the control panel), `--settings` (open the ESC settings menu), `--response` (enable "Resposta ao som"), `--loopback`. Movie mode drives the audio server in simulated time, so the analyzer (which uses its own accumulated clock, not wall time) behaves the same as live.

Only Godot 4.5/4.6 executables were found locally (`E:\Godot_v4.6-stable_win64.exe\`); to avoid it rewriting the 4.7 project, validate on a copy of the project. No test framework or linter is installed.

## Conventions

- `project.godot` is meant to be edited through the editor UI; edit it by hand only for simple, well-understood keys.
- `.godot/` is the generated editor/import cache (gitignored) — never edit it by hand.
- `*.import` files next to assets are generated by Godot but should be kept alongside their assets.
- Files are UTF-8 (`.editorconfig`); `.gitattributes` normalizes line endings to LF.
