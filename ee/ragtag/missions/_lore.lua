-- ee/ragtag/missions/_lore.lua
-- The story's secrets in the Science database: what the arcs reveal, registered with the Science DB
-- (SCIDB.defineLore, SCIDB.defineReveal) and unlocked by the arcs (SCIDB.unlock, SCIDB.rule). Loaded by
-- missions.lua before the arcs. The Science DB plugin (world/sciencedb.lua) only knows what any spacer
-- knows: the Maw is restricted, the Hollow are unknown. Who unlocks what:
--   maw_full            the Boneyard archive (Ashgrave research) and the Maw arc (its rewrite once awake)
--   hollow_true_nature  the Boneyard archive
--   ashgrave_research, synthesis_details   the Boneyard archive
--   ledger_findings     the Ledger, when the AI reaches Rezkov

-- The Maw region, once the crew knows what the Concord sealed there.
SCIDB.defineReveal("maw_full", "region_maw",
    "The innermost region, orbiting the blue-white Pale Sun. Home to the Hollow. " ..
    "Concord sealed access twenty years ago without public explanation. " ..
    "Expeditions have a near-total loss rate. The ones who come back don't talk about it. " ..
    "Long-range scans show no stations, no debris fields — only Hollow ship signatures " ..
    "and electromagnetic anomalies consistent with large-scale biological activity.",
    { ["Star"] = "Pale Sun (blue-white)", ["Law"] = "Concord-restricted", ["Danger"] = "Extreme" })

-- The Hollow, once the Ashgrave archive is read.
SCIDB.defineReveal("hollow_true_nature", "faction_hollow",
    "Former human colonists from Pale Sun settlements. Subjects of Concord " ..
    "Project Ashgrave Synthesis — a neural cohesion compound administered without " ..
    "consent in Maw-adjacent colonial water supplies approximately 20 years ago. " ..
    "Compound caused progressive cognitive transformation: initial compliance effects " ..
    "followed by catastrophic cascade. Subjects developed collective behavior, " ..
    "loss of individual cognition, and extreme aggression toward outsiders. " ..
    "Concord withdrew and sealed the sector. The Hollow are what remained. " ..
    "Phase II reversal protocols were developed but abandoned when Phase III " ..
    "subjects proved unresponsive. Protocol data exists in Ashgrave research archives.",
    { ["Origin"] = "Human: Concord test subjects", ["Status"] = "Ongoing — self-sustaining", ["Reversal"] = "Phase II protocol (theory)" })

SCIDB.defineLore{key = "lore_ashgrave", section = "records", name = "Ashgrave Research", lock = "ashgrave_research",
    locked = "[ CLASSIFIED — Concord security clearance required ]",
    text = "Project Ashgrave Synthesis. Concord applied research division, " ..
        "active during and immediately after the Settlement War.\n\n" ..
        "Objective: develop a neural cohesion compound to increase social compliance " ..
        "and reduce resistance behaviors in difficult colonial environments.\n\n" ..
        "Phase I–II results: compound administered via water supply to Pale Sun " ..
        "colonial settlements without subject consent. Initial results exceeded " ..
        "projections. Populations became cooperative, conflict rates dropped, " ..
        "Concord administrative efficiency improved.\n\n" ..
        "Phase III: catastrophic cascade. Compound continued transforming subjects " ..
        "beyond target threshold. Progressive loss of individual cognition. " ..
        "Emergence of collective behavior and extreme aggression toward outsiders. " ..
        "Electromagnetic hypersensitivity. Self-sustaining and transmissible.\n\n" ..
        "Resolution: research station sealed, population quarantined, sector access " ..
        "restricted by emergency order. Phase II reversal protocols shelved — " ..
        "Phase III subjects unresponsive in initial trials. Data archived at Ashgrave Annex.",
    kv = { ["Classification"] = "Destroy on intercept", ["Status"] = "Research discontinued", ["Reversal"] = "Archived, not destroyed" }}

SCIDB.defineLore{key = "lore_synthesis", section = "records", name = "The Synthesis", lock = "synthesis_details",
    locked = "[ CLASSIFIED — Concord security clearance required ]",
    text = "The Ashgrave Synthesis compound. Developed by Concord applied research " ..
        "as a population management tool during the Settlement War.\n\n" ..
        "Key properties:\n" ..
        "- Self-sustaining after Phase II threshold: does not require continued dosing\n" ..
        "- Transmissible through close proximity exposure (Phase III subjects)\n" ..
        "- Responds to specific electromagnetic frequencies — basis for Phase II reversal protocol\n" ..
        "- Not alien in origin. Entirely Concord-developed. Peer-reviewed within " ..
        "Concord research division and approved at senior level.\n\n" ..
        "Phase II reversal: a targeted electromagnetic broadcast at the documented " ..
        "frequency induces Synthesis dormancy. Effective on Phase I and II subjects. " ..
        "Phase III efficacy untested due to research termination. " ..
        "Broadcast source must be within range of the subject population. " ..
        "Duration: 90 seconds minimum for dormancy cascade to initiate.",
    kv = { ["Type"] = "Engineered bio-compound", ["Reversible"] = "Phase II broadcast protocol", ["Broadcast freq."] = "Ashgrave archive, Phase II" }}

-- The Ledger arc: the AI's findings, unlocked when the AI reaches Rezkov.
SCIDB.defineLore{key = "lore_ledger", section = "records", name = "The Containment Ledger", lock = "ledger_findings",
    locked = "[ ENCRYPTED — no matching records recovered ]",
    text = "Twenty years of Concord Treasury transfers through one account that never closed, " ..
        "recovered by a program planted in the Concord accounting system at Waypoint Galen.\n\n" ..
        "The account is coded CX-0, 'Contingent Reserve'. Its line items read 'Maw containment' " ..
        "and 'Ashgrave remediation': maintenance for Relic drones that officially stood down " ..
        "after the Settlement War, upkeep for an archive at Ashgrave that officially does not " ..
        "exist, and patrol costs for a sector that is officially empty.\n\n" ..
        "Every transfer is signed. The recurring signatories:\n" ..
        "- Aurelian Voss, Deputy Secretary of the Treasury (authorising signatory, all twenty years)\n" ..
        "- Rear Admiral Corin Hale, Fleet Logistics (drone maintenance and Boneyard patrols)\n" ..
        "- Director Mireille Tan, Applied Research Division (Ashgrave archive upkeep)\n" ..
        "The original appropriation was approved in closed session by the Concord Council's " ..
        "Standing Committee on Security. The session minutes are sealed.\n\n" ..
        "Orlan Rezkov holds the ledger. He has not released it.",
    kv = { ["Account"] = "CX-0 'Contingent Reserve'", ["Duration"] = "20 years, still open",
           ["Signatories"] = "Voss, Hale, Tan", ["Status"] = "Held by Rezkov, unreleased" }}
