# Chapter 3 Plan — National MSP & Multiplayer

**Status:** Core design locked (2026-12-30). Ready for contributor planning, prototyping, and parallel track implementation (Tracks 1 and 2 have no upstream dependencies).
**Prerequisite reading:** [GAME_PROGRESSION.md](GAME_PROGRESSION.md), [CHAPTER_2D_PLAN.md](CHAPTER_2D_PLAN.md), and [../CONTRIBUTING.md](../CONTRIBUTING.md).

---

## 1. Locked Design Decisions

Every major Chapter 3 design question has been settled so contributors can build against a single source of truth:

| Area | Locked Decision |
|---|---|
| **3D vs. Desk Balance** | **Hybrid.** Do the *first* site of a new contract type, new hardware installs, and hard escalated incidents in **3D**; run national tenders, sealed bids, branch routing, Standards, and routine operations from the **desk / national map / terminal**. |
| **Multiplayer Zone Clock** | **Fast shared clock:** **1 game month = 6–12 real hours** (default target: **8 real hours = 1 game month**, i.e., ~16 real min per game day; bid windows open **4–8 real hours**; a 36-month contract runs ~12 real days). Hands-on 3D/terminal work still runs at your own pace. |
| **Zone Hosting & Cost** | **1 official always-on zone** (~130–170 kr/mo server budget, ceiling 250 kr/mo; open a 2nd official zone only when the 1st stays >70% full for 2 weeks) **plus open player-hosted zones** using the same headless server binary. Companies can **never** transfer from a player-hosted zone to an official zone. |
| **Offline Behavior** | **Calm offline mode up to 14 real days:** staff follow your Standards and instructions, contracts/salaries continue, no new bids are placed, and faults cap at a fixed worst level so nobody returns to a ruin after a weekend. After 14 days away the company pauses cleanly (contracts return to market without a fine; company, people, and cash are preserved). |
| **SP → MP Entry** | **Fair template transfer:** your single-player company's name, look, people, Standards, and network come across as a **starting template**, purchased from the **same server-verified starting budget** as everyone else. Edited saves never bring extra cash or hardware. |
| **Direct Ch 3 Quick-Start** | Beating Chapters 1–2 unlocks **Start a new company at Chapter 3** (hidden until unlocked). Quick-start companies begin directly with **3 locations in a zone**, built from the same fair starting budget (presets + full customization, real inspectable networks). |
| **Company & Zone Caps** | **1 company per zone**, at most **2 zones per player** (never two companies owned by the same player in the same zone; no moving companies between zones). |
| **Certifications (ISO 27001 etc.)** | **Strictly Multiplayer-only (Chapter 3+).** Not available in Chapters 1–2. In Chapter 3, large contracts require certifications; small ones do not — creating a genuine strategic choice between heavy enterprise compliance and lean local service. |
| **PvP Attacks (Sabotage / Heat / Police)** | **Official zone opens without PvP attacks** (pure economic, operational, Standard, and B2B competition). PvP attacks are an explicit zone rule enabled only on optional/later zones, clearly shown in the Zone Selector. |
| **Server Scale & Security** | Target **500–1,000 concurrent connected companies** (up to ~3,000 total including sleeping companies) on one 4-vCPU / 8 GB RAM machine. Server-authoritative commands, delta sync only, zero client trust. |

---

## 2. The 2 → 3 Bridge: Country & Three Locations

Between finishing Chapter 2 Stage (d) (carrying two salaries in Sandviken) and entering a multiplayer Zone:

1. **Choose your country:** The player establishes their national company in **any supported country** (not restricted to Sweden; Sandviken remains the Chapter 1–2 story origin).
2. **Grow from 1 office to 3 locations:**
   - Opening Branch 2 and Branch 3 introduces branch rent, regional travel radius (4 kr/km + drive hours), local hires, and stretching your Standards across offices.
   - Contracts in this bridge sit in the **5–25 seat** band (~16–31 small contracts carry a 4-person specialist firm cleanly).
