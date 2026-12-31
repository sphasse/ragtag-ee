# The Twelve Fragments — GM guide

A long-running side mission of The Drift (sandbox campaign, scenario 80), standalone. **Spoilers** (the answer to the
puzzle is below): keep this away from players. Module: `ee/ragtag/missions/fragments.lua`. Back to the
[GM guide](GM_GUIDE.md).

## Premise

Twelve fragments of an alien machine lie scattered round the Drift, each in a faint gravitational anomaly, looking like
unknown salvage. A crew that stumbles on one and scans it properly finds an ancient artifact with marks cut into one
face. Once the Road to Ostia is won, Professor Teodora Lisk of the Academy of Ostia, whose survey of the anomalies the
Concord classified twenty years ago, reads the crew's fragments against her charts: the rock at the end of the Vesper
Drift belt, beside home port all along, is the hub of the machine. Seated in its twelve sockets, and answered with the
phrase the marks spell, the fragments open a gate. Flying through ends the session; what lies beyond is another
scenario, not written yet. The makers are never named.

Where it sits in the campaign:

- **It is standalone.** It has nothing to do with the Hollow, the Pale Sun or the Concord's politics, and nothing else
  reads its flags. It runs beside every other arc from the first session and never blocks one.
- **Before the Road to Ostia it is chance only.** No hooks, no guidance: seed rumors name the regions where space
  "leans". The early eight fragments can all be found before the finale; the last three wait until Lisk.
- **It introduces Professor Teodora Lisk** (People entry with a portrait), at Ostia Highport once the Republic holds it.
- **It ends in a gate** (`fragments_arc_done = "through"`): a hand-off flag for a future scenario.
- **Its glyphs are images** (`ee/ragtag/img/fragments/`): the bridge PCs only show them with the client install.
  EmptyEpsilon cannot send files to clients, so without it the Science database shows the text and no picture.

## Triggers

- **None.** The arc starts in the first session and stays active. On its first start the campaign draws its
  **layout** (saved): 8 hiding places from 17 early candidates (at most two in a named region, three in open space,
  at least one in each quarter round the hub), 3 from 6 late candidates, and deals the twelve places of the phrase
  among the eleven spots and Lisk's vault. A GM jump keeps the draw; only **Disable** clears it.
- **Lisk's part** opens when the Road to Ostia is won (`ostia_arc_done = "victory"`).

## Phases

```
scatter ─► lisk ─► hunt ─► gate ─► done (through)
```

### Scatter (from the first session)

