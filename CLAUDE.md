# MSP-Tycoon

Free 3D PC game in Godot. The player grows a garage IT firm into a local, then national,
then multinational MSP with its own specialisation, competes with other players from
chapter 3, and learns real networking (toward CCNA level) by playing.

## Priority 1: it must feel handmade

The game must never look, read or play like generic AI output. When this conflicts with
speed or with adding more features, this wins. Make less, and make it specific.

**Follow one art direction.** `docs/ART_DIRECTION.md` holds the approved place, period,
colours, materials, fonts, shapes, sounds and writing voice, with screenshots. Everything
must match it.

**World**
- Every room belongs to someone. Objects have a reason to be there and show use: worn
  edges, cable ties, labels in handwriting, a coffee ring, a badly patched wall.
- Arrange things the way people leave them. No even spacing, perfect symmetry or random
  scatter. No copies side by side without differences.
- Use correct real-world sizes and details. IT people will notice a wrong port.
- Invent brands with their own logos and naming habits. Never use real company logos.

**Interface**
- Avoid the default look: purple-blue gradients, neon on black, glass panels, rounded
  cards everywhere, emoji as icons, a glow on everything, the default Godot theme.
- One icon set drawn in one style. Layouts are designed for each task, not a repeated
  grid of cards.

**Writing**
- Customers and staff are people with their own voice, problem and mood. Tickets sound
  like real support tickets: vague, impatient, sometimes wrong about the cause.
- Avoid stock phrases such as "Welcome to the world of", "Unleash", "seamless",
  "Great job!" and "Let's dive in". No exclamation marks by habit, and no filler text.
- Humour comes from the job, never from random jokes.
- **Every line is understood the first time**, by somebody who has only seen what came before it.
  Jocke may be dry, never cryptic: no loose words such as "Calendar.", no hints at things nobody
  has told. He says what to do, where, and by which date. Numbers a task needs are given before
  they are needed.
- What a customer asks for can be answered and done. No mail asks a question the player has no
  way to answer.
- **No empty evenings.** The player never goes home only to be told to go home.
- **No empty months.** After one month with nothing new, at most two, something comes: a customer, more money, an upgrade, the
  next chapter.
- **No sameness.** Never two evenings of mending in a row. Building, exploring, people, money and things that happen once come between.
- Player text never contains internal remarks: nothing about checking, testing, sources,
  development, AI or how the game was made, and no internal fields in `data/`. A fact that
  could not be confirmed is left out of the game and reported.
  `tests/test_player_text.gd` fails when such words or fields reach the screen.

**Sound and motion**
- Record-quality sounds with variations, so clicks and footsteps never repeat exactly.
  Rooms have their own background sound.
- Movement has weight and timing. Nothing slides at constant speed.

**Play**
- Tasks are designed by hand with a purpose. Never pad the game with generated lists of
  near-identical tickets, items or upgrades.

**Final check for every feature:** look at it as a critical player who has seen many cheap
AI-made games. Write down the three things that most give it away, fix them, and look
again. Tell the user what you changed and what still bothers you.

## What is being built

Chapter 1 and Chapter 2 Stages (a)–(c) are built and playable. The public roadmap, Chapter 2d and Chapter 3 contributor specs, and open tasks are in `docs/GAME_PROGRESSION.md`, `docs/CHAPTER_2D_PLAN.md`, `docs/CHAPTER_3_PLAN.md`, `docs/TASKS.md`, and `CONTRIBUTING.md`.
Nothing of a later chapter may be visible in the game until it is finished and opened.

Follow `CONTRIBUTING.md` for architecture, testing, and PR scope. New story, places and people begin as an issue, where the idea is talked through first, because the story is one whole.

People are modelled by their own rules, crude and flat-faceted, while the room stays
careful: see "Characters" in `docs/ART_DIRECTION.md`.

## Design rules

1. Every failure has a cause the player can trace. Never break things at random.
2. The player does a job by hand first, then can automate or delegate it.
3. Interfaces are simple, but the network follows real rules.
4. Every simplification has a reality note (see below).
5. Power and cooling are only a cost and a capacity number.
6. A setback never ends the game. The player can always rebuild.
7. Nothing unfinished is ever visible to the player (see "No unfinished features").
8. The game looks impressive from the first milestone (see "Visual quality").
9. **The player may experiment.** Any setup that would work on real equipment works here, and
   one that would not fails for the real reason. Addresses, subnets, VLANs, names and ports
   in the story are suggestions. Steps and jobs are judged by the result, never by whether
   the player typed the suggested values.

If a request conflicts with these rules, say so before building it.

## Tech

- Godot 4.8, standard build, typed GDScript. No C#.
- Target: Windows PC, first person. Clean, stylized shapes with modern lighting
  and materials.