3. **Reaching 3 locations opens Multiplayer:**
   - The **Zone Selector** becomes available (never shown greyed out before this).
   - Completing this unlocks **Direct Chapter 3 Quick-Start** for future companies (verified by the zone/account service, not a local save flag).

---

## 3. Day-to-Day Chapter 3 Gameplay Loop

What a player actually *does* during a 30–60 minute Chapter 3 session (designed so there are **never empty visits**, even with the shared zone clock):

1. **Morning Triage (Desk / Monitoring):**
   - Check the **Start Lamp / Watch** dashboard and overnight incident log.
   - Routine faults covered by your Standards are handled by staff; **escalated faults** (e.g., a broken Standard rollout, a B2B supplier outage, a tricky firewall/VLAN mismatch on a new site) can be opened in terminal or walked in **3D** to diagnose by hand.
2. **Tender Board & Sealed Bidding (National Map):**
   - Browse open contracts published across cities/regions in your country, filtered by seat band (`1–25`, `25–100`, `100–500`), required certifications, and site type.
   - Click any tender to open the **Bid Sheet**: shows exact server-calculated cost lines (staff hours, `"Missing standard: +X h"`, travel distance & hours, licences, upfront hardware cash, night watch, compliance/ISO share, SLA risk) and resulting margin. **No recommended bid, no win-% meter.**
   - Place or revise a **sealed bid** before the window closes (4–8 real hours).
3. **Onboarding & Standards (Hybrid 3D + Desk):**
   - Won a **new type of contract**? Do the **first site / new rack in 3D** by hand (cable, power, configure, verify reachability), then compile it into a **Standard** (`v1`) so your branch engineers can deploy and maintain future contracts of that type in far fewer hours.
   - Maintain Standards over time (~10% annual upkeep hours); push updates in staged rollouts (canary site first) so a bad edit doesn't break 30 customers at once.
4. **B2B Player-to-Player Services:**
   - **Sell capacity:** A hosting specialist sells managed VMs/backup storage to smaller local MSPs; a small local specialist sells on-site field visits in their city to a distant 60-person MSP (`"S does 2 of L's 4 terminal visits near Sandviken for 1 600 kr — both profit"`).
   - **Real risk:** If your B2B supplier has an outage or raises prices at renewal, *your* customer's SLA is on the line.
5. **Growth, Hiring, Branches & Certifications:**
   - Hire engineers with real strengths, open branch offices in new cities to cut travel costs, rack more multi-port servers in your datacenter hall, or invest time + money + yearly external audits into **ISO 27001** to unlock enterprise tenders.

---

## 4. Economy, Specialisation & Bidding Rules

### 4.1 Emergent Specialisation (Zero Skill Trees)
A company's strength is the sum of six real, inspectable assets:
1. **Standards** (fewer monthly hours per fitting customer; capped at 40% hour reduction, never cuts travel/licences/night watch; requires ~10%/year upkeep).
2. **Staff** (headcount, specialties, chargeable hours).
3. **Branch locations** (travel distance and response SLA).
4. **Datacenter hardware & uplinks** (cheap hosted capacity vs. buying wholesale).
5. **Operational promises** (24/7 night watch, **ISO 27001** certification).
6. **Track record** (fulfilled contracts & SLA history).

The Zone Selector displays a descriptive label (e.g., `Local IT`, `Hosting`, `Security`, `General`) computed automatically from the last 6 months' revenue share (>50% in one area). It is purely descriptive and gives zero hidden bonuses.

### 4.2 Why Bigger Does Not Always Win (Worked Reference Model)

Initial balance inputs for Track 1 (`tools/sim/ch3_economy_sim.gd` — tune via simulation, keep deterministic with explicit integer RNG seeds):