- **The anomalies.** Every drawn spot, the hub and the three late spots each have a weak pull and a faint ring on radar
  (the engine's gravity: 2U across, the pull gentle at the edge and strong only near the middle). Nobody marks them:
  they are seen only by passing close. Science's raw radar shows a gravity signature.
- **The fragments.** The early eight lie at the centres of their anomalies as **Unknown Salvage**, looking like any
  other salvage until scanned (the salvage job's name; "Small object", as the pods found en route). **One scan** (a three-bar minigame), from the ship or its launch, unmasks it:
  it is renamed **Ancient artifact** on every radar, its blip turns gold, Science's description becomes the artifact's,
  and a pop-up on Science says what it is. Only then does flying into it take it aboard; flying into one unscanned does
  nothing. (What Science's scans show pops up on Science; what the coupler does, on Engineering; the hub's beam bearing,
  on Science and Helm.)
- **Taken aboard:** a pop-up on Science names it in the order found ("Fragment III is aboard"), and the Science database gains
  a top-level **Ancient Alien Artifacts** section: one entry per fragment with its glyph image, where it was found
  (its grid square: the crew's maps have no coordinates) and its **bearing** ("lying at 104°, the hollow-tipped stroke foremost": the bearing from
  where it lay to the hub), and an **Analysis** entry that grows with the count (from four fragments it notes that the
  bearings meet).
- **Seed rumors** (one per early fragment still out there) name the region only, e.g. "Navigation's been funny round
  the corona of Cinder."
- **We Read It First:** lines drawn on Relay's map along two or three bearings cross at the hub, (31, 8), a lone rock
  6.6U past the end of the Vesper Drift belt. A full scan of it before Lisk explains it ("Not a rock. Under a skin of
  dust and ice is a ring...") adds the hub's database entry and the achievement. Nothing works there yet.

### Lisk (the Road to Ostia won)

- A **hook rumor** at any port: "The Academy of Ostia has a professor asking after crews who've found odd salvage...
  Professor Lisk, at Ostia Highport." Hearing it sets the objective "Lisk, Ostia Highport".
- If the crew holds a fragment, **Lisk hails** about 30 seconds into the phase (once a session), with the same objective.
- **Docked at Ostia Highport, `[SPECIAL] Professor Lisk`:** she is added to People.
  - With no fragment: she has one of her own and needs another to read against it; **We'll look.**
  - With one or more: **Show her the fragments** → **the breakthrough**: the rock off Port Vesper is the hub; the three
    "empty" anomalies were only out of phase; she hands over her own fragment ("It was always meant to go back"). Her
    **resonance coupler** is fitted (a gift upgrade, kept) and **Lisk's Lexicon** (the 2,048 words, numbered, in eight
    parts) is added to the database. **What do we do with them?** explains the hub.

### Hunt (the breakthrough made)

- The hub is named **The hub** on radar, with twelve socket markers round it (dim; lit once seated). The late three
  fragments now lie in their anomalies, and every anomaly's ring is wider (3U): Science reads them now.
- Objective: "Seat fragments N/12".
- **At the hub, within 1.5U** (Helm holds there; the hub's pull is about half a unit a second, nothing to fight):
  - **Relay hails the hub** → the fragments aboard, by name and ring ("Fragment II (ring broken in three places,
    turned 15°)") → it "turns in its socket, and catches".
  - **Engineering's button** (Engineering, Engineering+ and Single Pilot; only within 1.5U, only with the coupler):
    - **Power the socket**: a purple beam from the ship to the hub, 15 energy a second; after 20 seconds of steady
      power the fragment locks, its socket lights, its database entry says "Seated in the hub".
    - **Power the hub** (nothing presented): 5 seconds of power, then the hub fires a yellow **guide beam** toward the
      nearest fragment still out there, with a **wedge** on every radar map ("The hub's beam") for 20 seconds, then it
      goes. The wedge is ±24° with one piece seated and narrows 2° for each more (never under ±3°). **One look per
      seated piece**: the hub stays dark until the next is seated. Relay's log gives the bearing.
    - **Cut the power** stops a run. Leaving 1.5U or running the batteries dry also stops it ("Try again"); nothing is
      lost.
- **Lisk's hints** (docked at Ostia Highport, `[SPECIAL] Professor Lisk`, hunt or gate): one more each time.
  1. "These are counts... one staff, and a digit at each corner."
  2. "The corners are places: units at the top right, then tens, hundreds, thousands..."
  3. "...The tall staff is a place in a list; the short one tells you where its word goes."

  **Ask about the hub** repeats how the hub works.

### Gate (twelve seated)

- Objective "Speak the phrase". **Relay hails the hub → Speak the phrase**: twelve steps, each offering six words
  (sorted, the same six every time) and **Start again**. No word is marked right or wrong along the way; after the
  twelfth, either the ring **dims** ("Nothing is lost": **Speak the phrase again**) or it **answers**.
- Then objective "Open the gate": Engineering's **Open the gate** holds the beam for **60 seconds at about 17 energy a
  second** (about 1,000 in all): full batteries, power to the reactor, Helm inside 1.5U the whole minute. Out of
  reach or dry, it fails; try again.
- The gate opens: the hub becomes a wormhole ("The gate", 2.5U), objective "Fly through the gate".

### Done (through)

Flying into the gate's heart sends the ship far beyond the charts. A pop-up on Science and a message on every screen ("Through the
gate. What lies beyond is another story."), then, **20 seconds later, the victory screen**: the session ends. In later
sessions the arc stays done and the hub is gone.

## The answer

Each glyph is two **Cistercian numerals** (a medieval monks' system: one upright staff; a digit 1-9 is a small stroke
shape at a corner: units top right, tens top left, hundreds bottom right, thousands bottom left; an empty corner is
zero) inside a broken ring, with a hollow-tipped tick at the top. The **short staff** is the word's place in the
phrase; the **tall staff** is its number in the **BIP-39 word list** (the list Bitcoin wallets use for seed phrases;
also Lisk's Lexicon). In order, the twelve words are the makers' message, terse as a rough translation:

> **twelve voice one song, open gate, enter, truth wait beyond, welcome family**

The twelve fragments are twelve voices; sung together they open the gate, and beyond it the makers greet the crew as
kin (who they are is still never said). Until 2026-12-30 the phrase was twelve random words; the user asked for a
message. It is also a valid BIP-39 phrase (so "welcome family", not "welcome home": "home" failed its checksum), a
puzzle only: **never funded, never to be used as a wallet**.

| Place | Word number | Word |
|---|---|---|
| 1 | 1880 | twelve |
| 2 | 1963 | voice |
| 3 | 1237 | one |
| 4 | 1657 | song |
| 5 | 1241 | open |
| 6 | 770 | gate |
| 7 | 603 | enter |
| 8 | 1870 | truth |
| 9 | 1971 | wait |
| 10 | 174 | beyond |
| 11 | 1994 | welcome |
| 12 | 660 | family |

The phrase is the same in every campaign (the glyphs are image files); where each fragment lies, and so its bearing
and the order it is found in, changes per campaign. **List fragments** shows this campaign's draw and the phrase.

## GM console

**Missions… → Twelve Fragments**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off (the draw is cleared too) / let it start again |
| `→ Scatter` | Nothing found; the eight early fragments out; the same draw |
| `→ Lisk` | As Scatter, plus the hook rumor (Lisk's hail if a fragment is aboard) |
| `→ Hunt` | The breakthrough made: one fragment (the first early spot's) shown to her, hers aboard, the coupler fitted, the Lexicon in |
| `→ Gate` | All twelve found and seated |
| `→ Done: Through` | The arc over, as if the crew flew through (no ending screen from a jump) |

Helpers, shown only in their phases:
- **Ship → Hub** (all phases), **Ship → Ostia** (lisk, hunt, gate), **Ship → Fragment** (scatter, lisk, hunt: the
  nearest fragment still lying in space): put the ship 5U away.
- **List fragments** (all phases): the draw (each spot, its sector, its place, found / seated / out of phase), Lisk's
  place, and the phrase.
- **Scan fragment** (scatter, lisk, hunt): the nearest fragment fully scanned (for when Science can't).
- **Give a fragment** (scatter, lisk, hunt): the nearest fragment taken aboard, wherever the ship is.
- **Seat a fragment** (hunt): the next one aboard seated (the gate phase follows the twelfth).
- **Speak the phrase** / **Open the gate** (gate): skip the words / the minute of power.

A jump removes the hub, anomalies, fragments, beams and wedge, takes the coupler off (the hull is rebuilt from its
template with the other upgrades) and clears the arc's flags except the draw, then replays the phases before the
target.

## Exports

| Flag | Values |
|---|---|
| `fragments_arc_done` | `"through"`: the crew flew through the gate (for a future scenario) |

Rewards: no credits or standing. The **resonance coupler** (gift upgrade, `missions/fragments/coupler.lua`), kept.
Achievements (hidden): **Unknown Salvage** (a fragment aboard), **Six of Twelve** (six aboard), **We Read It First**
(the hub found before Lisk), **Through the Gate**.

Science DB: the **Ancient Alien Artifacts** section (a fragment entry each, with glyph; the Analysis; the hub; Lisk's
Lexicon in eight parts) and Lisk's People entry. All of it follows the flags (`M.dbSync`, run at every `SCIDB.sync`).

The doors: the first fragment aboard wakes the makers' doors (`DOORS.wake()`, the `doors` world plugin, also on a
loaded save that already has one). They are a world plugin, not part of the arc: see "World Plugins: Doors" in
[GM_GUIDE.md](GM_GUIDE.md). The arc tells them which ship they answer (`M.attuned`, registered with
`DOORS.attunedBy`, 2026-12-28): the ship with an artifact aboard (found, not seated): the Magpie, or the Finch while
one it picked up rides in it (until it docks back in its clamp), or the Magpie with Lisk's coupler fitted; never
another crew's ship. A door shows itself (its shimmer, and the enemy flag the beams need) only to that ship, and
Science's reading of it names what answers ("From the artifacts in the Magpie's hold, a faint warmth answers it."),
stronger as that ship closes.

## Design notes

- **State** (`st`): `hub`, `anoms` (spot → anomaly), `frags` (place → fragment in space), `pickable`, `sockets`,
  `presented`, `run` (the coupler at work), `beam`, `guide`, `phrase` (Relay's choices so far), `ending`.
- **Saved flags:** `fragments_layout` ("spot=place,...,lisk=place"), `fragments_found` and `fragments_seated` (places,
  in order), `fragments_guides` (looks used), `fragments_read_first`, `fragments_breakthrough`, `fragments_hints`,
  `fragments_phrase`, `fragments_gate_open`, `fragments_arc_done`, `fragments_met_lisk`.
- **Anomalies** are bare entities: a position, the engine's `gravity` (`range` 2000, `force` 0.3; the pull's speed is
  range² × force ÷ distance²: 0.3 units a second at the edge, 4.8 at 0.5U) and a gravity radar signature. After the breakthrough
  the range is 3000 with the force scaled down, so the ring is wider and the pull the same. The engine draws the range
  as a faint circle on every radar near it. Rocks and mines within reach (3.2U) are moved out once a session, or they
  would fall in and pile up on the fragment; orbiting rocks are left (their orbit places them every frame).
- **The hub** is an Asteroid (no explosion on touch, no spin) at (31, 8) with its own pull (1500, 0.3). Planned at
  (24, 4), inside the belt; the lab look (2026-12-14) found six belt rocks within 5U there, one at 1.45U that would have
  fallen onto it in about 25 minutes, so it moved past the belt's end: no rock within 6U (the nearest 6.6U), none
  moved in a minute, and a ship holding 1.2U off drifts 5 units in 10 seconds. The test checks no rock is within the
  open gate's reach.
- **The gate** is the hub's own gravity made a stock wormhole's (range 2500, force 50, `wormhole_target` 420U south,
  `on_teleportation`), with the wormhole billboard and radar icon. The callback runs inside the engine's gravity
  update, so the arc ends 0.1 s later, not in it.
- **History (2026-12-16, playtest):** a two-step scan (depth 2) left a fragment "unknown" after the first scan with no
  second one offered, so it is one scan now (complexity 3, depth 1) that renames it "Ancient artifact" with a gold blip;
  the database entries give the grid square only (coordinates mean nothing to the crew); the glyphs' two numbers were
  drawn further apart.
- **Fragments** are Artifacts (stock models 1-8), scan complexity 3, depth 1; `onPickUp` is set only once the arc
  ship has fully scanned one. Any player ship can then pick it up (it counts for the campaign).
- **The coupler's button** is one custom button (`frag_coupler_<station>`) whose label follows `M.buttonLabel()`.
- **Spots** (`M.SPOTS`): 23 candidates vetted on 2026-12-14 (25U or more from every port, 8U from every freighter lane;
  the test checks the ports). Late: the Concord Core, the Pale Sun and past the eastern edge.
- **The phrase and glyphs** come from `tools/make_glyphs.py` (inputs and licence in `tools/fragments/README.md`):
  `missions/fragments/data.lua` (`FRAGDATA`) and the twelve PNGs, with neutral file names. Each fragment's ring (2-4
  gaps, turned 0-45°) is the shape its socket fits. `check.py` fails if they are stale. The phrase is the words in
  `tools/fragments/phrase.txt` (since 2026-12-30; it was 128 random bits): to change the message, edit that file and
  run the tool, which refuses a word not in the list or a last word that fails the BIP-39 checksum (and lists the
  last words that fit). Changing it changes every glyph, so do it before a group has written the marks down.
- **The phrase step:** six words a step, the right one and five fixed decoys (`(word + k·331 + step·97) mod 2048`),
  sorted. With no per-step feedback a guess is 1 in 6¹².
- **Rumor categories:** `FRAG_SEED` (priority 2, scatter and lisk), `FRAG_HOOK` (priority 5, lisk).
- **Not done from the plan:** the anomalies are not marked on Relay's map after the breakthrough (that would give
  every spot away at once; the guide beam does the guiding); Science can't scan an empty anomaly (it has nothing to
  select).
- **Open playtest questions:** is 20 seconds of steady power the right feel; is the gate's minute too long a hold; do
  crews spot the Cistercian numerals or need Lisk's hints; does the 2U ring get noticed in passing; now the phrase is
  a message, can a crew that read only some glyphs guess the rest from sense among the six words a step (the decoys
  are unrelated words), and is that a fair shortcut.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/fragments` (`tests/arcs/fragments.lua`): the draw and its rules, the world,
scanning and pick-up, the database, We Read It First, Lisk and the breakthrough, the coupler (drain, out of reach,
seating, the guide beam), the next session, the phrase (wrong, then right), the gate's drain, flying through, Lisk's
hints, every GM state and Disable. Not covered: how the pull, beams, wedge and glyphs look on the consoles, and the
scan minigame (scans are set).
