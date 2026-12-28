# Mission flow — The Drift (sandbox campaign)

What becomes available when, and which missions depend on which. Each arc starts on its own once its gate
holds (`M.triggers` in `ee/ragtag/missions/<arc>.lua`); the GM can also start, skip or reset any arc from
**Missions…**. "Upgrades" is what the primary ship has spent on upgrades (the job tier: 500 cr is tier 1,
1,000 cr tier 2); "jobs" are job-board jobs done by the primary ship after the named point.

Every box is built (the Twelve Fragments were the last, 2026-12-14); `scenarios/sandbox/plan.md` holds the
designs.

```mermaid
flowchart TD
    start(["Campaign start<br/>job board, rumors, upgrades"])

    subgraph opening["Opening"]
        rezkov["Rezkov<br/>(Independent standing 500,<br/>600 cr of upgrades)"]
    end

    subgraph phase2["The middle arcs: three threads, any order"]
        ledger["The Ledger<br/>(800 cr of upgrades,<br/>then 2 jobs)"]
        boneyard["The Boneyard<br/>(800 cr of upgrades)"]
        corsair["Corsair<br/>(1,000 cr of upgrades)"]
    end

    subgraph oneoffs["One-off contracts (any time after Rezkov)"]
        icehaul["Ice Haul"]
        bounty["The Bounty<br/>(1,000 cr of upgrades)"]
        holdout["The Holdout<br/>(1,500 cr of upgrades)"]
        collection["The Collection<br/>(1,000 cr of upgrades)<br/>fight the Concord"]
        repo["Repo<br/>(1,000 cr of upgrades)<br/>fight the Concord"]
        thinair["Thin Air<br/>(a launch: on sale after 20 jobs;<br/>then 2 jobs)<br/>a charter fare goes wrong"]
    end

    subgraph bounties["The Shroud bounties (each: the last over, then 2 jobs)"]
        lamplighter["The Lamplighter<br/>Halcyon Rest"]
        claimjumper["The Claim Jumper<br/>Breaker's Claim<br/>(not with The Holdout)"]
        dunmore["The Raider Captain<br/>Saint Brennan's"]
    end
    bounty --> lamplighter --> claimjumper --> dunmore
    claimjumper -.-|"never at once"| holdout

    crossing["The Crossing<br/>(2 board jobs)<br/>survey a leviathan pod, then a whaler"]
    survivor["The Lone Survivor<br/>(a shuttle bay: on sale after 20 board jobs;<br/>then near the derelict with a Finch and 500+ cr)<br/>a con man steals the Finch"]
    rigged["Rigged<br/>(the news of his escape heard, then 2 jobs)<br/>Sloane at the Pit: throw a bout"]

    list["The List<br/>Sauvola's registries"]
    hob["The Hob Works<br/>(then 5 jobs)"]
    coldchain["Cold Chain<br/>(then 3 jobs)"]
    maw["The Maw<br/>(then 3 jobs)"]

    subgraph finale["The finale"]
        broadcast["The Broadcast<br/>(the Maw celebrated)<br/>Rezkov and Kael (or her deputy)"]
        capital["Road to Ostia<br/>Kael to the capital"]
    end

    subgraph fragments["The Twelve Fragments (standalone, from the first session)"]
        scatter["Fragments found by chance<br/>(eight in the anomalies)"]
        lisk["Professor Lisk, Ostia Highport<br/>the breakthrough"]
        gate["Seat twelve, speak the phrase,<br/>open the gate"]
    end

    start --> scatter
    scatter --> lisk
    capital -->|"won"| lisk
    lisk --> gate

    start --> rezkov
    start -->|"2 board jobs"| crossing
    start -->|"a shuttle bay"| survivor
    survivor -->|"Sloane caught or escaped"| rigged
    rezkov -->|"finished or declined"| ledger
    rezkov -->|"finished or declined"| boneyard
    rezkov -->|"finished or declined"| corsair
    rezkov -->|"finished or declined"| oneoffs

    boneyard -->|"finished"| list

    ledger -->|"finished"| hob
    boneyard -->|"finished, survivors rescued"| hob
    corsair -->|"finished"| hob

    hob -->|"funded<br/>(fake transponder codes on sale)"| coldchain
    hob -->|"funded<br/>(Lullaby built)"| maw
    list -.->|"one set of scans reported<br/>(waived if the List is off)"| maw

    maw -->|"finished and celebrated"| broadcast
    broadcast -->|"evidence aired:<br/>strong skips Lumen"| capital

    ledger -.->|"accounts<br/>(evidence, if kept)"| broadcast
    boneyard -.->|"archive<br/>(evidence, if downloaded)"| broadcast

    classDef planned stroke-dasharray: 6 4
```

