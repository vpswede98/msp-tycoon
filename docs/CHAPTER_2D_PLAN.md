# Chapter 2 Stage (d) Plan — "What You Are Known For" (Jan–Apr 2009)

**Status:** Core Standard prototype already built (`sim/standard.gd`, `net/standard_run.gd`, `ui/sheets/standard_sheet.gd`, behind `"open_standard"` in `data/site_work.json`). Full Stage (d) story, economy, and 3D room spec approved (2026-12-30) — next single-player milestone to build.
**Builds on:** Chapter 2c (Stages c1, c2, and c3 — including `sim/watch.gd`, the Folkrace Start Lamp, and the **Bergfors G240 two-port server**, all already built in the repo).

---

## 1. Purpose in the Game

Stage (d) is the bridge between running a one-person + schoolboy local shop in Sandviken and becoming a real MSP ready for Chapter 3:

1. **First daytime employee** — customers ask for 10:00 on weekdays while Zeb is in school.
2. **First real specialisation choice** — two larger customers write in the same week (three care homes on site vs. a mail-order firm moving three machines into your garage). You only have capacity to take one first, and that choice shapes your firm's tools, staff hours, and margins.
3. **First real Standards ("how we do it")** — built line-by-line from your own working configuration, deployed to the other two sites, versioned, and tested when an external IP changes across all three sites at once.
4. **End-of-Chapter-2 milestone** — the firm carries **two salaries** for three months: your daytime employee's and **your own salary** for the first time (`10 h/week` each, `7 350 kr/mo` with fees).

---

## 2. Locked Design Decisions

| Topic | Decision |
|---|---|
| **Two salaries milestone** | Employee + **your own salary** (`10 h/week` each, `7 350 kr/mo` with fees — the player gets paid for the first time). |
| **3D rooms** | Walk **Care Home 1** in 3D once (one new 3D room). Homes 2 and 3 are handled via drawings and your Standard. Mail-Order uses the existing garage + **Bergfors G240** two-port server in 3D. |
| **How Standards are built** | Built **line-by-line from your own working setup** (already prototyped in `sim/standard.gd`). For each line the player chooses: **The same everywhere**, **Look it up at each place**, or **Leave it out**. Player text says `"how we do it"` / `"the paper"`, never corporate jargon. |
| **Applicants** | Reuse the three written applicants (**Malin**, **Kent-Ove**, **Dragan**, plus **Marita** fallback if all three are turned down), with new Stage (d) interview questions about care homes & warehouses instead of July's school. |
| **Start Lamp & G240** | Already built in Stage (c3). Stage (d) reuses `server2` (G240) and `sim/watch.gd` directly — no duplicate server or lamp work. |
| **Save version** | Bumps cleanly when Stage (d) state is added (migrating all existing saves with defaults; every older test save in `tests/saves/` must load cleanly). |

---

## 3. Story & The Two Competing Directions

Two customers write in early January 2009, both needing someone at 10:00 on weekdays. Neither is lost permanently if taken second — they wait until April — so the player can specialize and later widen at a visible cost.

| | Path A: The Three Care Homes (Local / On-Site) | Path B: The Mail-Order Firm (Hosted / Datacenter) |
|---|---|---|
| **Customer** | Three small care homes under one manager (~8 PCs each, 24 total) | Clocks & barometers firm: two web shops + stock list PC under a packing table |
| **How they know us** | Marja-Leena cleans at one of the homes | Gittan buys parcel labels from them |
| **Network problem** | Visitor Wi-Fi shares a network with the medicine list; alarm centre must reach the alarm box from outside, nobody else may | Three machines moved onto our garage servers (G240 / G140), isolated from other customers; only the warehouse IP may open the stock list |
| **Real puzzle** | Home 1 in 3D (any working solution counts: R8, two routers, VLAN switch); Homes 2 & 3 deployed via Standard, where real differences expose bad "same everywhere" lines | Fitting two HTTPS shops (TCP 443) + office admin onto two public IPs (`.58` & `.59`) by rule ordering, plus two-port G240 management vs. customer separation |
| **Cost shape** | Boxes per site, travel, employee hours | Hardware upfront, low recurring hours per machine |
| **Monthly income** *(initial balance, to be tuned)* | ~2 900 kr/home (`8 700 kr/mo`) | ~1 900 kr/machine (`5 700 kr/mo`) + `4 800 kr` one-off move |

*(Customer & character names must be checked against real Swedish companies/trademarks before locking into `data/`, per project naming rules.)*

---

## 4. Eight Evenings (Jan–Apr 2009)

Earliest dates (`max(date, previous + 2 working days)`). No empty months (longest gap ≤ 24 days).

