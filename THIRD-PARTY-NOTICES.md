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