- Godot 4 syntax only (`@export`, `@onready`, `await`, `signal.connect(callable)`).
  If unsure about an API, check the Godot docs for this version.
- Ask before adding any addon, asset pack or other dependency. Record its licence in
  `CREDITS.md`.

## No unfinished features

If the player can see it, it works. If it does not work yet, it is not in the game.

- Every button, menu item, key, port and device does something real when used.
- No "coming soon", greyed-out future features, empty screens, placeholder text or
  buttons that only print to the log.
- A control may be disabled only when the player can unlock or fix it now. It must say
  why, for example "Needs a free port".
- Every action gives feedback the player can see, and sound where it fits. Errors
  explain what to do next.
- Build one feature completely before starting the next: rules, UI, 3D, feedback,
  saving (once saves exist) and tests. If it is too big, make it smaller, never half
  done.
- No `TODO`, stub or `pass` in code the player can reach. Ideas for later do
  not go in the code.
- Before calling a feature done, use every control it adds or changes in the running
  game, including cancel, back, wrong input and repeated clicks. List what you tried.

## Visual quality

The style is clean and stylized, lit like a modern game. Quality comes from light,
materials and motion, not from high polygon counts.

- **Lighting:** global illumination, soft shadows and ambient occlusion. Use baked light
  or reflection probes where they look better or run faster.
- **Materials:** PBR with believable metal, plastic, glass and rubber. Vary roughness and
  bevel hard edges so they catch light. No flat grey defaults.
- **Atmosphere:** AgX or ACES tonemapping, subtle glow on LEDs and screens, light
  volumetric fog and good anti-aliasing. Never let effects hide information.
- **Motion:** cables hang and settle, plugs click in, link lights blink with real traffic,
  packets travel along cables, menus ease in and out.
- **Interface:** one shared theme for colours, type and spacing. Readable at 1080p and 4K.
  Never use colour alone to show meaning.
- **Screen shapes:** everything works at 16:9 (1920x1080) and on ultra-wide (3440x1440), and stays usable at 16:10. New screens are looked at in the first two.
- **The yellow note** holds what has to be typed in for the current step and nothing else. A step
  without such numbers has no note. The texts are in `data/friend.json` under `notes`.
- **Readability first:** ports, labels and cables must be easy to read at normal distance.
- **Performance:** aim for 60 FPS at 1080p on a mid-range graphics card. Provide Low,
  Medium, High and Ultra presets that really change the settings. The game must still
  look good on Low.
- **Check it:** take screenshots from the player's view, close up and across the room.
  Look for flat lighting, stretched textures, clipping, floating objects and unreadable
  text, and fix them before showing anybody.

## Folder layout

```
sim/         Game rules and network engine. No nodes, no UI, no rendering.
net/         Multiplayer: commands in, state updates out.
game/        3D world, player, cables, devices.
ui/          Menus, network map, command line.
data/        Devices, customers, tickets, balance values (JSON).
data/notes/  Reality notes (JSON).
tests/       Headless tests.
tools/blender/  Scripts that build the 3D models.
assets/models/  Exported models (GLB). Never edited by hand.
```

## 3D models

- Every model is built by a script in `tools/blender/` and exported to
  `assets/models/`. The script is the source. To change a model, change its script and
  export again.
- Every network port gets a named attach point (an empty) at the mouth of the socket:
  `Port_01`, `Port_02` and so on, numbered the way the real device numbers them. The
  game attaches cables to these.
- Use the Blender MCP to inspect and refine models. Put any change you keep back into
  the script.

- Model scripts share `tools/blender/kit.py`: boxes with bevels, lathe shapes, sockets,
  and the one table of material colours.
- A model material named X is replaced by `game/materials/X.tres` on import, if that
  file exists. `tools/godot/make_materials.py` writes those files from the kit's colours.
- The garage scene is built by `tools/godot/build_garage.gd`. Change positions there and
  run it again. Do not edit `game/garage/garage.tscn` by hand.

```
blender -b --factory-startup --python tools/blender/make_switch.py
blender -b --factory-startup --python tools/blender/preview.py -- assets/models/switch.glb out.png
python tools/godot/make_materials.py
godot --headless --path . --script res://tools/godot/build_garage.gd
```

## Architecture rules

- **The simulation is separate from the graphics.** Code in `sim/` extends
  `RefCounted` and must run without a scene. `game/` and `ui/` show its state and
  never change it directly.
- **All changes are commands**, for example `SetIpCommand` or `ConnectCableCommand`.
  The host validates and applies each one. Clients never decide outcomes. Single
  player uses the same path with a local host.
