# soletrada

Brinque com os seus amigos com esse pequeno app de Adedonha.

## Requirements

- [Godot Engine 4.7.2](https://godotengine.org/download) (standard build, GDScript)

## Getting started

1. Open Godot and click **Import**.
2. Select the `project.godot` file at the root of this repository.
3. Press **F5** to run the main scene (`scenes/main.tscn`).

You can also run it from the command line:

```sh
godot --path .
```

## Project structure

| Path       | Contents                                  |
|------------|-------------------------------------------|
| `scenes/`  | Scene files (`.tscn`)                     |
| `scripts/` | GDScript sources (`.gd`)                  |
| `assets/`  | Art, fonts, sounds and other resources    |
| `tools/`   | Development and CI helper scripts         |

The project targets mobile devices (portrait, 720×1280 base resolution) and uses the
Mobile renderer.

## Continuous integration

The [CI workflow](.github/workflows/ci.yml) runs on every pull request and on pushes to `main`.
It downloads the official Godot release (verifying its SHA-512 checksum), imports the project
and runs the main scene headlessly. The job fails if Godot reports any error, including GDScript
parse or runtime errors.

To run the same validation locally:

```sh
GODOT=/path/to/godot tools/ci/validate.sh
```
