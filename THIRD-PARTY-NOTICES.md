# Third-party notices

KRUXVOX is released under the [MIT License](LICENSE). It is built on, and ships with, the
components below. Each keeps its own licence; the notices are reproduced or linked here as
those licences require.

## Shipped in the app (installer and portable build)

### Godot Engine

The KRUXVOX executable is an export of the Godot Engine.

- Copyright (c) 2014-present Godot Engine contributors.
- Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
- Licence: MIT (<https://godotengine.org/license>)

Godot itself includes third-party libraries (FreeType, ENet, mbedTLS, HarfBuzz and others),
each under its own licence; the full list and texts are in Godot's
[COPYRIGHT.txt](https://github.com/godotengine/godot/blob/master/COPYRIGHT.txt).

### NAudio (NAudio.Core, NAudio.Wasapi 2.2.1)

Used by the loopback helper (`loopback/LoopbackCapture.exe`) to capture what Windows plays.

- Copyright (c) Mark Heath
- Licence: MIT (<https://github.com/naudio/NAudio/blob/master/license.txt>)

### .NET runtime

The loopback helper is published self-contained, so it carries the .NET 9 runtime.

- Copyright (c) .NET Foundation and Contributors
- Licence: MIT (<https://github.com/dotnet/runtime/blob/main/LICENSE.TXT>)

### FFmpeg

"Render video" encodes the MP4 with FFmpeg, shipped as `ffmpeg/ffmpeg.exe` and its shared
libraries (`avcodec`, `avformat`, `avfilter`, `avdevice`, `avutil`, `swresample`, `swscale`).
KRUXVOX runs it as a separate program and does not link to it.

- Copyright (c) the FFmpeg developers (<https://ffmpeg.org>)
- Licence: GNU LGPL version 3 or later; the full text ships as `ffmpeg/LICENSE-FFmpeg.txt`
- Build: the "win64 LGPL shared" build of the 8.1 release branch from
  [FFmpeg-Builds](https://github.com/FFmpeg-Builds/FFmpeg-Builds), which contains no GPL
  components (no x264/x265). Its build scripts list every bundled library and its licence.
- Source code: <https://ffmpeg.org/download.html> (release branch 8.1, tag `n8.1.x`); the exact
  revision is printed by `ffmpeg -version`.
- By default video is encoded with Windows' own Media Foundation H.264 encoder (`h264_mf`),
  so no third-party H.264 encoder is used. The advanced render options can also use the GPU
  vendors' encoders through FFmpeg (NVENC, AMF, Quick Sync, which load the driver's own
  libraries), SVT-AV1, and FFmpeg's built-in ProRes and FFV1 encoders, all part of the same
  LGPL build.

### Geist and Geist Mono

The interface fonts, in `fonts/`.

- Copyright 2024 The Geist Project Authors (<https://github.com/vercel/geist-font>)
- Licence: SIL Open Font License 1.1 ([fonts/OFL.txt](fonts/OFL.txt))

## Used only to build assets (not shipped)

- **Michroma** - Copyright 2011 The Michroma Project Authors. SIL OFL 1.1 ([tools/fonts/OFL-Michroma.txt](tools/fonts/OFL-Michroma.txt))
- **Monoton** - Copyright (c) 2011 Vernon Adams. SIL OFL 1.1 ([tools/fonts/OFL-Monoton.txt](tools/fonts/OFL-Monoton.txt))

## Website (`docs/`)

- **tasteskill design kit** (the files in `docs/assets/`) - Copyright (c) 2026 Leonxlnx. MIT ([docs/assets/LICENSE](docs/assets/LICENSE))
- **Icons** - GitHub, Godot and Windows logos from [gilbarbara/logos](https://github.com/gilbarbara/logos) (CC0 1.0); zip file icon from [vscode-icons](https://github.com/vscode-icons/vscode-icons) (MIT). Details in `docs/assets/icons/icons-credits.json`. Product names and logos are trademarks of their owners.
- **Geist and Geist Mono** - loaded from Google Fonts, SIL OFL 1.1.
