# MSP-Tycoon

[![Headless Tests](https://github.com/vpswede98/msp-tycoon/actions/workflows/tests.yml/badge.svg)](https://github.com/vpswede98/msp-tycoon/actions/workflows/tests.yml)
![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf)
![Licence: MIT / CC BY-SA 4.0](https://img.shields.io/badge/licence-MIT%20%2F%20CC%20BY--SA%204.0-555)

A free 3D game for Windows about running a small IT firm, where the network follows real rules.

It is January 2008 in Sandviken, Sweden, and eleven below zero. You have a garage, a switch and a router that somebody was throwing out, and
a firm without customers. Your friend Jocke knows how networks work. He is not getting up from his chair, so you pull the cables.

**[Download it from msp-tycoon.com](https://msp-tycoon.com)**

![The bench in the garage: a PC, a router and a switch on a shelf, cables on hooks, and a phone that rings](docs/pictures/bench.webp)

## What it is

You plug in cables, type addresses and get machines to answer each other, first on your own bench and then at customers who pay for it: a
dentist, a sawmill, a driving school. Later there is an office, and somebody employed who needs to be told what to do.

MSP is short for managed service provider: the firm that other firms call when their network stops.

When something does not work there is always a reason, and you can follow the connection step by step to where it stopped. There is
seldom one right answer: any way that works counts, whatever the story suggests. You need no knowledge of networks to begin.

![A connection trace: the router's firewall stopped the connection, because no rule lets it in](docs/pictures/trace.webp)

| | |
| --- | --- |
| ![Switches, a router and a fibre box in a cupboard](docs/pictures/cupboard.webp) | ![Rolf in the sawmill's office, with ear defenders on](docs/pictures/sawmill.webp) |

## How far it has come

- **Chapter 1** is finished: from the first ping to a firm with customers, a server of its own and two networks kept apart.
- **Chapter 2** goes from June 2008 to April 2009: customers around town, an office, and the first people you employ. Three homes for old people and a book
  shop on the web both want you. What you have done by hand at the first one you write down, so that somebody else can do it at the next.
- **Network mode** is a sheet of paper beside the story. Put out computers, switches and routers, draw the cables, and see if the network you are
  studying or planning would work. Jocke and Zeb look at it if you ask them.
- **Chapter 3** comes next, and with it other players: [docs/CHAPTER_3_PLAN.md](docs/CHAPTER_3_PLAN.md). The whole road is in [docs/GAME_PROGRESSION.md](docs/GAME_PROGRESSION.md).
- Today it is for one player, and in English. There are no translations yet.

## How real the network is

It is not Packet Tracer. The game works out each connection hop by hop instead of simulating every packet, and it tells you why something
failed, which real equipment seldom does.

**In the game:** switches, VLANs and trunks, addresses and subnet masks, gateways, NAT, port forwarding, DHCP with leases, DNS, firewall rules
in order, firewalls on the PCs, two routers in a row, static routes, and a command line on switches and routers. A cable in a loop takes the network
down, and spanning tree keeps it up. Every connection is checked both ways, so an answer that cannot find its way home fails too.

**Only in network mode:** OSPF and access lists.

**Not in the game:** IPv6, and routing protocols other than OSPF.

Where the game is simpler than reality, a note says so and shows how the same thing is done on Cisco equipment and on Linux. There are 64 of
them. The story is from 2008, but the commands in the notes are for today. Where they were checked is written down in
[docs/NOTE_CHECKS.md](docs/NOTE_CHECKS.md).

## Run it from the source

You need [Godot 4.8](https://godotengine.org/download), the standard build and not the .NET one. Nothing else. The repository is about 311 MB (`--depth 1` keeps the clone fast).

```bash
git clone --depth 1 https://github.com/vpswede98/msp-tycoon.git
cd msp-tycoon
```

On Windows, unzipping Godot does not add `godot` to `PATH`, and the regular `.exe` hides terminal output. Run the `_console.exe` from the same folder (or on Linux/macOS, run `godot`):

```powershell
$godot = "C:\path\to\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --import
& $godot --path .
```

The import takes a while the first time. The game uses the same save as the downloaded one, in `%APPDATA%\Godot\app_userdata\MSP-Tycoon\`,
and an older version cannot open what a newer one has saved. Copy `save.json` first if you care about it.

It is made for Windows 10 and 11 and a graphics card with DirectX 12. The core headless tests pass on Linux in CI, but graphics and input have
only been tested on Windows; the fonts are asked for from Windows, so the texts will at least look different elsewhere.

The tests:

```powershell
& $godot --headless --path . --script res://tests/run_tests.gd -- test_vlan
& $godot --headless --path . --script res://tests/run_tests.gd -- test_vlan@test_trunks_and_tags
& $godot --headless --path . --script res://tests/run_tests.gd
```

The first line runs one file, the second runs a single test method, and the last runs all of them, about 300 files (slow — see [CONTRIBUTING.md](CONTRIBUTING.md) for sharding). They have saves of their own and leave yours alone.

## Where things are

| Folder | What is in it |
| --- | --- |
| `sim/` | The rules of the game and the network. No graphics: it runs without a window |
| `net/` | The commands. Everything a player changes goes through one |
| `game/`, `ui/` | The rooms, the people and the cables, and everything on paper and on screens |
| `data/` | The texts, prices, customers and notes, as JSON |
| `docs/` | Roadmap ([GAME_PROGRESSION.md](docs/GAME_PROGRESSION.md)), [TASKS.md](docs/TASKS.md), [ART_DIRECTION.md](docs/ART_DIRECTION.md), [NOTE_CHECKS.md](docs/NOTE_CHECKS.md) |
| `tests/` | The tests, about 300 files |
| `tools/` | The scripts that build the models (Blender), the sounds (Python) and the rooms (Godot). Change the script and not the finished file |

For a full architecture map (including what each file in `sim/` does and worked command/test examples), see [CONTRIBUTING.md](CONTRIBUTING.md). You only need Blender or Python to change a model or a sound.

## How it is made

The game is made by one person together with AI agents, mostly Claude, in [T3 Code](https://t3.codes). The AI writes the code, the scripts behind the
models and sounds, and drafts of the texts. What the game is, what is good enough and what is thrown away is decided by a person, who plays
it and sends it back when it is not.

[CLAUDE.md](CLAUDE.md) holds the rules that the agents work by, and [docs/ART_DIRECTION.md](docs/ART_DIRECTION.md) what everything has to look and
sound like.

## If you want to help

### Play it and tell us

This is what helps most. You don't need to know anything about code or networks, and if you don't, we want to hear from you even more.

1. Play for as long as you like. One evening in the garage is enough.
2. [Open an issue](https://github.com/vpswede98/msp-tycoon/issues/new/choose) here on GitHub (or start a thread in [Discussions](https://github.com/vpswede98/msp-tycoon/discussions)). It needs a free account.
3. Write the date in the game, what you were doing, what you expected and what happened instead.
4. Drag a screenshot into the text box, and your save. The save is `save.json`: paste `%APPDATA%\Godot\app_userdata\MSP-Tycoon\` into the
   address bar of a folder window to find it. It holds the game, and the name you gave your firm. If GitHub refuses the file, zip it first.

It doesn't have to be a bug. Tell us where you got stuck, where you were bored, which line you had to read twice, and what you liked.
One issue for each thing is easiest for us, but a long list is much better than nothing.

### Tell us when a network fact is wrong

Open an issue with what the game says, what is true, and where it can be read.

### Build or fix something yourself

Start with **[CONTRIBUTING.md](CONTRIBUTING.md)** (5-minute setup, codebase map, and PR rules) and pick a scoped item from **[docs/TASKS.md](docs/TASKS.md)** or the **[Issues](https://github.com/vpswede98/msp-tycoon/issues)** tab:

- **Good first issues (1–4 hours):** Windows-style `ping -n`, reality-note accuracy fixes, custom app icon, test-flag cleanup.
- **Medium tasks:** Inner-router WAN → LAN firewall fix, router DNS forwarding, Linux/macOS support & open fonts.
- **Chapter 2, the last part:** it is built, on a branch of its own, and needs trying and mending: [#23](https://github.com/vpswede98/msp-tycoon/issues/23).
- **Major tracks (no upstream dependencies):** Chapter 3 headless economy simulator (Track 1) and multi-company delta-sync server & stress harness (Track 2) — see [docs/CHAPTER_3_PLAN.md](docs/CHAPTER_3_PLAN.md#7-contributor-workstreams).

Comment on an existing issue to claim it (or open a proposal issue for new work), so that nobody does the work twice. Bug fixes, networking engine improvements, platform work, and roadmap tracks are welcome. So are new story, places and people, when the idea is talked through in its issue first, so that it fits with the rest. Sweeps that only change the style are not.

We work the same way ourselves: first an issue, then a branch for it, then a pull request. The issues and branches are full of spoilers.

### Use AI

**We strongly support the use of AI in this project.** The game is made with it, and you are welcome to use it for anything you send in: code,
tests, models, sounds, or finding out why something fails. You never have to apologise for it.

[CLAUDE.md](CLAUDE.md), [AGENTS.md](AGENTS.md) and [CONTRIBUTING.md](CONTRIBUTING.md) tell your agent how things are done here. We only ask for one thing: run the game yourself
and see that it works before you send it in. Issues with the label `ai-contribution-welcome` are the exception: an assistant can do those through
[InvitedHands](https://github.com/invitedhands/invitedhands), and then we run the game.

## Licence

| What | Licence |
| --- | --- |
| The code | [MIT](LICENSE) |
| Models, sounds and pictures (`assets/`, `docs/art/`, `docs/pictures/`), the scripts that make them (`tools/blender/`, `tools/audio/`), and the documentation, story and texts (`docs/`, `data/`) | [CC BY-SA 4.0](LICENSE-ART): name MSP-Tycoon as the source, and share what you make from them on the same terms |
| What others have made | See [CREDITS.md](CREDITS.md) |

The name MSP-Tycoon and its logo are not part of either licence. You are welcome to make your own version, under a name of its own.

The firms, brands and people in the game are invented. Cisco, Packet Tracer and Windows belong to their owners, who have nothing to do with this.
