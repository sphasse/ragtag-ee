# Sandbox Campaign - Quick Start

## What Is This?

**The Drift**: an open-play EmptyEpsilon campaign. The crew goes where it likes and takes the work it likes,
and its credits, upgrades and standing carry over from session to session. Story arcs turn up on their own as the
crew earns standing and upgrades its ship (fifteen of them, building to a two-part finale), so there is no fixed
plot to follow, but there is a story to find. Good for:
- First-time crews learning EmptyEpsilon (the early sessions are jobs, salvage and the odd patrol)
- A long-running group that wants a campaign
- Trying the AI director as a GM's note-taker
- Just having fun flying a spaceship with friends

## The 5-Minute Setup

### 1. Game Server PC
```bash
# Install the scenarios
python tools/install.py --ee /path/to/EmptyEpsilon

# Enable HTTP API in options.ini:
httpserver=8080

# Start EmptyEpsilon as server
# Select scenario: "The Drift"
```

### 2. AI PC (Optional)
```bash
# Install Ollama (or another local LLM server)
ollama pull qwen2.5:14b  # or any 8B-14B instruction model

# Set context length (important!)
export OLLAMA_CONTEXT_LENGTH=8192

# Configure director
cd director
cp config.example.toml config.toml
# Edit config.toml: set [ee] url to game server IP, [llm] model to your model

# Run director
python main.py

# Open web console
# http://<ai-pc-ip>:8765
```

### 3. Players Connect
Crew connects to stations as usual. Start docked at Port Vesper with a modest ship and some credits.

## What to Expect

### First Session (1-2 hours)
- Learn the controls and stations
- Get welcomed by Port Vesper dockmaster
- Buy your first upgrade (hull plating or shields)
- Explore nearby safe zones (Border, Rim)
- Try some salvage in asteroid fields
- Maybe encounter some Corsair scouts
- Dock at another station, end session

### Later Sessions
- Credits and upgrades carry over
- Explore more dangerous regions (better salvage)
- The AI director (if you run it) keeps a summary of each session for the GM
- Story arcs start as the crew grows: a fixer's job first, then rescues, heists, fleet battles, and a finale
- Fight for purses at the Pit once the ship is well upgraded
- Get powerful enough to visit deadly zones

## Files Created

```
scenarios/sandbox/
├── scenario_80_ragtag.lua      # Main scenario
├── bible.md                    # Story context for AI director
├── README.md                   # Campaign overview
└── GM_GUIDE.md                 # Detailed GM reference
```

## Testing Status

Run `python tools/check.py`, then `python3 tools/smoke_test.py --launch <EmptyEpsilon dir>` and
`python3 tools/game_tests.py --ee <EmptyEpsilon dir>` (see README, "Testing").

## Recommended Settings for First Session

- **Campaign**: Fresh start
- **Starting Credits**: Comfortable (500)
- **Director**: On (it makes no difference to the game; it only lets a running director listen)

## The AI Director

The director is observation-only: it watches the session and writes private notes and summaries
for the GM. It cannot hail the crew, spawn anything or change the campaign. Once the web console
is open, try a standing directive such as "summarise what the crew has done every ten minutes",
or use **Say** to speak to the crew as a station yourself.

## The Universe At A Glance

**Safe Zones** (start here):
- The Core: Rich Concord stations, expensive upgrades
- The Border: Port Vesper, independent traders
- The Rim: Frontier stations, good variety

**Risky Zones** (2-3 upgrades needed):
- The Gauntlet: Corsair ambush territory, good salvage
- The Shroud: nebula, blind sensors, and Shroud Raiders (always hostile)
- The Deep Shroud: the biggest nebula, blinder still, Shroud Raiders
- The Pit (south of the Deep Shroud): a fighting ring; bouts for a purse once the ship has 1,000 cr of upgrades

**Dangerous Zones** (5+ upgrades needed):
- Blackwater Reach: Corsair haven
- The Boneyard: War drones guard wrecks

**Deadly Zone** (avoid until very upgraded):
- The Maw: Unknown hostile faction, nobody comes back

## Campaign Save Location

Server's `scriptstorage.json`, key: `ragtag.campaign.sandbox`

The GM's **Backup campaign** keeps up to six restore points in the same storage. The director keeps its own
session summaries in `director/director_memory.json`.

## Next Steps

1. **The story arcs**: they start by themselves; the GM's **Missions...** button shows each one, what it waits
   for, and lets you start, skip or replay it (the arcs and their GM guides: `docs/GM_GUIDE.md`)
2. **The Short Haul**: a one-evening race between crews, in the same release
3. **Create Your Own**: use the sandbox as a template
4. **Contribute**: add universe extensions or new scenarios (see CONTRIBUTING.md)

## Need Help?

- **GM Guides**: `docs/GM_GUIDE.md` (running a session, the story arcs) and `scenarios/sandbox/GM_GUIDE.md`
  (every button and setting in detail)
- **Player Guide**: `docs/PLAYER_INTRO.md` (spoiler-free; hand it to the crew)
- **Framework docs**: `.claude/skills/empty-epsilon-scenarios/references/`
- **Architecture**: `docs/architecture.md`
- **Main README**: `README.md`

## Known Limitations

- No fixed plot: story arcs start when their conditions are met (or from the GM "Missions..." menu), and they
  belong to the campaign's primary ship (the Magpie); other crews' ships work the job boards
- The director is optional and does not create content
- Sessions are as long/short as you want (no fixed length)
- Universe is large—players might feel lost at first (the Science database and station rumours help)

Have fun exploring the Drift! 🚀
