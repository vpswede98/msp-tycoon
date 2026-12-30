# Open Tasks & Contributor Board

Concrete, scoped work ready to pick up in **MSP-Tycoon**. Every task below maps 1-to-1 to a GitHub issue.

**To claim a task:** comment on its linked issue so nobody duplicates work (do not open a second issue). For work not listed here, open a proposal using the **Propose a change** issue template.

Before starting, read [../CONTRIBUTING.md](../CONTRIBUTING.md) (5-minute setup + architecture map) and [../CLAUDE.md](../CLAUDE.md).

---

## Good First Issues (Small — 1 to 4 Hours)

Self-contained fixes with clear boundaries and fast unit tests.

### 1. Accept Windows-style `ping -n` and `/n` in the PC Command Prompt — [Issue #1](https://github.com/vpswede98/msp-tycoon/issues/1)
- **Problem:** The in-game PC prompt looks like Windows (`ipconfig /renew`, `cls`) and `data/notes/ping.json` teaches `/n`, yet `ui/pc_screen/pc_screen.gd:1366` only accepts `ping -c <count>` and rejects `-n` and `/n`.
- **Where:**
  - `ui/pc_screen/pc_screen.gd:1366` (`read_ping` and `help` output)
  - `data/command_errors.json:41` (`BAD_COUNT` currently says `"after -c"`)
  - `tests/test_mill_count.gd:187-193` (**important:** line 192 currently asserts `ping -n 4 1.2.3.4` is *rejected* — move it to the accepted list and add `/n` cases)
  - `docs/NOTE_CHECKS.md:25` (already records the decision to accept `-n` alongside `/n` and `-c`)
- **Done when:** `ping -n 5`, `ping /n 5`, and `ping -c 5` all work; `help` and `BAD_COUNT` reflect it; `test_mill_count`, `test_commands`, and `test_player_text` pass.

### 3. Reality Note Accuracy Polish (7 Small Fixes) — [Issue #3](https://github.com/vpswede98/msp-tycoon/issues/3)
- **Problem:** Seven small real-world accuracy rough edges in `data/notes/`:
  1. `data/notes/port_forward.json` — add a sentence noting that real routers vary on NAT loopback (hairpin NAT).
  2. `data/notes/same_numbers.json` — include updating the NAT ACL (`nat.json`) and DHCP exclusions (`dhcp.json`) when changing from `192.168.1.0` to `192.168.2.0`.
  3. `data/notes/vps.json` — move the IP address from `eth0` onto `br0` and warn about SSH lockout.
  4. `nftables` notes — note once to run `nft -i` so shells do not split lines at `;`.
  5. `data/notes/trunk.json` & `data/notes/vlan.json` — mention Catalyst allowed-list behavior for native VLAN and reserved VLAN IDs `1002–1005`.
  6. `data/notes/dhcp.json` — align lease-retention wording with engine behavior (or note the simplification).
  7. `data/notes/ask_again.json` & `data/notes/change_in_use.json` — note `dhclient` is end-of-life (ISC, 2022) and add `networkctl renew eth0` after verifying official docs.
- **Where:** `data/notes/*.json`, `docs/NOTE_CHECKS.md`.
- **Done when:** Official vendor/man-page URLs are logged in `docs/NOTE_CHECKS.md` and `test_player_text` passes.

### 4. Custom App Icon (Replace Default Godot Logo) — [Issue #4](https://github.com/vpswede98/msp-tycoon/issues/4)
- **Problem:** `icon.svg` is still the default Godot logo, and `assets/icon.svg` is a placeholder green tile that clashes with the handmade 2008 look in [ART_DIRECTION.md](ART_DIRECTION.md).
- **Where:** `icon.svg`, `assets/icon.svg`, `project.godot`.
- **Licence note:** Confirm icon/logo rights on the issue before merge (the README notes the project logo is separate from CC BY-SA 4.0).
- **Done when:** Handmade SVG icon matching [ART_DIRECTION.md](ART_DIRECTION.md) (2008 Swedish workshop / hardware feel, no neon gradients), crisp from `16x16` through `256x256`.