| Parameter | Baseline value | Notes |
|---|---|---|
| Base engineer cost (incl. employer fees) | `380 kr/h` | Chargeable capacity ~`130 h/mo` per full-time tech |
| Account / management overhead | `0 kr/mo` (≤6 staff), `850 kr/mo` (7–30), `2 400 kr/mo` (31+) | Per active contract |
| Travel cost | `4 kr/km` round-trip + drive time at engineer rate (~`60 km/h`) | Measured from nearest branch |
| Fitting Standard hour cut | `-35%` to `-40%` (capped at `40%`) | Applies to routine support hours only; never cuts travel, licences, or night watch |
| Missing Standard penalty | `+3 h/mo` (small site) to `+12 h/mo` (large site) | Shown explicitly on the Bid Sheet |
| 24/7 night watch | `22 000 kr/mo` standalone, amortized across all 24/7 contracts | Shared desk wins on volume |
| ISO 27001 certification | `180 000 kr` setup + `40 h/mo` ongoing upkeep + `60 000 kr/yr` audit | Amortized across all active seats; multiplayer-only |
| NPC target margin | `12%` above exact same cost formula | Deterministic per `(zone_seed, tender_id)` |

Two worked reference contracts these inputs produce:

- **12-seat local machine shop** *(no ISO 27001, on-site server, 9 km from a 4-person specialist)*:
  - **Small specialist (4 staff, local Standard, 9 km):** ~`4 014 kr/mo` cost → bids `5 100 kr` (**21.3% margin — wins**).
  - **NPC generalist (25 staff, 40 km):** ~`5 947 kr/mo` cost → bids `6 750 kr` (11.9% margin — 2nd).
  - **Large MSP (60 staff, 90 km, hosted Standard, heavy account/ISO overhead):** ~`7 782 kr/mo` cost → bids `8 500 kr` (8.4% margin — loses on travel + account overhead + missing local Standard).
- **180-seat regional haulier** *(ISO 27001 required on day 1, 24/7 watch, hosted servers, 6 terminals)*:
  - **Large MSP (60 staff, shared night desk, hosted Standard, ISO amortized across 4,000 seats):** ~`60 480 kr/mo` cost → bids `76 000 kr` (**20.4% margin — wins**).
  - **NPC generalist:** ~`83 302 kr/mo` cost → bids `94 000 kr` (11.4% margin — 2nd).
  - **Small specialist (paying standalone night watch + full ISO setup on 1 contract):** ~`123 873 kr/mo` cost → bids `130 000 kr` (loses — and would need ~450 000 kr upfront cash).

### 4.3 Bidding, NPC Companies & Economy Proof Gate
- **Winner rule:** Mandatory requirements first (pass/fail — e.g., ISO 27001, 4-hour response), then **lowest sealed price** (with at most one published plain-text preference, e.g., `"up to 10% more for prior workshop experience"`).
- **Sealed bids:** Never send rival bids, margins, or even `"someone else has bid"` to clients. Publish only who won after close.
- **NPC companies:** Use the exact same cost model as players, bid a ~12% margin from day 1, act as a market ceiling against cartels, and absorb unwanted contracts.
- **Specialisation "direction" definition (for balance gates):** The four primary directions are `local_it` (on-site servers & workstations), `hosting` (datacenter/VMs/backups), `security` (hardening/compliance/ISO), and `general` (no category >50% of 6-month revenue).
- **Seed policy:** Every simulation run takes an explicit integer `seed` (default seeds `1..200` for the 200-zone gate) and produces identical outputs across runs (`RandomNumberGenerator` seeded per zone, never global `randi()`).
- **Automated Economy Pass Gate (required before building Chapter 3 UI):** Run a headless 200-zone × 36-game-month simulation with 2-, 4-, 12-, and 60-person firms and verify:
  - No single direction (`local_it`, `hosting`, `security`, `general`) captures >40% of total profit.
  - Every company size wins profitable contracts every game month (no 2–4 person firm starved for 3 months).
  - NPCs win 10–25% of contested tenders and nearly all uncontested ones.
  - Always-lowest dumping goes broke or fails SLAs.
  - A late entrant joining in month 24 reaches parity within 1.5× the time of a day-1 firm.

---

## 5. Multiplayer Zone Architecture & Anti-Cheat