| # | Earliest Date | Evening | What the Player Does | What It Teaches |
|---|---|---|---|---|
| 1 | Wed 7 Jan 2009 | **Two letters** | Reads both letters in the snowy office, calls both customers, hangs the hiring note in the window (or says `"I'll do it myself"`). Agneta also offers monthly school retainer (`3 400 kr/mo`) if daytime cover exists. | What daytime availability is worth |
| 2 | Tue 13 Jan | **Three chairs** | Tells Zeb first (he keeps his own customers), interviews Malin, Kent-Ove, and Dragan (2 questions each), hires one (`10 h/week`). | Reading gaps in interviews, not buzzwords |
| 3 | Mon 19 Jan | **What was not on the paper** | Sends the new hire to inspect both places at 10:00 using a checklist paper; reads their two drawings (each employee has characteristic blind spots); sends **one** offer first (choosing direction without a menu). | Making an offer from someone else's notes |
| 4 | Wed 28 Jan | **The first one by hand** | Builds **Care Home 1** in 3D, *or* sets up the **Mail-Order** machines on the garage servers (G240 two-port / G140). | Solving the problem by hand first |
| 5 | Tue 10 Feb | **The way we do it** | Extracts a **Standard (v1)** line-by-line from the working setup (`same everywhere` / `look it up there` / `leave it out`) and rolls it out to sites 2 & 3 via the employee. | What generalizes vs. what is site-specific |
| 6 | Mon 2 Mar | **Practice weeks** | Zeb starts his 3-week school practice (**APU**, player text `"practice weeks"`, never `"APL"`). Sent on a job with your Standard, he calls to flag a line that only fit site 1. Same day, an ordinary letter mentions an upcoming outside IP change. | A Standard has an owner and ages |
| 7 | Mon 9 Mar | **Everywhere at once** | The announced external IP (alarm centre or warehouse) changes. If updated in time, quiet confirmation; otherwise all 3 sites fail at once for the same reason. Fix by hand, roll v2 everywhere tonight, or **canary-test v2 on site 1 first** then roll out. | Shared failure modes & staged rollouts |
| 8 | Wed 1 Apr | **The other one** | The customer who waited until April writes again. Offer sheet shows real hours (higher because your Standard/hardware fits the other direction). Accepting, declining, or taking site 1 only all work. | What specialising costs if you widen later |
| End | Sat 25 Apr | **The third month** | Month summary carrying two salaries (employee + your own). Quiet ordinary beat — no fanfare, no premature Chapter 3 UI. | Ready for the 2 → 3 bridge |

---

## 5. How a Standard Works (Already Prototyped in `sim/standard.gd`)

A Standard is **a real, versioned configuration**, not a passive stat card:

1. **Already in the codebase:**
   - `sim/standard.gd` (`Standard`: lines `outside`, `inside`, `visitors`, `apart`, `alarm`, `lift`; choices `same`, `look`, `leave`; versioned `papers` list and per-site status).
   - `net/standard_run.gd` (`StandardRun`: executes each line as real `NetCommand`s through the same validation rules as the player; tracks time spent, refused commands, and remaining lines).
   - `ui/sheets/standard_sheet.gd` & `ui/sheets/standard_paper.gd` + `data/standard.json` & `data/standard_sites.json`.
2. **Traceable mistakes:**
   - Marking a site-specific IP `"same everywhere"` points Home 2's alarm rule at the wrong machine.
   - Marking a VLAN trunk `"same everywhere"` fails at a site that only has an unmanaged switch.
   - Hardcoding an outside IP across all 3 sites causes Evening 7's simultaneous outage when that IP changes.
3. **Chapter 3 link:** A fitting Standard cuts ongoing monthly staff hours (e.g., `5 h → 3 h` per site). Chapter 3's bidding cost engine reads this directly as `"Missing standard: +X hours"`.

---

## 6. Remaining Build Tracks & Module Contracts

| Track | Status | Scope & Key Files | Deliverable / "Done When" |
|---|---|---|---|
| **Track 0 — Core Standard Prototype** | **Built** (playtesting & polish) | `sim/standard.gd`, `net/standard_run.gd`, `ui/sheets/standard_sheet.gd`, `data/standard.json`, `data/standard_sites.json` | Expand from Care Homes prototype to support Mail-Order hosted Standards + canary v2 rollout on Evening 7 |
| **Track 1 — Stage (d) State, Saves & Commands** | Open | `sim/deal.gd`, `data/deal.json`, new `net/commands/*`, `sim/firm.gd`, `sim/sim_save.gd`, `net/save_file.gd`, `sim/staff.gd`, `sim/zeb_days.gd` | `Deal.STAGES`, `Deal.is_open()`, `Deal.waiting()`, `Deal.new_day()`, `Deal.money()`, Save migration + adversarial `test_sender` tests |
| **Track 2 — Economy & Two-Salary Balance** | Open | `sim/deal_work.gd`, `net/deal_errand.gd`, `tools/sim/stage_d_money.gd`, `tests/test_deal_money.gd` | Hours deducted once, player `own_pay`, 3-month two-salary tracker, headless balance script proving neither direction dominates every route |
| **Track 3 — 3D Care Home Room** | Open | `tools/blender/make_care_home.py`, `tools/godot/build_care_home.gd`, `game/places/care_home_room.gd`, 2 NPCs | Walkable Care Home 1 (office PC, medicine-list PC, printer, visitor Wi-Fi, alarm box), clean cable routing, ≥100 FPS at 3440×1440 High |
| **Track 4 — Offer & Cashbook UI** | Open | `ui/sheets/deal_offer_sheet.gd`, cash book `own_pay` line | Clean at `1920x1080` and `3440x1440`, zero clipped text, no recommended-choice indicators |
| **Track 5 — Words, Dialogue & Reality Notes** | Open *(story coordinated with maintainer)* | `data/deal_steps.json`, `data/deal_talk.json`, `data/deal_mails.json`, `data/staff.json`, `data/notes/standard.json`, `docs/NOTE_CHECKS.md` | Verified real-world commands, `test_player_text` green |
| **Track 6 — Play Integration & Walks** | Open | `sim/guide_deal.gd`, `game/play/deal_play.gd`, `tests/walk_deal.gd` | Both paths verified end-to-end at `1920x1080` and `3440x1440` |