### 5. Centralize Test Feature-Flag Resets in `tests/run_tests.gd` — [Issue #5](https://github.com/vpswede98/msp-tycoon/issues/5)
- **Problem:** 17 static feature-flag overrides across 13 files in `sim/` (including `Zeb.autumn_forced`, `Care.forced_c2`, `Care.forced_c3`, `Auction.forced_console`, `OutWork.forced`, `Standard.forced`, etc.) are reset manually by individual tests. If a test fails mid-way, a flag can leak into later tests.
- **Where:** `tests/run_tests.gd`, plus grep `static var .*forced` in `sim/`.
- **Done when:** One central reset helper resets all 17 switches before each test method runs, and existing tests pass.

---

## Medium Tasks (Weekend to 2 Weeks)

### 2. Fix Inner-Router WAN → LAN Firewall Bypass — [Issue #2](https://github.com/vpswede98/msp-tycoon/issues/2)
- **Problem:** `sim/walk.gd:445` checks firewall permission only when `in_net > 0`, while traffic arriving on the `INTERNET` port has `in_net == 0`. A PC on the outer network using an inner router's outer IP as its gateway can currently reach machines behind the inner router without a rule — contradicting `data/notes/two_routers.json`.
- **Watch out for:** Do not just drop `in_net > 0` blindly — port-forwarded traffic (`let_in`) and returning replies also arrive with `in_net == 0`, `ReachPorts.stops()` expects a source network that WAN does not have, and decide/test cleanly what should happen when NAT is switched off on an inner router.
- **Where:** `sim/walk.gd:445`, `tests/test_clinic_work.gd:439` (two routers with an opening), `tests/test_firewall_review.gd`, `tests/test_save_old.gd`.
- **Done when:** Unsolicited WAN → LAN traffic without an explicit allow rule is blocked on inner routers while port-forwarded traffic and replies still pass; new unit test proves it; all existing clinic/X-ray/two-router tests and `tests/saves/` stay green.

