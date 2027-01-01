# MSP-Tycoon — Game Progression & Contributor Roadmap (Chapters 1–5)

This is the master progression map for **MSP-Tycoon**. It tells every contributor — programmer, 3D artist, writer, sound designer, or playtester — what is already built, what comes next, and how the game scales from a single garage in Sandviken to a cross-continental MSP without losing its hands-on, real-networking soul.

> **Core progression rule:** Every layer in MSP-Tycoon follows the same three-step arc:
> **1. Do it by hand** → **2. Turn it into a real Standard** → **3. Delegate & scale it** (and trace real faults when it breaks).

---

## 1. Where the Game Stands Today

| Chapter / Stage | Setting & Year | Scope | Status | Detailed Spec |
|---|---|---|---|---|
| **Chapter 1** | Garage, Sandviken (2008) | First ping, internet, first server, 5 local customers, two networks (VLANs), Night 1 power cut (diesel generator & ladder) | **Built & playable** | In game (`sim/`, `data/`) |
| **Chapter 2a–b** | Local MSP, Sandviken (Jun–Sep 2008) | Dentist's clinic, Storgatan office, sawmill + fibre + storm, first part-time employee (Zeb), remote call jobs, driving school | **Built & playable** | In game (`sim/`, `data/`) |
| **Chapter 2c (c1–c3)** | Local MSP, Sandviken (Sep–Dec 2008) | Clinic X-ray remote access, router log forensics, backups & restore, X-ray isolation, errands, OS updates & host firewalls, Night 2 ransomware at the clinic, monitoring start lamp, two-port Bergfors G240 server | **Built & playable** | In game (`sim/`, `data/`) |
| **Chapter 2d** | Local MSP, Sandviken (Jan–Apr 2009) | First daytime employee, competing customer directions (Care Homes vs. Mail-Order Firm), building & versioning real **Standards** from working setups (core prototype already in `sim/standard.gd`), carrying two salaries (employee + your own) | **Built, and being tried on the branch `23-chapter-2` ([#23](https://github.com/vpswede98/msp-tycoon/issues/23))** | [CHAPTER_2D_PLAN.md](CHAPTER_2D_PLAN.md) |
| **2 → 3 Bridge** | National Establishment | Choosing your home country (any supported country, not just Sweden) and expanding from 1 office to **3 locations**, which opens Multiplayer and unlocks direct Chapter 3 Quick-Start | **Spec'd & approved** | [CHAPTER_3_PLAN.md](CHAPTER_3_PLAN.md#2-the-2--3-bridge-country--three-locations) |
| **Chapter 3** | National MSP & Multiplayer | Shared always-on multiplayer **Zones**, sealed-bid contracts & tenders, emergent specialisation (no skill trees), Standards at scale, **certifications (ISO 27001 etc., multiplayer-only)**, B2B player-to-player services, hybrid 3D + desk/map play | **Spec'd & approved (Tracks 1 & 2 ready to start now)** | [CHAPTER_3_PLAN.md](CHAPTER_3_PLAN.md) |
| **Chapter 4** | Multinational MSP | Operating across multiple countries in a zone: cross-border data residency & compliance, regional branches & local language/travel economics, multi-country WAN peering, larger multi-tier tenders (500–2,000+ seats) | **Milestone outline** | [Section 3 below](#3-chapters-4-and-5-milestone-outline) |
| **Chapter 5** | Cross-Continental & Late-Game | Intercontinental presence, subsea/backbone transit & latency engineering, hyperscale datacenter halls (power, cooling, redundancy), and optional late-game AI/LLM hosting infrastructure (cost, capacity, and contract — no real LLM on game servers) | **Milestone outline** | [Section 3 below](#3-chapters-4-and-5-milestone-outline) |

---

## 2. Non-Negotiable Design Pillars (Read Before Contributing)

Every feature from Chapter 2d through Chapter 5 must obey these rules:

1. **Judge by reachability, never by a single "correct" config.** Any network/firewall/routing setup that satisfies the customer's requirements works — including ugly or clever ones.
2. **Real configurations, no skill trees.** There is no `+20% Cloud` perk button. Specialisation emerges from the real Standards you build, the people you hire, the hardware/branches you invest in, and the certifications you maintain.
3. **Facts and causes, never recommendations.** Show cost lines, hours, cash needed up front, and margins — and let every line trace to its exact cause (`"3 extra hours: no standard for local servers"`). Never show a "recommended bid", a win-probability meter, or a "best zone" badge.
4. **Hybrid 3D + management.** As the company grows, routine work moves to standards, staff, and the desk/map/tender board — while new hardware, the first site of a new contract type, and hard escalations stay hands-on in 3D.
5. **Bigger must not always win.** Small specialists win local/low-overhead work on travel and simplicity; large MSPs win big contracts on shared night watch, volume licences, standards, and certifications. There must always be profitable contracts for every company size.
6. **Certifications are Multiplayer-only (Chapter 3+).** ISO 27001 and similar certifications do not exist in single-player Chapters 1–2. In multiplayer they act as a real trade-off (heavy upfront + audit/upkeep cost to unlock large demanding tenders vs. staying lean for small customers).
7. **Zero real brands.** Never use real product, vendor, or company names (no Windows, Cisco, AWS, Azure, Ubiquiti, etc.) in game text, data, or models — except inside explicitly separated **Reality notes** where real-world commands are verified against official documentation ([NOTE_CHECKS.md](NOTE_CHECKS.md)).
8. **Server-authoritative & ultra-cheap multiplayer.** All state changes go through validated `NetCommand`s. The headless server decides all money, bids, clocks, and outcomes — targeting **500–1,000 concurrent companies** on a single inexpensive (~130–170 kr/mo) machine.
9. **Handmade Nordic tone.** Plain, concrete, understated writing. No corporate buzzwords, no exclamation-mark tutorials, no greyed-out future features visible before they unlock.

---

## 3. Chapters 4 and 5 Milestone Outline

Chapters 4 and 5 extend the Chapter 3 multiplayer economy without changing its core loop. Contributors should treat these as the north-star milestones that Chapter 3's data structures must leave room for (e.g., never hardcode `country = "SE"` or single-datacenter assumptions).

### Chapter 4: Multinational MSP
*Unlocks once a national MSP has established operations across its home country and bids on cross-border contracts.*

- **Milestone 4.1 — Multi-Country Operations & Travel/Branch Economics:**
  - Opening branches in neighboring countries inside the same zone.
  - Cross-border travel penalties vs. local branch rent and local hires.
  - Currency/tax display remains clean and readable while contracts scale to **500–2,000 seats**.
- **Milestone 4.2 — Data Residency & Stricter Compliance:**
  - Contracts specifying *where* customer data and backups may physically live (e.g., `"must remain inside EU"` or `"must remain inside country X"`).
  - Additional certifications & recurring external audits (building on Chapter 3's ISO 27001 audit loop), with real consequences if an audit fails or a Standard drifts out of compliance.
- **Milestone 4.3 — Multi-Site WAN & Carrier Peering:**
  - Linking your own branch datacenters and customer offices across regions via leased lines, redundant uplinks, and BGP-style routing puzzles (hands-on in 3D/terminal the first time, then templated into Standards).
- **Milestone 4.4 — Large-Scale B2B Supply Chains:**
  - Specialized firms acting as wholesale regional infrastructure, 24/7 SOC/night-watch providers, or local field-hands partners for multinational prime contractors.

### Chapter 5: Cross-Continental & Late-Game Infrastructure
*Long-term endgame for mature multiplayer companies once the in-game calendar has advanced years past 2008.*

- **Milestone 5.1 — Cross-Continental Presence & Latency Engineering:**
  - Spanning multiple continental regions inside a zone (Europe, North America, Asia-Pacific).
  - Latency budgets, geo-distributed failover, and follow-the-sun operations desks (handing night watch cleanly across time zones instead of paying overtime night rates in one region).
- **Milestone 5.2 — Datacenter Hall Engineering (Power, Cooling & Redundancy):**
  - Scaling from garage racks to full datacenter halls where power feeds, UPS/generator capacity, cooling headroom, and rack layout directly drive uptime, incident risk, and cost per kW.
- **Milestone 5.3 — Optional Late-Game AI / LLM Infrastructure:**
  - Not a forced chapter ending and not unlocked in 2008 — arrives only after the calendar advances many years.
  - Modeled purely as real infrastructure: high-density compute halls, power & cooling budgets, specialized staff, and customer data contracts (accessible directly to cloud/hosting specialists or by renting capacity from another player). **No real language model runs on the game server.**

---

## 4. Where to Start Contributing Right Now

1. **Read the developer guide:** [../CONTRIBUTING.md](../CONTRIBUTING.md) explains the architecture, folder map, how commands and tests work, and the PR checklist.
2. **Pick a scoped task:** [TASKS.md](TASKS.md) lists concrete, claimable work from small fixes (`ping -n`, reality-note accuracy, test-flag cleanup) up to medium networking work (router DNS forwarding, inner-router firewall) and Chapter 2d / Chapter 3 tracks.
3. **Open an issue before writing large changes** so nobody duplicates work, and check [../CLAUDE.md](../CLAUDE.md) (rules for both humans and AI agents) and [ART_DIRECTION.md](ART_DIRECTION.md) (for 3D/UI/audio).