### 5.1 Server Budget (500–1,000 Concurrent Companies on One Cheap Box)
Target machine: **4 vCPU / 8 GB RAM / 80 GB SSD** (~€9–12/mo + VAT).

| Metric | Budget per Company | At 1,000 Connected |
|---|---|---|
| RAM (connected) | ≤ 3 MB | ≤ 3 GB (leaving 5 GB for OS, market & headroom) |
| RAM (sleeping on disk) | ~2 KB (public summary + next event time) | ~2 MB per 1,000 sleeping |
| CPU per command | ≤ 2 ms p99 (1 ms avg) | ~0.2 cores at 200 cmd/s |
| Idle CPU | **0** (event-driven queue, no per-company tick) | 0 |
| Network out | ~100 B/s avg (**delta updates only**) | ~260 GB/mo |
| Disk state + 7-day cmd log | ~30 KB compressed state + 150 B/cmd | ~18 GB total |

**Pass mark:** 1,000 simulated clients for 24 hours on target hardware at <50% CPU, <5 GB RAM, p99 command latency <100 ms.

### 5.2 Required Refactors to Today's Engine
Start with headless Godot so `sim/` rules stay identical between single-player and server (rewrite hot paths in C++/Rust only if profiling proves a bottleneck):

1. **Delta responses (`net/game_host.gd`):** Replace full-state serialization on every `submit()` with compact state diffs; send full snapshot only on initial join/reconnect.
2. **Shared static data:** Load `data/*.json` once read-only across all companies (never per `NetworkSim` instance).
3. **Multi-company ownership:** Replace single-player `OWNER_ID := 1` with `(account_id, company_id)` checked on every command; move static caches like `Knocks._kept` inside per-company state.
4. **Story-free Chapter 3 sim:** Separate Chapter 1–2 story modules (Jocke, Gittan, Zeb, autumn evenings) so Chapter 3 multiplayer companies don't allocate or tick single-player story state.
5. **Architecture:**
   ```
   Client --(NetCommand <= 2KB)--> Gateway (auth, rate limit, schema)
                                      |
                                      v
                        Company Workers (1..3, sharded by company_id)
                                      ^
                                      |
                        Single-Thread Market Worker (tenders, bids, B2B, double-entry ledger)
                                      |
                                      v
                        Append-only Command Log + Async Per-Company Snapshots
   ```
6. **Zero walking in other players' rooms:** Player 3D positions are strictly local; a company's 3D rooms are visited only by its owner.

### 5.3 Anti-Cheat & Integrity
Every incoming command passes a 6-step pipeline (cheapest first):
1. **Shape & size** (≤ 2 KB, known command, valid types).
2. **Rate limit** (e.g., 5/s sustained, 20 burst).
3. **Idempotency** (monotone command sequence ID — duplicate returns cached result).
4. **Identity** (`company_id` derived strictly from authenticated session, never trusted from payload).
5. **Authorization & preconditions** (owner, location, funds, stock, free port, valid certificate).
6. **Server-computed outcomes** (all costs, margins, bid winners, SLA penalties, clocks).

- **No gifts or loans:** Player-to-player money moves only via valid B2B service contracts within zone market bounds; same-owner companies cannot exist in the same zone.
- **Deposits & reputation:** Bidding holds a refundable deposit; abandoning a won contract forfeits the deposit and marks public reliability.
- **Double-entry money log:** Every transfer writes debit + credit lines summing to zero so rule-breakers can be rolled back cleanly without affecting other players.
- **Zone Selector & Directory:** Lightweight directory service listing official & player-hosted zones (name, countries, ping, slots, player/NPC counts, size & specialisation breakdown, PvP rule, game version compatibility). Never exposes rival margins, bids, or vulnerabilities.

---

## 6. Zone Selector & Quick-Start Details