## The gates in full

| Mission | Opens when | GM guide |
|---|---|---|
| Rezkov | Independent standing 500 and 600 cr of upgrades | [GM_REZKOV_MISSION.md](GM_REZKOV_MISSION.md) |
| The Ledger | Rezkov finished or declined, 800 cr of upgrades, then 2 board jobs | [GM_LEDGER_MISSION.md](GM_LEDGER_MISSION.md) |
| The Boneyard | Rezkov finished or declined, 800 cr of upgrades | [GM_BONEYARD_MISSION.md](GM_BONEYARD_MISSION.md) |
| Corsair | Rezkov finished or declined, 1,000 cr of upgrades | [GM_CORSAIR_MISSION.md](GM_CORSAIR_MISSION.md) |
| The Hob Works | The Ledger, the Boneyard (with the survivors rescued) and Corsair finished, then 5 board jobs | [GM_HOB_WORKS_MISSION.md](GM_HOB_WORKS_MISSION.md) |
| The List | The Boneyard finished | [GM_LIST_MISSION.md](GM_LIST_MISSION.md) |
| Cold Chain | The Hob Works funded, then 3 board jobs | [GM_COLD_CHAIN_MISSION.md](GM_COLD_CHAIN_MISSION.md) |
| The Maw | The Hob Works funded, one set of scans reported to Sauvola (waived if the List is disabled), then 10 board jobs | [GM_MAW_MISSION.md](GM_MAW_MISSION.md) |
| Ice Haul | Rezkov finished or declined | [GM_ICEHAUL_MISSION.md](GM_ICEHAUL_MISSION.md) |
| The Bounty | Rezkov finished or declined, 1,000 cr of upgrades | [GM_BOUNTY_MISSION.md](GM_BOUNTY_MISSION.md) |
| The Lamplighter | The Bounty over (any outcome), then 2 board jobs | [GM_LAMPLIGHTER_MISSION.md](GM_LAMPLIGHTER_MISSION.md) |
| The Claim Jumper | The Lamplighter over, then 2 board jobs; not while The Holdout runs | [GM_CLAIMJUMPER_MISSION.md](GM_CLAIMJUMPER_MISSION.md) |
| The Raider Captain | The Claim Jumper over, then 2 board jobs | [GM_DUNMORE_MISSION.md](GM_DUNMORE_MISSION.md) |
| The Holdout | Rezkov finished or declined, 1,500 cr of upgrades; not while The Claim Jumper runs | [GM_HOLDOUT_MISSION.md](GM_HOLDOUT_MISSION.md) |
| The Collection | Rezkov finished or declined, 1,000 cr of upgrades; springs on docking at Calder's Reach | [GM_COLLECTION_MISSION.md](GM_COLLECTION_MISSION.md) |
| Repo | Rezkov finished or declined, 1,000 cr of upgrades; springs on docking at Halcyon Rest | [GM_REPO_MISSION.md](GM_REPO_MISSION.md) |
| Thin Air | Rezkov finished or declined, the ship has a launch (shuttle bay or heavy frame, on sale after 20 board jobs), then 2 board jobs; the charter fare looks like any passenger job | [GM_THINAIR_MISSION.md](GM_THINAIR_MISSION.md) |
| The Broadcast | The Maw finished and celebrated at Hob's Landing; Thresh hails once the Magpie is 10U out. Carries the evidence the crew has (the Pale Sun testimony always, the Ledger's accounts and the Boneyard archive if kept) | [GM_BROADCAST_MISSION.md](GM_BROADCAST_MISSION.md) |
| Road to Ostia | The Broadcast aired; starts on reporting at the forward base. Three ports on a strong broadcast (all three pieces of evidence), four on a weak one (Lumen too) | [GM_OSTIA_MISSION.md](GM_OSTIA_MISSION.md) |
| Rigged | The Lone Survivor over with Sloane caught or escaped, the news of it heard at a port, then 2 board jobs | [GM_RIGGED_MISSION.md](GM_RIGGED_MISSION.md) |
| The Twelve Fragments | Runs from the first session (fragments found by chance); Professor Lisk's part opens once the Road to Ostia is won, and her breakthrough needs one fragment found | [GM_FRAGMENTS_MISSION.md](GM_FRAGMENTS_MISSION.md) |

Notes:
- Once an arc's gate holds it starts in its **hook**: rumors at the ports (and for some a hail or a docking)
  lead the crew to it. The Collection and Repo have no offer to accept: docking at the port springs them.
- An arc that is finished or declined never reopens on its own (a GM reset can start it over).
- Keep this page in step when an arc's triggers change (`M.triggers`, its `requires`, its job counts).
