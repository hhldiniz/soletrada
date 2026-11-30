# soletrada

Brinque com os seus amigos com esse pequeno app de Adedonha.

## Requirements

- [Godot Engine 4.7.2](https://godotengine.org/download) (standard build, GDScript)

## Getting started

1. Open Godot and click **Import**.
2. Select the `project.godot` file at the root of this repository.
3. Press **F5** to run the game. It starts on the main menu (`scenes/main_menu.tscn`).

You can also run it from the command line:

```sh
godot --path .
```

## Project structure

| Path       | Contents                                  |
|------------|-------------------------------------------|
| `scenes/`  | Scene files (`.tscn`)                     |
| `scripts/` | GDScript sources (`.gd`)                  |
| `scripts/autoload/` | Global singletons (`GameSettings`, `GameSession`) |
| `assets/`  | Art, fonts, sounds and other resources    |
| `assets/theme/` | UI theme shared by all screens       |
| `tools/`   | Development and CI helper scripts         |

## Screens

- **Main menu** (`main_menu.tscn`): *Jogar*, *Configurações* and *Sair*. The quit button is
  hidden on Web and iOS, where apps shouldn't close themselves (see `Platform.supports_quit()`).
  On Android, the system back button also closes the game from this screen.
- **Settings** (`settings_menu.tscn`): master volume and, on desktop only, fullscreen. Preferences
  are saved to `user://settings.cfg` by the `GameSettings` autoload and applied at startup.
- **Mode selection** (`mode_select.tscn`): opened by *Jogar*; the player picks **Local** (everyone
  on the same device) or **On-line** (each player on their own device). On-line is not implemented
  yet and opens the game placeholder.
- **Local setup** (`local_setup.tscn`): opened by *Local*. Choose how many people will play
  (2 to 10) and, optionally, their names; empty names become "Jogador 1", "Jogador 2"… Names must be
  unique (ignoring case). *Começar* stores the players in the `GameSession` autoload.
- **Game** (`game.tscn`): placeholder until gameplay is implemented. It shows the chosen mode and
  players; *Voltar* returns to the previous setup screen, which keeps the players.

Esc (desktop) and the Android back button return to the previous screen.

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