- **Zone Selector shows facts only:** name, covered countries, ping, free places, player/NPC counts, each company's public size/country/specialisation, clock speed, and whether PvP attacks are enabled. Clean error states for offline/full/version-mismatch zones.
- **Chapter 3 Quick-Start (unlocked after Ch 1–2):**
  - Choose company name/look, country + 3 starting locations, initial specialisation focus, starting staff, initial Standards, and small starter customers — all priced against a **server-enforced starting budget** measured from the median net worth of simulated Ch 1–2 finishers.
  - Includes 3–4 editable starting company presets for players who want to jump straight in, plus full custom editing.
  - Generates a **real, inspectable network** matching the player's choices (any known weaknesses are shown openly, never hidden).
  - Debts/reputation/sanctions belong to the player's identity in that zone so restarting cannot wipe debts.

---

## 7. Contributor Workstreams

Each track below is designed to be owned independently with clear inputs, outputs, and acceptance tests:

| Track | Primary Skills | Depends On | Key Deliverables & "Done When" |
|---|---|---|---|
| **Track 1 — Headless Economy & Bidding Sim** | GDScript / Python / Balance | None | `sim/market.gd`, `sim/tender.gd`, `sim/bid.gd`, `sim/npc_msp.gd`, `tools/sim/ch3_economy_sim.gd`. **First PR (Milestone 1a):** cost-line calculator + sealed-bid resolver reproducing both reference contracts in §4.2. **Done when:** 200-zone × 36-month simulation passes all 5 anti-monopoly gates in §4.3. |
| **Track 2 — Multi-Company Delta Host & Stress Harness** | GDScript / Networking / Backend | None | Benchmark current `NetworkSim` RAM/CPU, implement delta state sync, shared static data, `(account_id, company_id)` isolation, append-only log, and 1,000-bot stress test. **Done when:** 10-minute local volunteer proxy passes (<5 GB RAM, <100 ms p99) with all 232 single-player tests green; maintainer verifies the 24-hour soak on target hardware. |
| **Track 3 — Branch Offices & 2 → 3 Bridge** | GDScript / Sim / UI | Ch 2d (`sim/standard.gd`) | Country picker, branch office creation/rent/travel math, 3-location milestone trigger, Quick-Start budget generator. **Done when:** A company can expand from 1 to 3 branches in any supported country and transition cleanly to the Zone Selector. |
| **Track 4 — Tender Board, Sealed Bidding & National Map UI** | Godot UI / Design | Track 1 | Tender browser, Bid Sheet with expandable cost-line causes (zero recommended prices), sealed-bid timer, national map with branches/customers. **Done when:** Passes UI smoke checks at `1920x1080` & `3440x1440` and 2 real players understand why they won/lost without explanation. |
| **Track 5 — Certifications & Audit Loop (ISO 27001)** | GDScript / Sim / Writing | Track 1 & Ch 2d Standards | Multiplayer-only certification lifecycle (gap prep, upfront cost, ongoing upkeep staff hours, yearly external audits, revoking on drifted Standards). **Done when:** Enforced server-side on tenders and verified by adversarial `test_sender` tests. |
| **Track 6 — B2B Player-to-Player Services** | GDScript / Sim / UI | Track 1 & Track 2 | Service listings (wholesale hosting, backup storage, regional on-site hands, night watch), market-bounded pricing, outage propagation to buyers, double-entry ledger. **Done when:** Small specialist + large MSP can profitably subcontract visits/hosting and supplier outages trigger real buyer incidents. |
| **Track 7 — 3D Datacenter Hall, Branch Office & First-Site Rooms** | Blender / Godot 3D / Art | [ART_DIRECTION.md](ART_DIRECTION.md) | Procedural Blender/Godot room scripts (`build_datacenter.gd`, `build_branch.gd`, `build_workshop.gd`) with clean cable routing and ≥100 FPS at `3440x1440` High. |
| **Track 8 — Zone Directory, Auth & Dedicated Server Packaging** | Backend / Ops / DevOps | Track 2 | Headless dedicated server package anyone can self-host, lightweight Zone Directory heartbeat service, version-compatibility checks, and Zone Selector UI. **Done when:** Two players connect over WAN to a hosted zone, bid on live tenders, and survive server restart from command log with zero data loss. |
