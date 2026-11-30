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
| `assets/sounds/` | Sound effects (generated, see below) |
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
  unique (ignoring case). Also choose the points needed to win (3, 5 or 7). *Começar* stores the
  players in the `GameSession` autoload and starts the match.
- **Online menu** (`online_menu.tscn`): opened by *On-line*. Type your name (remembered for next
  time), then create a room or type a friend's room code to join it.
- **Online lobby** (`online_lobby.tscn`): shows the room code (with a button to copy it) and the
  players who joined. The host chooses the points needed to win and starts the match once there
  are at least two players.
- **Match** (`match.tscn`): the 26 letters in a circle around a central button, used by both modes.
  See [Match rules](#match-rules) and [Online play](#online-play).
- **Final results** (`final_results.tscn`): shown when the match ends. Shows the winner (or a tie),
  why the match ended, and the ranking with everyone's points (tied players share a position).
  Locally, *Jogar de novo* starts a new match with the same players; online, *Voltar à sala* returns
  to the lobby.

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
5. The first player to reach the target score (3, 5 or 7 points) wins the match. The match can also
   be ended early (*Encerrar partida*); then whoever has the most points wins, and ties are possible.
   The standings are computed by `MatchResults` (`scripts/match_results.gd`).

In local play the match can be paused at any time (*Pausar*, Esc or Android back), and it pauses
itself when the app goes to the background. On desktop, typing a letter key picks that letter.

## Sounds

The sound effects in `assets/sounds/` are original, synthesized by
`tools/sounds/generate_sounds.py` (Python standard library only, deterministic). To change a
sound, edit its recipe in the script and run it again:

```sh
python3 tools/sounds/generate_sounds.py
```

The `Sounds` autoload (`scripts/autoload/sounds.gd`) plays them:

| Sound | When |
|-------|------|
| `click` | Any button is pressed (automatic; buttons with the `Sounds.SILENT` metadata are skipped) |
| `turn_start` | A turn starts |
| `select` | A letter is picked; also when releasing the volume slider, to preview the volume |
| `confirm` | The player confirms their word (*Pronto!*) |
| `tick` / `tick_urgent` | Each of the last 5 seconds of a turn (urgent in the last 3) |
| `time_up` | The time runs out and the player is out of the round |
| `refill` | All 26 letters were used and come back |
| `round_win` | Someone wins a round |
| `match_win` | The final results screen opens with a winner |
| `join` | Someone joins the online room |

Online, sounds follow the match events, so every device hears the other players' turns. All sounds
go to the Master bus, so the volume setting controls them.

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
  remain, the match ends early and everyone sees the final results. If the host leaves, the room
  closes for everyone. The host can end the match early from the *Sair* button; other players can
  leave the room from it.
- Joining is refused if the match already started, the room is full (10 players), the name is
  already taken, or the game versions differ (`OnlineRoom.PROTOCOL_VERSION`).

Notes for testing:

- On **desktop**, the operating system's firewall may ask to allow the game to accept connections
  when hosting.
- To try online play with two windows on one computer, set `OnlineRoom.address_override` to
  `"127.0.0.1"` before creating the room (e.g. temporarily in `online_room.gd`), then run the
  project twice (*Debug → Customize Run Instances* in the editor).

The project targets mobile devices (portrait, 720×1280 base resolution) and uses the
Mobile renderer.

## Android export

The project has an **Android** export preset (`export_presets.cfg`):

| Setting | Value |
|---------|-------|
| Package name | `io.github.hhldiniz.soletrada` |
| App name | Soletrada |
| Version | code `1`; name taken from `application/config/version` |
| Architecture | `arm64-v8a` |
| Permissions | `INTERNET` (needed for online play) |
| Build | Godot's prebuilt template (no Gradle build) |
| Excluded files | `tests/*` |

To export, install the Godot 4.7.2 export templates (*Editor → Manage Export Templates*) and set
the Android SDK and Java paths in *Editor Settings → Export → Android* (JDK 17 and the Android SDK
with platform-tools and build-tools 35.0.1). Then use *Project → Export*, or from the command line:

```sh
godot --headless --path . --export-debug "Android" build/android/soletrada-debug.apk
```

**Signing**: keystores and passwords are not stored in the repository. Debug builds use the
editor's debug keystore. For release builds, create a keystore (keep it safe: the same key is needed
for every update of the app) and provide it through Godot's environment variables instead of the
preset:

```sh
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/path/to/release.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=<key alias>
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=<password>
godot --headless --path . --export-release "Android" build/android/soletrada.apk
```

## Web version

The **Web** export preset builds the game for browsers, and the
[Deploy web](.github/workflows/deploy-web.yml) workflow publishes it to GitHub Pages on every push to
`main`: **https://hhldiniz.github.io/soletrada/**

- It uses Godot's single-threaded web build, which works on GitHub Pages (no special
  cross-origin isolation headers needed), and the Compatibility renderer (Godot's default on the web).
- **Online play isn't available on the web**: it uses ENet (UDP), which browsers can't use. The
  *On-line* option is shown disabled with an explanation (`Platform.supports_online()`). The quit
  button is hidden too, since a page can't close its tab.
- On mobile browsers the on-screen keyboard is enabled for the name fields.
- On wide windows (desktop browsers, landscape tablets) screens stay in a centered portrait column,
  instead of stretching sideways (`ScreenLayout` autoload).

To export locally (with the web templates installed):

```sh
godot --headless --path . --export-release "Web" build/web/index.html
python3 -m http.server --directory build/web 8000   # then open http://localhost:8000
```

**One-time setup**: in the repository settings, go to *Settings → Pages → Build and deployment →
Source* and choose **GitHub Actions**. GitHub Pages for a private repository requires a paid GitHub
plan, and the published site is public.

Exported builds go to `build/`, which is ignored by git; `build/.gdignore` keeps Godot from importing
them as project files.

## Continuous integration

The [CI workflow](.github/workflows/ci.yml) runs on every pull request and on pushes to `main`,
with two jobs. Both download the official Godot release, verifying its SHA-512 checksum
(`tools/ci/install_godot.sh`).

- **Validate Godot project**: imports the project, runs the main scene headlessly and runs the
  unit tests. It fails if Godot reports any error, including GDScript parse or runtime errors.
- **Export Android APK**: downloads the Android export templates (checksum-verified,
  `tools/ci/install_export_templates.sh`), exports a debug APK signed with a throwaway debug key,
  checks its package name, `INTERNET` permission and signature, and uploads it as the
  `soletrada-debug-apk` artifact of the run, ready to install on a phone for testing.
- **Export Web**: exports the web build (`tools/ci/export_web.sh`) and uploads it as the
  `soletrada-web` artifact, so a broken web export is caught before merging. Publishing happens in
  the separate *Deploy web* workflow.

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