- **Never trust the client.** Check ownership, money and limits on the host. Only send
  a player what their company is allowed to know.
- **Repeatable results.** All randomness in `sim/` uses one seeded generator, so any
  bug can be replayed.
- **Balance values live in `data/`**, never in code.
- **Save files have a version number** and a migration when the format changes.

## Network engine

- Work per connection, hop by hop. Do not simulate every packet.
- Each check returns the path taken plus one result code, such as `OK`, `NO_LINK`,
  `NO_IP`, `DUPLICATE_IP`, `NO_GATEWAY`, `NO_ROUTE`, `VLAN_MISMATCH`,
  `BLOCKED_BY_FIREWALL` or `NO_RETURN_ROUTE`.
- Check the return path too. A ping needs both directions.
- Every result code needs a plain-language explanation and a test.
- The 3D packets are only a picture of the result. They never decide it.
- Follow real rules for subnet masks, longest-prefix match and firewall rule order.
  If the game must differ from reality, add a reality note.

## Reality notes

Every simplified feature ships with a note in `data/notes/` containing:
`title`, `in_game`, `cisco`, `linux`, `left_out`, and optionally `read_more`.

- Commands must be correct. Check each one against the official Cisco or Linux
  documentation, on the page itself. Never guess a command.
- Record what was checked, where and when in `docs/NOTE_CHECKS.md`. That file is
  internal. Nothing about checking goes into `data/notes/` or onto the screen.
- A command or claim that cannot be confirmed is left out of the game and listed for the
  user. Never show it with a warning.
- `read_more` holds only links that help a learner. With none, the note has no such tab.
- Write for a beginner, in short sentences.

## Attacks and security

- Incidents are decided by the target's real configuration: open ports, patch level,
  segmentation, EDR, SOC and backups.
- Attacks on rivals are abstract contracts with a cost, a chance and consequences.
  Never add working exploits, malware or step-by-step hacking instructions, in the
  game or in its notes. Notes explain how to defend.
- The game never scans or contacts real networks beyond its own multiplayer traffic.

## How to work

- **Rough first, then polish.** A build is played as soon as it works from start to end and saves are safe. Say what is still rough. It
  never has controls that do nothing. A finished chapter meets "No unfinished features" and "Definition of done" in full.
- **Core rules early.** A new core rule, such as VLANs or staff, is tried in a small version before much is built on top of it.
- **Test what changed.** Unit tests always. In the game, short runs through the changed parts.
- **Read it as a new player.** Somebody who did not write it reads the output of `tests/story_transcript.gd` from start to end. Every new or
  changed line is read by somebody who has not written it.
- **Played from the screen.** New and changed parts are played with `tests/screen_player.gd` by somebody, or an agent, that has not seen the
  code: it only gets pictures of the game and only has a mouse and a keyboard. It does what the screen says, word for word, and reports
  every place where that does not lead on. A script that knows the answers from the code does not count.
- **Hidden test games.** Games played by tests never take the mouse, the focus or the screen (`tests/screen_test.gd`).
- **Back-test after a fault.** When a player finds a fault, ask why no test saw it. A new test counts only when it fails on the old version
  for the right reason and passes on the fixed one.
- **Steps that can be done in another order** are tested in every combination, as in `tests/test_net_orders.gd`: the advice always leads on,
  never in a circle, and never takes back what the player did.
- **Risky changes** (saves, core rules, money) are reviewed by somebody who did not build them.

Steps:

1. Find the issue, or open one: nothing is built without it. Make a branch named after its number, such as `23-chapter-2`. For anything beyond
   a small fix, write a short plan in the issue first.
2. Write or update tests in `tests/` for every change in `sim/`.
3. Run the tests.
4. Run the game. Read the errors, take a screenshot and try the feature.
5. Fix problems before saying it is done. Report what you tested and what you did not.
6. Commit one feature at a time with a clear message, and send a pull request that closes the issue.

Run the tests with this command. It exits with a non-zero code when a test fails. Words after `--` run only the files with one of them in
their name.

```
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/run_tests.gd -- test_vlan
```

## Definition of done

- Tests pass and the game starts with no errors or new warnings.
- It works through host commands, so it will also work in multiplayer.
- A new player can understand it without outside help.
- Any simplification has a reality note.
- Every control it adds has been used in the running game and does what it says.
- No placeholder art, text, sound or buttons remain in it.
- Screenshots meet "Visual quality", and the frame rate has been measured.
- It matches `docs/ART_DIRECTION.md` and has passed the final check in "Priority 1".

A chapter is done only when all of its features meet this list and the owner of the project has played
and approved it. If something cannot reach this standard, say so plainly and suggest
cutting it. Never present a weak version as finished.
