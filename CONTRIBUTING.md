# Contributing to MSP-Tycoon

Thank you for looking at MSP-Tycoon. Whether you want to fix a networking bug, verify a Cisco/Linux command, improve Linux/macOS support, build a 3D model, or help build Chapter 2d and Chapter 3 multiplayer, this guide shows how the codebase fits together and how to get a first PR working cleanly.

> **Using AI to contribute?** You are welcome to use Claude, Codex, Gemini, Copilot, or any other AI tool for code, tests, Blender scripts, or bug hunting. Point your agent at [CLAUDE.md](CLAUDE.md), [AGENTS.md](AGENTS.md), and this file. Our only requirement: **test your change and run the game yourself before opening a PR.**
>
> **Some of your AI plan left over?** We welcome AI-assisted help on issues labelled `ai-contribution-welcome`, through [InvitedHands](https://github.com/invitedhands/invitedhands). What we accept: [.github/ai-contributions.yml](.github/ai-contributions.yml). For these pull requests nobody has to run the game first: the tests run on the pull request, and a maintainer runs the game before it is merged.

---

## How we work

Everybody works the same way, the maintainer too:

1. **First an issue.** Without an issue nothing is built: not a fix, a feature, a place or a piece of the story.
2. **Then a branch for that issue**, named after its number, such as `23-chapter-2`. From outside, the branch lies in your own fork.
3. **Then a pull request** with `Closes #23` in it. `main` is changed only that way.

Big things are one issue with smaller ones under it, and can have a branch of their own that the smaller pull requests go to. The issue says which.

**There are spoilers everywhere.** Plans for the story lie in the issues and on the branches before they are in the game. Play first if you want to be surprised.

---

## 1. Quick Start (5 Minutes)

1. Install **[Godot 4.8](https://godotengine.org/download)** (standard build — **not** `.NET`). Nothing else is required to run the game or tests.
2. Clone the repository (about **311 MB**; `--depth 1` keeps the clone fast):

```bash
git clone --depth 1 https://github.com/vpswede98/msp-tycoon.git
cd msp-tycoon
```

3. **On Windows**, unzipping Godot does not add `godot` to `PATH`, and the regular `.exe` hides terminal output. Use the `_console.exe` binary included in the same zip:

```powershell
$godot = "C:\path\to\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --import
& $godot --headless --path . --script res://tests/run_tests.gd -- test_vlan
& $godot --path .
```

On Linux/macOS (or if you added Godot to `PATH`):

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd -- test_vlan
godot --path .
```

*(Note: running the game shares the save folder `%APPDATA%\Godot\app_userdata\MSP-Tycoon\save.json` on Windows. Back it up first if you have a personal playthrough. Automated tests never touch your save.)*

### Useful Test Runner Commands

| What you want to run | Command (replace `godot` with `& $godot` on Windows) |
|---|---|
| One test suite (~5–20 s) | `godot --headless --path . --script res://tests/run_tests.gd -- test_vlan` |
| One single test method (~3 s) | `godot --headless --path . --script res://tests/run_tests.gd -- test_vlan@test_trunks_and_tags` |
| Shard a slow suite (e.g. shard 2 of 3) | `godot --headless --path . --script res://tests/run_tests.gd -- test_zeb_calls@2of3` |
| All tests matching a word | `godot --headless --path . --script res://tests/run_tests.gd -- care` |
| Player-text lint (no developer remarks in player text) | `godot --headless --path . --script res://tests/run_tests.gd -- test_player_text` |
| Adversarial command-security checks | `godot --headless --path . --script res://tests/run_tests.gd -- test_sender` |
| Every suite (about 300 files; slow — run in shards or via CI) | `godot --headless --path . --script res://tests/run_tests.gd` |

**What PR CI runs:** Every pull request runs headless Godot 4.8 `--import` plus a fast core suite of unit tests (network engine, commands, ping parser, saves, security, player text, determinism) on Ubuntu in about 4 minutes, and the test files it touches. A nightly/manual workflow runs every suite on Windows, in parts. Before opening a PR, run every test file touched by your area locally as well.

---

## 2. How Much Process Does My PR Need?

[CLAUDE.md](CLAUDE.md) covers everything up to full new chapters. Use this table so you do the right amount of verification for your change:

| Change size | Examples | Required verification |
|---|---|---|
| **Small fix / Reality note** | `ping -n`, bug fix, `data/notes/` accuracy fix, test cleanup | Relevant unit tests + `test_player_text` (if `data/` changed) + quick manual check in Godot. |
| **Feature / Engine change** | Router DNS forwarding, `sim/walk.gd` fix, Linux font fallback, new `NetCommand`, UI sheet change | Unit tests + `test_sender` (for new commands) + `test_save_old` (for sim/save changes) + manual check at `1920x1080` and `3440x1440` (for UI). |
| **New 3D room / Chapter track** | Care Home 1, Chapter 2d / Chapter 3 tracks | All of the above + procedural generator scripts (`tools/`), FPS check, and maintainer design alignment on the issue first. |

---

## 3. How the Codebase Works

MSP-Tycoon is built around a strict **command-driven, headless simulation** so that single-player today and server-authoritative multiplayer in Chapter 3 share the exact same rules:

```text
  3D Room / Paper Sheet / PC Screen   (game/, ui/)
                 |
                 | builds a NetCommand (e.g. AddRuleCommand)
                 v
        GameHost.submit()             (net/game_host.gd)
          1. Checks owner & person
          2. Runs NightRules / PlaceRules / command.validate(sim)
          3. Applies command.apply(sim) to NetworkSim
          4. Appends command to log & emits state_changed(state)
                 |
                 v
           NetworkSim                 (sim/network_sim.gd)
          Pure GDScript state & hop-by-hop network simulation.
          Zero Node / SceneTree / rendering dependencies.
                 |
                 v
        UI & 3D Views re-render from get_state() snapshot
```

### Folder Map

| Folder | Role | Rules |
|---|---|---|
| `sim/` | Pure simulation: network tracing, DHCP, DNS, VLANs, firewalls, firm finances, calendar, customers, Standards, guidance | **No scene nodes, no visuals, no UI imports.** Must run headlessly. |
| `net/` | `GameHost`, `SaveFile`, rule guards (`NightRules`, `PlaceRules`), `StandardRun`, and `net/commands/*` | Every state mutation goes through a `NetCommand` registered in `net/commands/net_command.gd`. Refused commands change nothing. |
| `game/` | 3D rooms (`garage/`, `places/`), interactive devices (`devices/`), cables (`cables/`), characters (`friend/`), player controller (`player/`), audio (`audio/`) | Reads state from `GameHost`, submits `NetCommand`s on player actions. |
| `ui/` | Paper sheets (`ui/sheets/`), in-game PC desktop & apps (`ui/pc_screen/`), HUD (`hud.gd`), pause menu | Must fit cleanly at both `1920x1080` and `3440x1440` with zero overlap or clipping. |
| `data/` | All game copy, prices, hardware specs, customer configs, and 64 real-world Reality notes (`data/notes/*.json`) | Valid UTF-8 JSON, no duplicate keys, no developer remarks or internal fields visible to players. |
| `tests/` | About 300 headless unit suites (`test_*.gd`), test fixtures (`tests/saves/`), and scripted GPU walks | Every bug fix or new rule ships with a test that fails without the fix. |
| `tools/` | Procedural generators: Blender models (`tools/blender/`), Python audio synthesis (`tools/audio/`), Godot room builders (`tools/godot/build_*.gd`), economy balance scripts (`tools/sim/`) | **Edit the generator script, never hand-edit generated `.glb`, `.wav`, or `.tscn` files.** |
| `docs/` | Roadmap ([GAME_PROGRESSION.md](docs/GAME_PROGRESSION.md)), [CHAPTER_2D_PLAN.md](docs/CHAPTER_2D_PLAN.md), [CHAPTER_3_PLAN.md](docs/CHAPTER_3_PLAN.md), [TASKS.md](docs/TASKS.md), [ART_DIRECTION.md](docs/ART_DIRECTION.md), [NOTE_CHECKS.md](docs/NOTE_CHECKS.md) | Keep links working and facts verified. |

### Inside `sim/` (Subsystem Map)

- **Core Network Engine:**
  - `sim/walk.gd` — hop-by-hop connection & ping engine (checks both forward and return paths, NAT, port forwarding, VLAN tags, masks, host firewalls)
  - `sim/network_sim.gd` — top-level simulation container, device registry, DNS lookups, command helpers
  - `sim/sim_device.gd`, `sim/sim_port.gd` — devices, interfaces, access/trunk ports, native VLANs
  - `sim/ip.gd`, `sim/router_net.gd`, `sim/firewall_rule.gd`, `sim/leases.gd`, `sim/wires.gd`, `sim/reach_ports.gd`, `sim/isp_lines.gd`, `sim/trace_words.gd`
- **Firm, Economy & Saves:**
  - `sim/firm.gd`, `sim/game_date.gd`, `sim/customers.gd`, `sim/jobs.gd`, `sim/hosting.gd`, `sim/upkeep.gd`, `sim/sim_save.gd`
- **Standards & Staff (Chapter 2d+ foundation):**
  - `sim/standard.gd` — versioned `"how we do it"` Standards (`same` / `look` / `leave`) executed via `net/standard_run.gd`
  - `sim/staff.gd`, `sim/zeb.gd`, `sim/zeb_*.gd`
- **Sites, Customers & Incidents:**
  - `sim/sites.gd`, `sim/site_check.gd`, `sim/care.gd`, `sim/care_*.gd`, `sim/clinic_*.gd`, `sim/mill_*.gd`, `sim/school_*.gd`, `sim/auction*.gd`, `sim/night*.gd`, `sim/watch.gd`, `sim/knocks.gd`
- **Player Guidance:**
  - `sim/guide.gd`, `sim/guide_*.gd` — computes the current task card, markers, and F1 hints from live state

---

## 4. "To Change X, Edit Y, Run Z"

| If you want to… | Edit… | Verify with… |
|---|---|---|
| Fix a networking rule (VLAN, NAT, firewall, routing) | `sim/walk.gd`, `sim/network_sim.gd`, `sim/sim_port.gd`, `sim/firewall_rule.gd` | `test_vlan`, `test_firewall_review`, `test_clinic_work`, `test_two_ports`, `test_internet` |
| Fix DHCP or DNS behavior | `sim/leases.gd`, `sim/network_sim.gd` | `test_dhcp`, `test_dns`, `test_site_rules` |
| Change a PC terminal command or flag (e.g. `ping -n`) | `ui/pc_screen/pc_screen.gd`, `data/command_errors.json`, `data/notes/ping.json` | `test_mill_count`, `test_commands`, `test_online_commands`, `test_player_text` |
| Add a new player action / `NetCommand` | `net/commands/<name>_command.gd`, `net/commands/net_command.gd` (`TYPES` table), `sim/` method, `tests/test_sender.gd` | `--import`, then `test_sender` + your new `tests/test_<feature>.gd` |
| Fix a real-world Cisco / Linux Reality note | `data/notes/<topic>.json` + record official doc URL in `docs/NOTE_CHECKS.md` | `test_player_text` |
| Edit a 3D prop or room | `tools/blender/make_*.py` → export `.glb` → `tools/godot/build_<room>.gd` | Visual check in Godot + room smoke test |
| Edit a paper sheet or PC app UI | `ui/sheets/*.gd` or `ui/pc_screen/*.gd` | Check in-game at `1920x1080` and `3440x1440` |
| Work on Chapter 2d Standards or Chapter 3 economy/server | See [docs/CHAPTER_2D_PLAN.md](docs/CHAPTER_2D_PLAN.md) and [docs/CHAPTER_3_PLAN.md](docs/CHAPTER_3_PLAN.md) | Unit tests + economy/stress harness |

---

## 5. Worked Example: Adding a Command & Test

Every player action is a small `NetCommand` subclass (see [net/commands/add_rule_command.gd](net/commands/add_rule_command.gd) for a real 38-line example):

```gdscript
class_name ExampleCommand
extends NetCommand

var device_id: String = ""

func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()

func type_name() -> String:
	return "example"

func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}

func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()

func validate(sim: NetworkSim) -> Dictionary:
	if not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE"))
	return accept()

func apply(sim: NetworkSim) -> Dictionary:
	return sim.do_example(device_id)
```

Register `"example": "res://net/commands/example_command.gd"` in the `TYPES` dictionary in [net/commands/net_command.gd](net/commands/net_command.gd), then run `godot --headless --path . --import` so Godot picks up the new `class_name`.

In a headless unit test (`tests/test_example.gd`), extend `res://tests/case.gd` so the runner collects `check()` / `equal()` failures (never use raw `assert()`):

```gdscript
extends "res://tests/case.gd"


func test_example_runs_through_host() -> void:
	var h: GameHost = host()
	var reply: Dictionary = h.submit(ExampleCommand.new("router"))
	check(bool(reply["ok"]), "expected command to succeed: " + str(reply))

	var before: Dictionary = h.get_state()
	var refused: Dictionary = h.submit(ExampleCommand.new("missing"), 1)
	check(not bool(refused["ok"]), "missing device is refused")
	equal(h.get_state(), before, "refused command leaves state unchanged")
```

Also test wrong `player_id` and invalid/negative inputs in `tests/test_sender.gd`.

---

## 6. What Contributions Are Welcome

Browse **[docs/TASKS.md](docs/TASKS.md)** or the **[GitHub Issues](https://github.com/vpswede98/msp-tycoon/issues)** tab. To claim an existing task, **comment on its issue** rather than opening a duplicate.

**Welcome:**
- Bug fixes with a regression test.
- Networking accuracy fixes (in `sim/` or `data/notes/` with an official documentation source).
- Platform & accessibility improvements (Linux/macOS support, open font fallbacks, performance).
- Any of the scoped tasks in [docs/TASKS.md](docs/TASKS.md), [docs/CHAPTER_2D_PLAN.md](docs/CHAPTER_2D_PLAN.md), and [docs/CHAPTER_3_PLAN.md](docs/CHAPTER_3_PLAN.md).
- Playtest reports with screenshots and `save.json`.

- New story, customers, places and people, when they begin as an issue. The story is one whole, so the idea is talked through there first: who they are, when it happens and what the player does.

**Not accepted:**
- Anything without an issue.
- Formatting-only sweeps, style-only rewrites, or unapproved addons/dependencies.

---

## 7. Coding, Quality & Licence Rules

- **Language:** Typed GDScript (Godot 4.8 syntax), tabs for indentation, LF line endings (see `.editorconfig`).
- **No real brands:** Invented vendors/brands only (`Tallnet`, `Bergfors`, `Kontorsum`, etc.). Real product/vendor names belong **only** inside `data/notes/` Reality notes, with sources verified in [docs/NOTE_CHECKS.md](docs/NOTE_CHECKS.md).
- **No unfinished UI:** Never add greyed-out buttons, `"coming soon"` panels, or dead controls visible to players.
- **Save compatibility:** Keep existing saves in `tests/saves/` loading cleanly. If you add new fields to save data, migrate old saves with safe defaults.
- **Licences:** By submitting a pull request, you agree that your code is licensed under [MIT](LICENSE), and any art, audio, 3D scripts, documentation, or story/data text (`assets/`, `data/`, `docs/`, `tools/blender/`, `tools/audio/`) is licensed under [CC BY-SA 4.0](LICENSE-ART). Contributions to the project logo/icon (Issue #4) are additionally agreed on the issue before merge.

---

## 8. Before Opening a Pull Request

1. There is an issue for it, and your branch is named after its number.
2. Run the relevant unit tests **and** `test_player_text` (if you touched any text in `data/`).
3. Launch the game in Godot and test the changed behavior yourself (including cancel, wrong input, and reload).
4. Keep PRs focused on one problem or track.