### 6. Router DNS Forwarding — [Issue #6](https://github.com/vpswede98/msp-tycoon/issues/6)
- **Problem:** Setting a PC's DNS server to its router (`192.168.1.1`) fails (`sim/network_sim.gd:1843`), even though real home/office routers forward DNS to their upstream resolver.
- **Where:**
  - `sim/network_sim.gd:1843` and `name_server_of()` (`sim/network_sim.gd:1636`, which already resolves a router's upstream)
  - `sim/pc_care.gd:92` (existing workaround to check/clean up)
  - `data/result_codes.json`, `data/notes/dns.json`
  - `tests/test_dns.gd`, `tests/test_site_rules.gd:156` (a router with no upstream must still fail)
- **Done when:** A router that knows an upstream DNS server forwards DNS queries cleanly (checking reachability both ways), traces show the forwarding hop, and `test_dns` + `test_site_rules` cover working, no-upstream, unreachable-upstream, and loop cases.

### 7. Linux & macOS Compatibility + Open Font Fallbacks — [Issue #7](https://github.com/vpswede98/msp-tycoon/issues/7)
- **Problem:** Headless core tests already pass on Ubuntu in CI, but graphics/input have only been tested on Windows, and the UI requests Windows fonts (`Tahoma`, `Lucida Console`, `Ink Free`, falling back to `Verdana`, `Consolas`, `Segoe Print`).
- **Where:** `ui/paper_theme.gd`, `ui/paper_looks.gd`, `CREDITS.md`, `docs/ART_DIRECTION.md`, `README.md`.
- **Done when:** Open-licensed fallback fonts (recorded in `CREDITS.md`) keep paper sheets and PC windows readable when Windows fonts are absent; screenshots verified at `1920x1080` on Linux/macOS.

### 8. Chapter 2d — Mail-Order Standards & Canary Rollout — [Issue #8](https://github.com/vpswede98/msp-tycoon/issues/8)
- **Context:** The Care Homes Standard prototype is already built in `sim/standard.gd`, `net/standard_run.gd`, and `ui/sheets/standard_sheet.gd`.
- **Scope:** Extend `Standard` & `StandardRun` to support Path B (Mail-Order firm hosted on the garage G240/G140) and staged v2 canary rollouts (test on site 1 first, then push to sites 2 & 3).
- **Spec:** [CHAPTER_2D_PLAN.md](CHAPTER_2D_PLAN.md#5-how-a-standard-works-already-prototyped-in-simstandardgd).

### 9. Chapter 2d — Economy & Two-Salary Balance Harness — [Issue #9](https://github.com/vpswede98/msp-tycoon/issues/9)
- **Scope:** Build the headless balance simulator (`tools/sim/stage_d_money.gd`) and `sim/deal_work.gd` proving that both Care Homes and Mail-Order routes carry two salaries (employee + player's own `own_pay`) cleanly without either direction strictly dominating every route.
- **Spec:** [CHAPTER_2D_PLAN.md](CHAPTER_2D_PLAN.md#6-remaining-build-tracks--module-contracts).

### 10. Chapter 2d — Procedural 3D Care Home 1 — [Issue #10](https://github.com/vpswede98/msp-tycoon/issues/10)
- **Scope:** Build Care Home 1 (`tools/blender/make_care_home.py`, `tools/godot/build_care_home.gd`, `game/places/care_home_room.gd`) matching [ART_DIRECTION.md](ART_DIRECTION.md): office PC, medicine-list PC, printer, visitor Wi-Fi, and alarm box.
- **Spec:** [CHAPTER_2D_PLAN.md](CHAPTER_2D_PLAN.md#3-story--the-two-competing-directions).

---

## Major Tracks (Multi-Week — Chapter 3)

Tracks **11** and **12** have no upstream dependencies.

### 11. Chapter 3 Track 1 — Headless Economy, Sealed Bidding & NPC Simulator — [Issue #11](https://github.com/vpswede98/msp-tycoon/issues/11)
- **Scope:** Implement `sim/market.gd`, `sim/tender.gd`, `sim/bid.gd`, `sim/npc_msp.gd`, and `tools/sim/ch3_economy_sim.gd` using the concrete parameter table and seed policy in [CHAPTER_3_PLAN.md §4.2–§4.3](CHAPTER_3_PLAN.md#42-why-bigger-does-not-always-win-worked-reference-model).
- **Suggested first PR (Milestone 1a):** Implement the cost-line calculator + sealed-bid resolver reproducing the two reference contracts (12-seat workshop and 180-seat haulier) with unit tests, before scaling to the 200-zone × 36-month harness.

### 12. Chapter 3 Track 2 — Multi-Company Delta Host & Stress Harness — [Issue #12](https://github.com/vpswede98/msp-tycoon/issues/12)
- **Scope:** Benchmark current `NetworkSim` RAM/CPU, refactor `net/game_host.gd` from full-snapshot to delta sync, share read-only `data/*.json` across companies, replace single `OWNER_ID` with `(account_id, company_id)`, move static caches into instance state, and write a headless stress harness.
- **Volunteer verification:** Pass a 10-minute local benchmark (1,000 simulated companies, <5 GB RAM, <100 ms p99 command latency) with all 232 single-player tests green; the maintainer runs the 24-hour soak on target hardware. See [CHAPTER_3_PLAN.md §5](CHAPTER_3_PLAN.md#5-multiplayer-zone-architecture--anti-cheat).

### 13. Chapter 3 Track 5 — Multiplayer-Only ISO 27001 Certification & Audit Loop — [Issue #13](https://github.com/vpswede98/msp-tycoon/issues/13)
- **Scope:** Multiplayer-only certification lifecycle (gap prep, upfront cost, upkeep hours, yearly audits, revocation on drifted Standards, server-side tender enforcement). See [CHAPTER_3_PLAN.md §7](CHAPTER_3_PLAN.md#7-contributor-workstreams).

### 14. Chapter 3 Track 8 — Self-Hostable Dedicated Server & Zone Directory — [Issue #14](https://github.com/vpswede98/msp-tycoon/issues/14)
- **Scope:** Dedicated headless server package, lightweight Zone Directory heartbeat service, version-compatibility checks, and command-log crash recovery. See [CHAPTER_3_PLAN.md §7](CHAPTER_3_PLAN.md#7-contributor-workstreams).

---

## Future Tracks (Open a Proposal Issue First)

These areas do not have individual issues yet — open a proposal using the **Propose a change** template to align on design before coding:

- **Chapter 3 Tracks 3, 4, 6 & 7:** Branch offices & 2→3 bridge, Tender Board & National Map UI, B2B player-to-player services, and 3D Datacenter/Branch rooms ([CHAPTER_3_PLAN.md §7](CHAPTER_3_PLAN.md#7-contributor-workstreams)).
- **Networking Engine Extensions (post-Ch 2):** Static routing tables, optional router/switch CLI, spanning tree / loop handling (`sim/walk.gd`).
