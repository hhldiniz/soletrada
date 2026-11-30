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
| `scripts/ui/` | Reusable UI controls (e.g. `LetterWheel`) |
| `tests/`   | Unit tests (`test_*.gd`)                  |
| `tools/`   | Development and CI helper scripts         |

## Screens

- **Main menu** (`main_menu.tscn`): *Jogar*, *Configurações* and *Sair*. The quit button is
  hidden on Web and iOS, where apps shouldn't close themselves (see `Platform.supports_quit()`).
  On Android, the system back button also closes the game from this screen.
- **Settings** (`settings_menu.tscn`): master volume and, on desktop only, fullscreen. Preferences
  are saved to `user://settings.cfg` by the `GameSettings` autoload and applied at startup.
- **Mode selection** (`mode_select.tscn`): opened by *Jogar*; the player picks **Local** (everyone
  on the same device) or **On-line** (each player on their own device, on the same Wi-Fi network).
- **Local setup** (`local_setup.tscn`): opened by *Local*. Choose how many people will play
  (2 to 10) and, optionally, their names; empty names become "Jogador 1", "Jogador 2"… Names must be
  unique (ignoring case). *Começar* stores the players in the `GameSession` autoload and starts the match.
- **Online menu** (`online_menu.tscn`): opened by *On-line*. Type your name (remembered for next
  time), then create a room or type a friend's room code to join it.
- **Online lobby** (`online_lobby.tscn`): shows the room code (with a button to copy it) and the
  players who joined. The host starts the match once there are at least two players.
- **Match** (`match.tscn`): the 26 letters in a circle around a central button, used by both modes.
  See [Match rules](#match-rules) and [Online play](#online-play).

Esc (desktop) and the Android back button return to the previous screen; during a match they pause it.

## Match rules

Implemented in `scripts/local_match.gd` (`LocalMatch`), independently of the UI:

1. The current player taps the central button (*Começar*) to start their turn and a 15-second timer.
2. They pick a letter, say a word starting with it out loud and tap the central button again
   (*Pronto!*) before the time runs out. The letter can be changed until then.
3. The letter stays locked for the rest of the round and the turn passes to the next player.
   When all 26 letters have been used, they all come back.
4. A player who lets the time run out is out of the round. The last player left wins the round and
   scores a point. The next round brings everyone back, and the first player rotates.

In local play the match can be paused at any time (*Pausar*, Esc or Android back), and it pauses
itself when the app goes to the background. On desktop, typing a letter key picks that letter.

## Online play

Online play works between devices on the **same local network** (e.g. the same Wi-Fi), with no
server: the devices connect directly to each other using Godot's ENet networking, on UDP port
`47321`. It is implemented in the `OnlineRoom` autoload (`scripts/autoload/online_room.gd`).

- **Room code**: an 8-character code such as `K7Q2-XP9M` that holds the host's local IPv4 address
  and a checksum, written in Crockford's base32 (no I, L, O or U). Friends connect straight to
  that address, so no discovery on the network is needed, and typos are caught by the checksum.
  See `scripts/room_code.gd`.
- **Host-authoritative match**: the host runs the same rules as local play (`LocalMatch`) and
  sends the match state to everyone after each change (and the timer 4 times a second). Other
  players send their actions to the host, which only accepts them from the player whose turn it
  is. The other devices show the turn as it happens but can't touch it.
- **Leaving**: a player who leaves or disconnects is out of the match; if fewer than two players
  remain, everyone goes back to the lobby. If the host leaves, the room closes for everyone. The
  host can end the match from the *Sair* button; other players can leave the room from it.
- Joining is refused if the match already started, the room is full (10 players), the name is
  already taken, or the game versions differ (`OnlineRoom.PROTOCOL_VERSION`).

Notes for exporting and testing:

- **Android** exports need the `INTERNET` permission enabled in the export preset.
- On **desktop**, the operating system's firewall may ask to allow the game to accept connections
  when hosting.
- To try online play with two windows on one computer, set `OnlineRoom.address_override` to
  `"127.0.0.1"` before creating the room (e.g. temporarily in `online_room.gd`), then run the
  project twice (*Debug → Customize Run Instances* in the editor).

The project targets mobile devices (portrait, 720×1280 base resolution) and uses the
Mobile renderer.

## Continuous integration

The [CI workflow](.github/workflows/ci.yml) runs on every pull request and on pushes to `main`.
It downloads the official Godot release (verifying its SHA-512 checksum), imports the project,
runs the main scene headlessly and runs the unit tests. The job fails if Godot reports any error,
including GDScript parse or runtime errors.

To run the same validation locally:

```sh
GODOT=/path/to/godot tools/ci/validate.sh
```

### Unit tests

Tests live in `tests/test_*.gd`. Each file extends `res://tests/test_case.gd` and defines methods
starting with `test_`, using `assert_eq`, `assert_true` and `assert_false`. Run them with:

```sh
godot --headless --path . --script res://tests/run_tests.gd
```
