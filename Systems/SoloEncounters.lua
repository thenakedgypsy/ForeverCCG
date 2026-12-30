--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
TTS.Engine = TTS.Engine or {}
local E = TTS.Engine
local L = TTS.L

-- =========================================================================
-- SOLO ENCOUNTERS
-- Zone Gauntlet: one opponent per zone playing that zone's 10 creatures; winning grants
-- the zone's reward card (<ZONE>11 unless its ZONES row names another). Dungeons: the dungeon's creatures plus its BOSSxx
-- card(s) under one or two boss rules; winning grants the dungeon's reward card.
--
-- Encounter fields:
--   kind        "zone" | "dungeon" | "raid" | "practice"
--               A raid works like a dungeon (TTS:IsInstanceEncounter), but never counts towards
--               the campaign prizes and is never a Daily or Eternity Draft opponent.
--   name        shown in the select window
--   opponent    display name used for E.opponent (dungeons: the first boss)
--   zone        the deck is built from creatures carrying this zone tag
--   life        AI starting life
--   ai          AI profile: dummy | basic | tactical | expert (see AI.lua)
--   reward      card id granted for a win (1 copy per win, up to 4)
--   requires    nil (open) | { cleared = { ids } } (any one cleared; all = true: every one)
--               | { killed = "BOSSxx" }
--               Zones need a connected zone cleared (TTS.SoloConnections); a dungeon needs
--               the zone it sits in cleared.
--   map         { continent, x, y } button position on the select map (UI\SoloMapData.lua)
--   bosses      dungeon boss card ids
--   rules       boss rule ids, see TTS.EncounterRules below
--   background  { map = "<WorldMap folder>" } or
--               { loadscreen = "<Glues\LoadingScreens file>", wide = bool, map = ..., tint = { r, g, b } }
-- =========================================================================
TTS.SoloEncounters = {}
local ENC = TTS.SoloEncounters

-- Zones that are open from the start
local START_ZONES = { ELW = true, TIR = true, DUR = true, MUL = true, TEL = true, ZEP = true }

-- id, zone, opponent, world map folder, AI profile, reward card (nil = <id>11)
local ZONES = {
    -- Eastern Kingdoms
    { "ELW", "Elwynn Forest",        "Elwynn Exterminators",            "Elwynn",              "basic" },
    { "DUN", "Dun Morogh",           "Dun Morogh Defenders",            "DunMorogh",           "basic" },
    { "TIR", "Tirisfal Glades",      "Tirisfal Tormentors",             "Tirisfal",            "basic" },
    { "WES", "Westfall",             "Westfall Wreckers",               "Westfall",            "basic" },
    { "LOC", "Loch Modan",           "Loch Modan Looters",              "LochModan",           "basic" },
    { "SIL", "Silverpine Forest",    "Silverpine Skulkers",             "Silverpine",          "basic" },
    { "RED", "Redridge Mountains",   "Redridge Raiders",                "Redridge",            "tactical" },
    { "DSK", "Duskwood",             "Duskwood Dreadstalkers",          "Duskwood",            "tactical" },
    { "WET", "Wetlands",             "Wetlands Warband",                "Wetlands",            "tactical" },
    { "HIL", "Hillsbrad Foothills",  "Hillsbrad Harriers",              "Hilsbrad",            "tactical" },
    { "ALT", "Alterac Mountains",    "Alterac Ambushers",               "Alterac",             "tactical" },
    { "ARA", "Arathi Highlands",     "Arathi Avengers",                 "Arathi",              "tactical" },
    { "STV", "Stranglethorn Vale",   "Stranglethorn Stalkers",          "Stranglethorn",       "expert" },
    { "BAD", "Badlands",             "Badlands Bruisers",               "Badlands",            "expert" },
    { "SWA", "Swamp of Sorrows",     "Swamp of Sorrows Slitherers",     "SwampOfSorrows",      "expert" },
    { "HIN", "The Hinterlands",      "Hinterlands Headhunters",         "Hinterlands",         "expert" },
    { "SEA", "Searing Gorge",        "Searing Gorge Scorchers",         "SearingGorge",        "expert" },
    { "BLA", "Blasted Lands",        "Blasted Lands Bloodbringers",     "BlastedLands",        "expert" },
    { "BUR", "Burning Steppes",      "Burning Steppes Brutes",          "BurningSteppes",      "expert" },
    { "WPL", "Western Plaguelands",  "Western Plaguelands Wretches",    "WesternPlaguelands",  "expert" },
    { "EPL", "Eastern Plaguelands",  "Eastern Plaguelands Eradicators", "EasternPlaguelands",  "expert" },
    { "RIV", "Riverglades",          "Riverglades Renegades",           "Riverglades",         "expert" },
    -- Kalimdor
    { "DUR", "Durotar",              "Durotar Despoilers",              "Durotar",             "basic" },
    { "MUL", "Mulgore",              "Mulgore Marauders",               "Mulgore",             "basic" },
    { "TEL", "Teldrassil",           "Teldrassil Tricksters",           "Teldrassil",          "basic" },
    { "DAR", "Darkshore",            "Darkshore Drifters",              "Darkshore",           "basic" },
    { "BRN", "The Barrens",          "Barrens Bandits",                 "Barrens",             "basic" },
    { "STO", "Stonetalon Mountains", "Stonetalon Saboteurs",            "StonetalonMountains", "tactical" },
    { "ASH", "Ashenvale",            "Ashenvale Assassins",             "Ashenvale",           "tactical" },
    { "THO", "Thousand Needles",     "Thousand Needles Thrashers",      "ThousandNeedles",     "tactical" },
    { "DES", "Desolace",             "Desolace Defilers",               "Desolace",            "tactical" },
    { "DUS", "Dustwallow Marsh",     "Dustwallow Drowners",             "Dustwallow",          "expert" },
    { "FER", "Feralas",              "Feralas Fangs",                   "Feralas",             "expert" },
    { "TAN", "Tanaris",              "Tanaris Tomb Raiders",            "Tanaris",             "expert" },
    { "AZS", "Azshara",              "Azshara Abominations",            "Aszhara",             "expert" },
    { "FEL", "Felwood",              "Felwood Fiends",                  "Felwood",             "expert" },
    { "UNG", "Un'Goro Crater",       "Un'Goro Usurpers",                "UngoroCrater",        "expert" },
    { "SLI", "Silithus",             "Silithus Swarm",                  "Silithus",            "expert" },
    { "WIN", "Winterspring",         "Winterspring Wendigos",           "Winterspring",        "expert" },
    { "HYJ", "Mount Hyjal",          "Hyjal Harrowers",                 "Hyjal",               "expert" },
    { "ZEP", "Zephras Isle",         "Zephras Zealots",                 "ZephrasIsle",         "expert", "ZEP13" },
}

-- Zones that border each other (and the Deeprun Tram between Elwynn and Dun Morogh).
-- Clearing a zone opens every zone connected to it. oneWay: only the first opens the second
-- (an island reached from one zone, which shouldn't be listed as a way into that zone).
TTS.SoloConnections = {
    -- Eastern Kingdoms
    { "ELW", "WES" }, { "ELW", "RED" }, { "ELW", "DSK" }, { "ELW", "DUN" },
    { "DUN", "LOC" }, { "LOC", "WET" }, { "LOC", "BAD" },
    { "WES", "DSK" }, { "RED", "DSK" }, { "RED", "BUR" }, { "RED", "SWA" },
    { "DSK", "STV" }, { "DSK", "SWA" }, { "SWA", "BLA" },
    { "BUR", "SEA" }, { "SEA", "BAD" },
    { "WET", "ARA" }, { "ARA", "HIL" }, { "ARA", "HIN" },
    { "HIL", "ALT" }, { "HIL", "SIL" }, { "HIL", "HIN" },
    { "ALT", "SIL" }, { "ALT", "WPL" }, { "SIL", "TIR" }, { "TIR", "WPL" },
    { "WPL", "EPL" }, { "WPL", "HIN" }, { "HIN", "EPL" },
    { "RIV", "RED" }, { "RIV", "BUR" }, { "RIV", "BAD" }, { "RIV", "SWA" },
    -- Kalimdor
    { "TEL", "DAR" }, { "DAR", "ASH" },
    { "ASH", "AZS" }, { "ASH", "FEL" }, { "ASH", "STO" }, { "ASH", "BRN" }, { "FEL", "WIN" },
    { "HYJ", "FEL" }, { "HYJ", "WIN" },
    { "DUR", "BRN" }, { "MUL", "BRN" }, { "MUL", "STO" },
    { "BRN", "STO" }, { "BRN", "DUS" }, { "BRN", "THO" },
    { "STO", "DES" }, { "DES", "FER" }, { "FER", "THO" },
    { "THO", "TAN" }, { "TAN", "UNG" }, { "UNG", "SLI" },
    { "FER", "ZEP", oneWay = true },
}

-- The zone each dungeon's entrance is in; clearing that zone opens the dungeon
TTS.SoloDungeonZone = {
    RFC = "DUR", DMS = "WES", WCV = "BRN", SFK = "SIL", BFD = "ASH", STK = "ELW", GNO = "DUN",
    RFK = "BRN", SMO = "TIR", RFD = "BRN", ULD = "BAD", ZFK = "TAN", MAR = "DES", SUN = "SWA",
    BRD = "SEA", BRS = "BUR", DMA = "FER", SCH = "WPL", STR = "EPL",
    -- WoW Forever dungeons
    HOT = "DUN", ROL = "TIR", EXC = "WET", DAL = "ALT", TDC = "STV", KRD = "RIV", ALZ = "DUS", BMH = "AZS", SHT = "UNG",
    -- Raids
    ONY = "DUS", BRW = "WIN", HYS = "HYJ",
}

local neighbours = {}
for _, link in ipairs(TTS.SoloConnections) do
    local a, b = link[1], link[2]
    neighbours[a] = neighbours[a] or {}
    neighbours[b] = neighbours[b] or {}
    if not link.oneWay then table.insert(neighbours[a], b) end
    table.insert(neighbours[b], a)
end

for i, z in ipairs(ZONES) do
    ENC[z[1]] = {
        id = z[1], kind = "zone", order = i,
        name = z[2], zone = z[2], opponent = z[3],
        life = 20, ai = z[5],
        reward = z[6] or (z[1] .. "11"),
        requires = (not START_ZONES[z[1]]) and { cleared = neighbours[z[1]] } or nil,
        background = { map = z[4] },
    }
end

-- id, dungeon (zone tag), boss cards, AI life, rules, reward, AI profile, loading screen, fallback map
local DUNGEONS = {
    { "RFC", "Ragefire Chasm",    { "BOSS01" },                               20, { "HEAD_START" },                     "RFC08", "tactical", "LoadScreenRagefireChasm",    "Durotar" },
    { "DMS", "The Deadmines",     { "BOSS02" },                               25, { "REINFORCEMENTS" },                 "DMS12", "tactical", "LoadScreenDeadmines",        "Westfall" },
    { "WCV", "Wailing Caverns",   { "BOSS03" },                               25, { "AWAKENING" },                      "WCV13", "tactical", "LoadScreenWailingCaverns",   "Barrens" },
    { "SFK", "Shadowfang Keep",   { "BOSS04" },                               25, { "OPENING_BOSS" },                   "SFK13", "tactical", "LoadScreenShadowfangKeep",   "Silverpine" },
    { "BFD", "Blackfathom Deeps", { "BOSS05" },                               25, { "REINFORCEMENTS" },                 "BFD12", "tactical", "LoadScreenBlackfathomDeeps", "Ashenvale" },
    { "STK", "The Stockade",      { "BOSS06" },                               25, { "REINFORCEMENTS" },                 "STK08", "tactical", "LoadScreenStormwindStockade", "Elwynn" },
    { "GNO", "Gnomeregan",        { "BOSS07" },                               30, { "HEAD_START" },                     "GNO09", "tactical", "LoadScreenGnomeregan",       "DunMorogh" },
    { "RFK", "Razorfen Kraul",    { "BOSS08" },                               25, { "OPENING_BOSS" },                   "RFK13", "tactical", "LoadScreenRazorfenKraul",    "Barrens" },
    { "SMO", "Scarlet Monastery", { "BOSS09", "BOSS10", "BOSS11", "BOSS12" }, 30, { "NEXT_BOSS" },                      "SMO14", "expert",   "LoadScreenMonastery",        "Tirisfal" },
    { "RFD", "Razorfen Downs",    { "BOSS13" },                               30, { "ENRAGE" },                         "RFD08", "expert",   "LoadScreenRazorfenDowns",    "Barrens" },
    { "ULD", "Uldaman",           { "BOSS14" },                               30, { "AWAKENING" },                      "ULD13", "expert",   "LoadScreenUldaman",          "Badlands" },
    { "ZFK", "Zul'Farrak",        { "BOSS15" },                               30, { "REINFORCEMENTS" },                 "ZFK12", "expert",   "LoadScreenZulFarrak",        "Tanaris" },
    { "MAR", "Maraudon",          { "BOSS16" },                               30, { "HEAD_START" },                     "MAR13", "expert",   "LoadScreenMaraudon",         "Desolace" },
    { "SUN", "Sunken Temple",     { "BOSS17" },                               30, { "ENRAGE" },                         "SUN13", "expert",   "LoadScreenSunkenTemple",     "SwampOfSorrows" },
    { "BRD", "Blackrock Depths",  { "BOSS18" },                               35, { "OPENING_BOSS", "REINFORCEMENTS" }, "BRD23", "expert",   "LoadScreenBlackrockDepths",  "SearingGorge" },
    { "BRS", "Blackrock Spire",   { "BOSS19", "BOSS20" },                     35, { "NEXT_BOSS" },                      "BRS20", "expert",   "LoadScreenBlackrockSpire",   "BurningSteppes" },
    { "DMA", "Dire Maul",         { "BOSS21", "BOSS22", "BOSS23" },           35, { "NEXT_BOSS" },                      "DMA19", "expert",   "LoadScreenDireMaul",         "Feralas" },
    { "SCH", "Scholomance",       { "BOSS24" },                               35, { "REINFORCEMENTS", "ENRAGE" },       "SCH18", "expert",   "LoadScreenScholomance",      "WesternPlaguelands" },
    { "STR", "Stratholme",        { "BOSS25", "BOSS26" },                     40, { "NEXT_BOSS", "ENRAGE" },            "STR21", "expert",   "LoadScreenStrathome",        "EasternPlaguelands" },
    -- WoW Forever dungeons (16:9 loading screens)
    { "HOT", "The Hall of Thanes", { "BOSS27" },                              25, { "REINFORCEMENTS" },                 "HOT12", "tactical", "Camelot160\\Main\\LoadScreen_Camelot_OldIronforge",      "Ironforge" },
    { "ROL", "Ruins of Lordaeron", { "BOSS28" },                              25, { "AWAKENING" },                      "ROL16", "tactical", "Camelot160\\Main\\LoadScreen_Camelot_RuinsOfLordaeron", "Tirisfal" },
    { "EXC", "Excavation Site",    { "BOSS29" },                              30, { "AWAKENING" },                      "EXC17", "expert",   "Camelot160\\Main\\LoadScreen_Camelot_Excavation",       "Wetlands" },
    { "DAL", "City of Dalaran",    { "BOSS30" },                              30, { "AWAKENING", "ENRAGE" },            "DAL22", "expert",   "Camelot160\\Main\\LoadScreen_Camelot_Dalaran",          "Alterac" },
    -- Loading screens newer than the listfile go by file data ID (client LoadingScreens.MainImageFileDataID)
    { "TDC", "The Drowned City",   { "BOSS31" },                              30, { "REINFORCEMENTS" },                 "TDC20", "expert",   7963741,                                                      "Stranglethorn" },
    { "KRD", "Krol'dok Stronghold", { "BOSS33" },                             30, { "OPENING_BOSS" },                   "KRD11", "expert",   7963780,                                                      "Riverglades" },
    { "ALZ", "Alcaz Prison",       { "BOSS32" },                              35, { "REINFORCEMENTS", "ENRAGE" },       "ALZ17", "expert",   7963734,                                                      "Dustwallow" },
    { "BMH", "Blackmaw Hold",      { "BOSS34" },                              40, { "NEXT_BOSS", "ENRAGE" },            "BMH24", "expert",   7963784,                                                      "Aszhara" },
    { "SHT", "Shaper's Terrace",   { "BOSS35" },                              40, { "OPENING_BOSS", "ENRAGE" },         "SHT20", "expert",   7963783,                                                      "UngoroCrater" },
}
local WIDE_LOADSCREENS = { HOT = true, ROL = true, EXC = true, DAL = true, TDC = true, KRD = true, ALZ = true, BMH = true, SHT = true }

for i, d in ipairs(DUNGEONS) do
    local firstBoss = TTS.Cards[d[3][1]]
    ENC[d[1]] = {
        id = d[1], kind = "dungeon", order = i,
        name = d[2], zone = d[2], opponent = firstBoss and firstBoss.name or d[2],
        life = d[4], ai = d[7], rules = d[5], bosses = d[3],
        reward = d[6],
        -- Opened by clearing the zone the dungeon sits in
        requires = { cleared = { TTS.SoloDungeonZone[d[1]] } },
        background = { loadscreen = d[8], wide = WIDE_LOADSCREENS[d[1]], map = d[9], tint = { 0.6, 0.55, 0.5 } },
    }
end

-- RAIDS
-- Onyxia's Lair. Her attunement: Dustwallow Marsh, where the lair is, and Blackrock Depths,
-- where Marshal Windsor (the reward) is held prisoner. The opponent's life is hers, and the fight
-- changes as it falls (the ONYXIA_* rules below). Her card isn't in the deck: she lands in
-- the third phase. Winning never gives her card or a pack, which only come from the real thing.
ENC.ONY = {
    id = "ONY", kind = "raid", order = 1,
    name = "Onyxia's Lair", zone = "Onyxia's Lair", opponent = "Onyxia",
    life = 40, ai = "expert", rules = { "ONYXIA_GROUND", "ONYXIA_FLIGHT", "ONYXIA_LANDING" }, bosses = { "BOSS36" },
    reward = "ONY02",
    requires = { cleared = { "DUS", "BRD" }, all = true },
    -- (the loading screen by file data ID: LoadingScreens row 61, the lair's own)
    background = { loadscreen = 131863, map = "Dustwallow", tint = { 0.6, 0.5, 0.5 } },
    deck = {
        "ONY01", "ONY01", "ONY01", "ONY01",   -- Onyxian Warder
        "BUR04", "BUR04", "BUR04", "BUR04",   -- Black Broodling
        "BAD06", "BAD06", "BAD06", "BAD06",   -- Scalding Whelp
        "BRS08", "BRS08", "BRS08", "BRS08",   -- Rage Talon Dragonspawn
        "BOSS19",                             -- Overlord Wyrmthalak
        "PRI10", "MAG01", "MAG01", "MAG03", "WLK01", "WLK01",
        "R01", "R01", "R01", "R01", "R01", "R01", "R01", "R01", "R01", "R01", "R01",
        "B01", "B01", "B01", "B01", "B01", "B01",
    },
}

-- The Barrow Deeps, opened from Winterspring (its instance entrance). Five of its bosses one
-- after another (NEXT_BOSS): Chillhowl is in the deck, and the rest enter as each falls,
-- Sonya Darkhallow last; Chillhowl's Blizzard rules the whole fight (BARROW_BLIZZARD). As
-- with Onyxia, winning never gives a raid card or a pack: those only come from the real
-- raid. The reward is Thera Duskwhisper of the Watchers (BRW36).
ENC.BRW = {
    id = "BRW", kind = "raid", order = 2,
    name = "The Barrow Deeps", zone = "The Barrow Deeps", opponent = "Chillhowl",
    life = 40, ai = "expert", rules = { "NEXT_BOSS", "BARROW_BLIZZARD" },
    bosses = { "BRW01", "BRW02", "BRW06", "BRW07", "BOSS42" },
    reward = "BRW36",
    requires = { cleared = { "WIN" } },
    background = { map = "Winterspring", tint = { 0.5, 0.55, 0.65 } },
    deck = {
        "BRW01",                              -- Chillhowl
        "BRW11", "BRW11",                     -- Hoarfrost Revenant
        "BRW12", "BRW12",                     -- Frost Elemental
        "BRW14", "BRW14", "BRW14", "BRW14",   -- Rime Elemental
        "BRW22", "BRW22", "BRW22",            -- Deathvenom Spider
        "BRW23", "BRW23", "BRW23", "BRW23",   -- Deathvenom Crawler
        "BRW24", "BRW24",                     -- Deepfrost Weaver
        "BRW27", "BRW27", "BRW27",            -- Deepscar Seer
        "BRW35", "BRW35", "BRW35",            -- Enslaved Felhunter
        "U01", "U01", "U01", "U01", "U01", "U01", "U01", "U01",
        "B01", "B01", "B01", "B01", "B01", "B01", "B01", "B01",
    },
}

-- Hyjal Summit, opened from Mount Hyjal. Bandalar guards the way in (in the deck), Kathris
-- the Haunted next, then the Wild King in his four forms, each taking the field as the last
-- falls (NEXT_BOSS); once he's in, his Dreamfall wears on everything you have
-- (HYJAL_DREAMFALL). Valdrus Blackthorne himself (BOSS47) never fights here: he's the reward
-- for owning all four forms. The reward is the Ancient of War (HYS36).
ENC.HYS = {
    id = "HYS", kind = "raid", order = 3,
    name = "Hyjal Summit", zone = "Hyjal Summit", opponent = "Bandalar, Summit Guardian",
    life = 50, ai = "expert", rules = { "NEXT_BOSS", "HYJAL_DREAMFALL" },
    bosses = { "HYS01", "HYS05", "BOSS43", "BOSS44", "BOSS45", "BOSS46" },
    reward = "HYS36",
    requires = { cleared = { "HYJ" } },
    background = { map = "Hyjal", tint = { 0.5, 0.6, 0.5 } },
    deck = {
        "HYS01",                              -- Bandalar, Summit Guardian
        "HYS25", "HYS25", "HYS25", "HYS25",   -- Blackthorne Huntress
        "HYS26", "HYS26", "HYS26",            -- Blackthorne Ranger
        "HYS27", "HYS27", "HYS27",            -- Elder Frostsaber
        "HYS35", "HYS35",                     -- Rotting Keeper
        "HYS34", "HYS34", "HYS34", "HYS34",   -- Foglurker
        "HYS28", "HYS28",                     -- Howling Matriarch
        "HYS31", "HYS31",                     -- Mistborn Ravager
        "HYS32", "HYS32",                     -- Seeping Wretch
        "HYS33",                              -- Sunless Atrocity
        "G01", "G01", "G01", "G01", "G01", "G01", "G01", "G01",
        "B01", "B01", "B01", "B01", "B01", "B01", "B01", "B01",
    },
}

-- A dungeon or a raid: bosses, boss rules, an entry dialog and an hour's wait
function TTS:IsInstanceEncounter(enc)
    return enc ~= nil and (enc.kind == "dungeon" or enc.kind == "raid")
end

-- The tutorial (UI\Tutorial.lua): a short scripted game. Both decks are drawn in this
-- order (top first; the first 7 are the opening hands) and the dummy AI plays them
-- predictably, so the coach's steps line up turn by turn:
--   you 1: Prayer of Light, Burning Blade Augur   them 1: Ragged Young Wolf (Quick) attacks, you block
--   you 2: Prayer, Primitive Owlbeast, attack       them 2: Groddoc Ape
--   you 3: Prayer of Fire, Fire Blast the Ape, attack with both for the win (they start on 4 life)
ENC.TUTORIAL = {
    id = "TUTORIAL", kind = "practice", name = "Tutorial", opponent = "Training Partner",
    life = 4, ai = "dummy", fixedOrder = true, isTutorial = true,
    -- (the 7th card, in the opening hand, is the tutorial's own Settlement, Cards\Settlements.lua)
    playerDeck = { "W01", "DES01", "W01", "HIN04", "R01", "MAG02", "STL_TUT",
                   "W01", "W01", "W01", "W01", "W01", "W01", "W01", "W01", "W01" },
    deck = { "G01", "DUN01", "G01", "FER03", "G01", "G01", "G01",
             "G01", "G01", "G01", "G01", "G01", "G01", "G01", "G01", "G01" },
}

-- The sandbox: today's fixed dummy deck and simple AI
ENC.PRACTICE = {
    id = "PRACTICE", kind = "practice", name = "Practice vs Dummy", opponent = "Target Dummy",
    life = 20, ai = "dummy",
    deck = {
        "W01", "W01", "W01", "W01",
        "U01", "U01", "U01", "U01",
        "B01", "B01", "B01", "B01",
        "R01", "R01", "R01", "R01",
        "G01", "G01",
        "ELW02", "RED04", "TEL06", "TEL07",
        "DAR01", "DUN04", "LOC03", "DUN06",
        "TIR01", "ELW03", "TIR03", "TIR05", "WES07",
        "ELW01", "ELW04", "RED03", "ELW05",
        "DUN01", "DUN03", "WES04", "ELW06", "LOC07",
    },
}

-- =========================================================================
-- NPC DUELS
-- A notable friendly NPC (a hermit or loner, somewhere out of the way) who plays a game of
-- cards when asked: UI\NpcGossip.lua adds the option to their gossip. Winning grants their
-- Settlement card (isReward: 1 copy per win, up to 2), and like a dungeon the duel then waits
-- an hour, won or lost. The emote on the result popup names them (CoreEngine.lua).
--   TTS:AddDuel({
--       id         = "DUEL_<name>",
--       npcs       = { npcId, ... },      -- every npc id they appear as (each faction's copy)
--       name       = "<the NPC's name>",  -- also the opponent's name on the board
--       zone       = "<zone>",            -- where they are (a zone term, for hints)
--       life = 20, ai = "tactical",
--       deck       = { 40 card ids },     -- their own deck, not built from zone cards
--       reward     = "<Settlement card id>",
--       background = { map = "<WorldMap folder>" },
--       faction    = "Alliance" | "Horde" | nil,  -- only that faction can reach the NPC (nil: both)
--   })
-- Duels never appear on the solo map, which only places zones and dungeons.
-- A duel only one faction can reach is granted to the other's characters instead, in full,
-- once they have beaten every duel they can reach (TTS:CheckDuelGrants).
-- =========================================================================
local duelOrder = 0
function TTS:AddDuel(def)
    duelOrder = duelOrder + 1
    local enc = {}
    for k, v in pairs(def) do enc[k] = v end
    enc.kind, enc.order = "duel", duelOrder
    enc.opponent = def.opponent or def.name
    ENC[def.id] = enc
    return enc
end

local function PlayerFaction() return UnitFactionGroup and UnitFactionGroup("player") end

-- Whether this character's faction can talk to the duel's NPC
function TTS:CanReachDuel(enc)
    return not (enc and enc.faction) or enc.faction == PlayerFaction()
end

-- How to earn a duel's Settlement (collection hints): "Beat <NPC> at cards (<zone>)", or for a
-- duel out of the character's reach, that it comes with beating all the others
function TTS:DuelHow(enc)
    if not TTS:CanReachDuel(enc) then return L("link.duelGrant") end
    local where = enc.zone and TTS.Locale and TTS.Locale:Term("zone", enc.zone) or ""
    return L("link.winDuel", TTS:EncounterOpponent(enc) or enc.name or "?", where)
end

-- Whether a duel is live: its Settlement card exists (Duels.lua drafts the rest first)
local function DuelLive(enc)
    return enc.kind == "duel" and enc.reward and TTS.Cards[enc.reward] and true or false
end

-- The duel an NPC offers (npcId), or nil
function TTS:DuelForNpc(npcId)
    if not npcId then return nil end
    for _, enc in pairs(ENC) do
        if DuelLive(enc) then
            for _, id in pairs(enc.npcs or {}) do
                if id == npcId then return enc end
            end
        end
    end
    return nil
end

-- Why a solo encounter can't be started right now, or nil if it can (the solo map and NPC duels)
function TTS:SoloStartBlocker(enc)
    local E = TTS.Engine
    if not enc then return L("solo.chooseEncounter") end
    if E and E.inMatch then return L("solo.inProgress") end
    if TTS.DeckBuilderFrame and TTS.DeckBuilderFrame:IsShown() then return L("solo.closeDeckbuilder") end
    if TTS.WaitingRoom and TTS.WaitingRoom.isQueued then return L("solo.leaveQueue") end
    -- The deck is picked as the game starts (UI\DeckPicker.lua)
    if E and not E:HasPlayableDeck() then return L("solo.deckSize") end
    local unlocked, reason = TTS:IsEncounterUnlocked(enc)
    if not unlocked then return reason end
    local wait = TTS:EncounterCooldownLeft(enc)
    if wait > 0 then return L(enc.kind == "raid" and "solo.raidCooldown" or "solo.cooldown", math.ceil(wait / 60)) end
    return nil
end

-- Encounters of one kind in display order
function TTS:GetSoloEncounters(kind)
    local list = {}
    for _, enc in pairs(ENC) do
        if enc.kind == kind then table.insert(list, enc) end
    end
    table.sort(list, function(a, b) return a.order < b.order end)
    return list
end

-- The encounter that grants a reward card (nil if the card is not a reward)
function TTS:GetRewardEncounter(cardId)
    for _, enc in pairs(ENC) do
        if enc.reward == cardId then return enc end
    end
end

-- =========================================================================
-- DECK GENERATION
-- 40 cards: 20 of the zone's creatures (2 copies each of the usual 10; see BuildEncounterDeck for other sizes), or for a dungeon its boss card(s) padded
-- to 22 creatures with the dungeon's creatures; then a few class spells the AI can use
-- (and for a zone, 2 copies of its Gear Card); prayers fill the rest, split by the colour share of the creatures' pips.
-- =========================================================================
local DECK_SIZE = 40
local DUNGEON_CREATURES = 22
local SPELLS_BY_PROFILE = { dummy = 0, basic = 2, tactical = 3, expert = 4 }
local ZONE_GEAR_COPIES = 2   -- copies of the zone's Gear Card in a zone opponent's deck
local ZONE_CREATURES = 20    -- creature cards in a zone opponent's deck (2 of each of the usual 10 denizens)
local ZONE_MAX_COPIES = 4    -- most copies of one denizen a small zone's deck pads with
local PRAYER_IDS = { W = "W01", U = "U01", B = "B01", R = "R01", G = "G01" }

-- Spell ops the AI knows how to use well
local AI_SPELL_OPS = { damage = true, dot = true, destroy = true, freeze = true, tap = true, heal = true,
    hot = true, buff = true, shield = true, draw = true, raise = true, tuck = true, shielded = true, raze = true }

local function IsAIFriendlySpell(card)
    if card.type == "Trap" then return true end   -- (set and left to go off: Engine\Traps.lua)
    if card.type ~= "Sorcery" or not card.effect or not card.effect.ops then return false end
    if card.isGift or card.isProfession then return false end   -- Gear is the zone's own (ZONE_GEAR_COPIES), not a class spell
    for _, op in ipairs(card.effect.ops) do
        if not AI_SPELL_OPS[op.op] then return false end
        if op.to == "self_player" and op.op == "damage" then return false end
    end
    return true
end

local function IsRemovalSpell(card)
    if card.type == "Trap" then return false end   -- (the opponent decides whether it hits anything)
    for _, op in ipairs(card.effect.ops) do
        if (op.op == "damage" or op.op == "destroy" or op.op == "tuck" or op.op == "freeze")
            and (op.to == "target" or op.to == "enemy_creatures") then
            return true
        end
    end
    return false
end

-- Small stable string hash, so an encounter always gets the same spells
local function Hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end
TTS.StableHash = Hash   -- (the Daily's and Endless's seeds: Systems\Daily.lua, Systems\Endless.lua)

local function CountPips(cost, into)
    for pip in string.gmatch(cost or "", "{(%a)}") do
        if PRAYER_IDS[pip] then into[pip] = (into[pip] or 0) + 1 end
    end
end

function E:BuildEncounterDeck(enc)
    local deck = {}
    if enc.deck then
        for _, id in ipairs(enc.deck) do table.insert(deck, id) end
        return deck
    end

    local isBossCard = {}
    for _, b in ipairs(enc.bosses or {}) do isBossCard[b] = true end
    local nextBoss = false
    for _, r in ipairs(enc.rules or {}) do if r == "NEXT_BOSS" then nextBoss = true end end

    -- The encounter's own creatures (never reward cards or BOSSxx cards)
    local pool = {}
    for id, c in pairs(TTS.Cards) do
        if c.type == "Creature" and c.zone == enc.zone and not c.isReward and not id:match("^BOSS") then
            table.insert(pool, id)
        end
    end
    table.sort(pool, function(a, b)
        local ca, cb = TTS.Cards[a], TTS.Cards[b]
        if (ca.cmc or 0) ~= (cb.cmc or 0) then return (ca.cmc or 0) < (cb.cmc or 0) end
        return a < b
    end)

    local creatures = {}
    local creatureShortfall = 0   -- zone creature slots its pool couldn't fill (taken by extra spells)
    if enc.kind == "dungeon" then
        -- Next Boss dungeons shuffle in only the first boss; the rule brings in the rest
        if nextBoss then
            table.insert(creatures, enc.bosses[1])
        else
            for _, b in ipairs(enc.bosses) do table.insert(creatures, b) end
        end
        local copies = {}
        local maxCopies = 2
        while #creatures < DUNGEON_CREATURES and #pool > 0 do
            local added = false
            for _, id in ipairs(pool) do
                if #creatures >= DUNGEON_CREATURES then break end
                if (copies[id] or 0) < maxCopies then
                    copies[id] = (copies[id] or 0) + 1
                    table.insert(creatures, id)
                    added = true
                end
            end
            if not added then
                if maxCopies >= 4 then break end
                maxCopies = maxCopies + 1
            end
        end
    else
        -- Always ZONE_CREATURES creature cards, however many denizens the zone has (2 of each
        -- for the usual 10). The pool is sorted cheapest first: in a big zone everything gets
        -- 1 copy and the cheapest a 2nd; in a small one the cheapest get extra copies (up to
        -- ZONE_MAX_COPIES). Pools too small to fill it make up the rest with class spells.
        local copies = {}
        local slots = math.min(ZONE_CREATURES, #pool * ZONE_MAX_COPIES)
        local placed, round = 0, 1
        while placed < slots do
            for _, id in ipairs(pool) do
                if placed >= slots then break end
                if (copies[id] or 0) < round then copies[id] = (copies[id] or 0) + 1; placed = placed + 1 end
            end
            round = round + 1
        end
        for _, id in ipairs(pool) do
            for _ = 1, copies[id] or 0 do table.insert(creatures, id) end
        end
        creatureShortfall = ZONE_CREATURES - #creatures
    end

    -- Colour share of the creatures' pips
    local pips = {}
    for _, id in ipairs(creatures) do CountPips(TTS.Cards[id].cost, pips) end
    if enc.bosses and nextBoss then
        for _, b in ipairs(enc.bosses) do CountPips(TTS.Cards[b] and TTS.Cards[b].cost, pips) end
    end

    -- Class spells in the deck's colours
    local spells = {}
    local want = SPELLS_BY_PROFILE[enc.ai] or 0
    if want > 0 then want = want + creatureShortfall end
    if want > 0 then
        -- Only the deck's main colours (a fifth of the pips or more), so spells are castable
        local totalPips, mainColor = 0, {}
        for _, n in pairs(pips) do totalPips = totalPips + n end
        for col, n in pairs(pips) do
            if n >= math.max(2, totalPips * 0.2) then mainColor[col] = true end
        end
        local removal, other = {}, {}
        for id, c in pairs(TTS.Cards) do
            if mainColor[c.color] and IsAIFriendlySpell(c) then
                table.insert(IsRemovalSpell(c) and removal or other, id)
            end
        end
        local seed = Hash(enc.id or enc.name or "")
        local function Pick(list)
            if #list == 0 then return nil end
            table.sort(list)
            local i = (seed % #list) + 1
            seed = Hash(tostring(seed))
            return table.remove(list, i)
        end
        -- At least half removal, the rest from anything that fits
        local nRemoval = math.ceil(want / 2)
        for _ = 1, nRemoval do
            local id = Pick(removal)
            if id then table.insert(spells, id) end
        end
        for _, id in ipairs(removal) do table.insert(other, id) end
        while #spells < want do
            local id = Pick(other)
            if not id then break end
            table.insert(spells, id)
        end
    end

    -- A zone opponent arms its denizens with the zone's own Gear Card (colourless, so
    -- always castable). The dummy casts no spells, so it gets none.
    if enc.kind == "zone" and want > 0 then
        local gear = {}
        for id, c in pairs(TTS.Cards) do
            if c.subType == "Gear" and c.zone == enc.zone then table.insert(gear, id) end
        end
        table.sort(gear)
        for _, id in ipairs(gear) do
            for _ = 1, ZONE_GEAR_COPIES do table.insert(spells, id) end
        end
    end

    for _, id in ipairs(creatures) do table.insert(deck, id) end
    for _, id in ipairs(spells) do table.insert(deck, id) end

    -- Prayers: largest remainder split of the pip share, at least 2 of every colour used
    local nPrayers = DECK_SIZE - #deck
    local totalPips = 0
    for _, n in pairs(pips) do totalPips = totalPips + n end
    if totalPips == 0 then pips, totalPips = { W = 1 }, 1 end
    local alloc, rema, given = {}, {}, 0
    for col, n in pairs(pips) do
        local exact = nPrayers * n / totalPips
        alloc[col] = math.max(2, math.floor(exact))
        rema[col] = exact - math.floor(exact)
        given = given + alloc[col]
    end
    local order = {}
    for col in pairs(alloc) do table.insert(order, col) end
    table.sort(order, function(a, b)
        if rema[a] ~= rema[b] then return rema[a] > rema[b] end
        return a < b
    end)
    local k = 1
    while given < nPrayers do
        alloc[order[k]] = alloc[order[k]] + 1
        given = given + 1
        k = k % #order + 1
    end
    while given > nPrayers do
        -- The minimum of 2 overshot: take back from the colour with the most
        table.sort(order, function(a, b) return alloc[a] > alloc[b] end)
        alloc[order[1]] = alloc[order[1]] - 1
        given = given - 1
    end
    for _, col in ipairs({ "W", "U", "B", "R", "G" }) do
        for _ = 1, (alloc[col] or 0) do table.insert(deck, PRAYER_IDS[col]) end
    end
    return deck
end

-- =========================================================================
-- PROGRESS & REWARDS
-- TTS_SoloProgress = { cleared = { [encounterId] = wins }, rewards = { [cardId] = copies },
--                      attempts = { [dungeonId] = server time its last game started or ended } }
-- =========================================================================
local MAX_REWARD_COPIES = 4
local MAX_SETTLEMENT_COPIES = 4   -- (as other cards; only one Settlement can be in play at a time)

-- The most copies of a card a player can own, and so have in a deck
function TTS:CardMaxCopies(card)
    if card and card.isBeta then return 1 end
    if card and card.maxCopies then return card.maxCopies end
    if card and card.type == "Settlement" then return MAX_SETTLEMENT_COPIES end
    return MAX_REWARD_COPIES
end

local function Progress()
    TTS_SoloProgress = TTS_SoloProgress or {}
    TTS_SoloProgress.cleared = TTS_SoloProgress.cleared or {}
    TTS_SoloProgress.rewards = TTS_SoloProgress.rewards or {}
    TTS_SoloProgress.attempts = TTS_SoloProgress.attempts or {}
    return TTS_SoloProgress
end

-- A dungeon or raid can be attempted again an hour after its last game, won or lost (zones have
-- no wait). The wait is set as a game starts too, so leaving one with a /reload still counts.
-- Server time, so changing the computer's clock doesn't bring it forward.
local DUNGEON_COOLDOWN = 3600
local function Now() return (GetServerTime and GetServerTime()) or time() end

-- NPC duels wait the same hour
local function HasCooldown(enc) return TTS:IsInstanceEncounter(enc) or (enc ~= nil and enc.kind == "duel") end

function TTS:RecordEncounterAttempt(enc)
    if not HasCooldown(enc) then return end
    Progress().attempts[enc.id] = Now()
end

-- Seconds before the encounter can be attempted again (0 = it can now)
function TTS:EncounterCooldownLeft(enc)
    if not HasCooldown(enc) then return 0 end
    local last = tonumber(Progress().attempts[enc.id])
    if not last then return 0 end
    -- More than an hour ahead: a bad saved time, not a real wait
    local left = last + DUNGEON_COOLDOWN - Now()
    if left > DUNGEON_COOLDOWN then return 0 end
    return math.max(0, left)
end

function TTS:GetEncounterWins(id)
    return Progress().cleared[id] or 0
end

local function KillCount(cardId)
    local raw = TTS_KilledBosses and TTS_KilledBosses[cardId]
    if raw == true then return 4 end
    if type(raw) == "number" then return raw end
    return 0
end

-- Copies of a collectible card the player owns: reward cards from solo wins, boss and
-- mob cards from kills. Returns nil for cards anyone can use (spells, prayers).
function TTS:GetOwnedCopies(card)
    if not card then return 0 end
    if card.isHero then   -- always yours; more copies can be chosen every 10 levels (Hero.lua)
        return (card.id == "HERO" and TTS.Hero) and TTS.Hero:Copies() or 1
    end
    if card.isReward then
        return math.min(self:CardMaxCopies(card), Progress().rewards[card.id] or 0)
    end
    if card.isBoss then
        return KillCount(card.id)
    end
    if card.isGift or card.isProfession then
        -- Handed out by an NPC (UI\NpcGossip.lua) or earned by a profession (Professions.lua):
        -- TTS_NpcGifts.copies[cardId]
        local copies = TTS_NpcGifts and TTS_NpcGifts.copies and TTS_NpcGifts.copies[card.id]
        return math.min(MAX_REWARD_COPIES, tonumber(copies) or 0)
    end
    if card.isBeta then
        -- One copy for beta players (DataStamp.lua)
        return (TTS_DataStamp and TTS_DataStamp.beta) and 1 or 0
    end
    if card.isPrize then
        -- Given by the developer (Cards\Prizes.lua, AdminGrants.lua): TTS_NpcGifts.prizes[cardId]
        local copies = TTS_NpcGifts and TTS_NpcGifts.prizes and TTS_NpcGifts.prizes[card.id]
        return math.min(MAX_REWARD_COPIES, tonumber(copies) or 0)
    end
    if card.campaignPrize then
        -- Earned live from campaign wins, or more if the developer granted them
        -- (AdminGrants.lua: TTS_NpcGifts.prizes[cardId], as the prize cards above)
        local earned = TTS:CampaignPrizeProgress(card)
        local granted = TTS_NpcGifts and TTS_NpcGifts.prizes and tonumber(TTS_NpcGifts.prizes[card.id]) or 0
        return math.min(MAX_REWARD_COPIES, math.max(earned, granted))
    end
    return nil
end

-- =========================================================================
-- CAMPAIGN PRIZES (Cards\CampaignPrizes.lua)
-- A campaign prize's copies are the fewest wins of any encounter in its set (every zone, or
-- every zone and dungeon), up to 4, worked out live from TTS_SoloProgress.cleared. Practice,
-- the tutorial, NPC duels, the Daily and Endless are never in a set.
-- =========================================================================
-- The encounters a prize's set holds, in map order (zones first)
local function PrizeSet(card)
    local list = {}
    for _, enc in pairs(ENC) do
        if enc.kind == "zone" or (card.campaignPrize == "all" and enc.kind == "dungeon") then
            table.insert(list, enc)
        end
    end
    table.sort(list, function(a, b)
        if a.kind ~= b.kind then return a.kind == "zone" end
        return a.order < b.order
    end)
    return list
end

-- Returns copies owned, and the encounters still needing a win for the next copy (none at 4)
function TTS:CampaignPrizeProgress(card)
    if type(card) == "string" then card = TTS.Cards[card] end
    if not (card and card.campaignPrize) then return 0, {} end
    local cleared = Progress().cleared
    local set = PrizeSet(card)
    local fewest
    for _, enc in ipairs(set) do
        local wins = cleared[enc.id] or 0
        if not fewest or wins < fewest then fewest = wins end
    end
    local copies = math.min(MAX_REWARD_COPIES, fewest or 0)
    local missing = {}
    if copies < MAX_REWARD_COPIES then
        for _, enc in ipairs(set) do
            if (cleared[enc.id] or 0) <= copies then table.insert(missing, enc) end
        end
    end
    return copies, missing
end

-- The campaign prize cards, by id
local function CampaignPrizes()
    local list = {}
    for id, card in pairs(TTS.Cards or {}) do
        if card.campaignPrize then table.insert(list, card) end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end
TTS.CampaignPrizeCards = CampaignPrizes

-- Wins (or a first login with them) that raised a prize's copies are announced once:
-- TTS_SoloProgress.prizeSeen[cardId] = the copies already told
function TTS:CheckCampaignPrizes()
    local p = Progress()
    p.prizeSeen = p.prizeSeen or {}
    local changed = false
    for _, card in ipairs(CampaignPrizes()) do
        local copies = TTS:CampaignPrizeProgress(card)
        local seen = tonumber(p.prizeSeen[card.id]) or 0
        if copies > seen then
            p.prizeSeen[card.id] = copies
            if TTS.MarkCardNew then TTS:MarkCardNew(card.id) end
            local link = TTS.CardLink and TTS:CardLink(card.id) or ("|cFFFFD200" .. TTS:CardName(card) .. "|r")
            DEFAULT_CHAT_FRAME:AddMessage(L(card.campaignPrize == "all" and "prize.campaign.earnedAll" or "prize.campaign.earnedZones",
                link, copies))
            changed = true
        elseif copies < seen then
            p.prizeSeen[card.id] = copies   -- (a reset collection)
        end
    end
    if changed and TTS.DeckBuilderFrame and TTS.DeckBuilderFrame:IsShown() and TTS.DeckBuilderFrame.RefreshAll then
        TTS.DeckBuilderFrame:RefreshAll()
    end
end

-- Collection score: (Hearthstones + Gear + creature cards collected (1+ copies)) x
-- (Hearthstones + Gear + creature cards mastered (all 4) + 1). Hearthstones are the
-- innkeepers' gift prayers, Gear the weapon merchants' gift spells.
-- Returns score, collected, mastered, total, hearths collected, hearths mastered, hearth total,
-- gear collected, gear mastered, gear total, foils owned, foil total, then Settlements
-- collected, mastered (both copies) and total.
-- Foils (BossTracker.lua) count with the mastered cards: the denizens that drop from kills
-- can each have one (fTotal), and every foil owned adds to the multiplier. Settlements (the
-- NPC duels' rewards) count in both halves like the rest, under a counter of their own.
function TTS:GetCollectionScore()
    local total, collected, mastered = 0, 0, 0
    local hTotal, hCollected, hMastered = 0, 0, 0
    local gTotal, gCollected, gMastered = 0, 0, 0
    local fTotal, fCollected = 0, 0
    local lTotal, lCollected, lMastered = 0, 0, 0
    local pTotal, pCollected, pMastered = 0, 0, 0
    for _, card in pairs(TTS.Cards or {}) do
        if card.isBeta or card.isPrize then
            -- Beta players and prize winners only: not everyone can get them, so they never
            -- count towards a collection
        elseif card.campaignPrize then
            -- The campaign prizes count with the creature cards (Ashbringer isn't one)
            total = total + 1
            local copies = self:GetOwnedCopies(card) or 0
            if copies >= 1 then collected = collected + 1 end
            if copies >= MAX_REWARD_COPIES then mastered = mastered + 1 end
        elseif card.type == "Settlement" and card.isReward then
            lTotal = lTotal + 1
            local copies = self:GetOwnedCopies(card) or 0
            if copies >= 1 then lCollected = lCollected + 1 end
            if copies >= self:CardMaxCopies(card) then lMastered = lMastered + 1 end
        elseif card.type == "Creature" and (card.isBoss or card.isReward) then
            total = total + 1
            local copies = self:GetOwnedCopies(card) or 0
            if copies >= 1 then collected = collected + 1 end
            if copies >= self:CardMaxCopies(card) then mastered = mastered + 1 end
            if card.isMob and not card.isReward then
                fTotal = fTotal + 1
                if self:HasFoil(card.id) then fCollected = fCollected + 1 end
            end
        elseif card.type == "Land" and card.isGift then
            hTotal = hTotal + 1
            local copies = self:GetOwnedCopies(card) or 0
            if copies >= 1 then hCollected = hCollected + 1 end
            if copies >= MAX_REWARD_COPIES then hMastered = hMastered + 1 end
        elseif card.isProfession then   -- (a profession's Prayers too)
            pTotal = pTotal + 1
            local copies = self:GetOwnedCopies(card) or 0
            if copies >= 1 then pCollected = pCollected + 1 end
            if copies >= MAX_REWARD_COPIES then pMastered = pMastered + 1 end
        elseif card.subType == "Gear" and (card.isGift or card.raidGear) then   -- (raid Gear too: RaidGear.lua)
            gTotal = gTotal + 1
            local copies = self:GetOwnedCopies(card) or 0
            if copies >= 1 then gCollected = gCollected + 1 end
            if copies >= MAX_REWARD_COPIES then gMastered = gMastered + 1 end
        end
    end
    local score = (hCollected + gCollected + pCollected + collected + lCollected)
        * (hMastered + gMastered + pMastered + mastered + lMastered + fCollected + 1)
    return score, collected, mastered, total, hCollected, hMastered, hTotal, gCollected, gMastered, gTotal,
        fCollected, fTotal, lCollected, lMastered, lTotal, pCollected, pMastered, pTotal
end

-- A wait as "2d 5h", "5h 12m" or "12m" (the minimap button's tooltip, the main window)
function TTS:FormatWait(seconds)
    local m = math.ceil(seconds / 60)
    local d, h = math.floor(m / 1440), math.floor(m % 1440 / 60)
    if d > 0 then return L("minimap.dh", d, h) end
    if h > 0 then return L("minimap.hm", h, m % 60) end
    return L("minimap.m", m)
end

-- "1,234,567" (falls back to plain digits if the client lacks BreakUpLargeNumbers)
function TTS:FormatScore(n)
    if not n then return "?" end
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

-- FormatScore coloured by how far it is towards the best possible score, in item-quality
-- colours (grey -> white -> green -> blue -> purple -> orange), red when complete. The score grows
-- quadratically, so the square root of score/max tracks how much of the collection is done.
local SCORE_TIERS = {
    { 0.10, "9D9D9D" }, { 0.25, "FFFFFF" }, { 0.45, "1EFF00" },
    { 0.65, "0070DD" }, { 0.85, "A335EE" }, { 1, "FF8000" },
    { math.huge, "FF2020" },   -- red only when complete
}
-- text in the tier colour for a completion fraction (0..1)
function TTS:TierColored(f, text)
    for _, tier in ipairs(SCORE_TIERS) do
        if f < tier[1] then return "|cFF" .. tier[2] .. text .. "|r" end
    end
end

-- The collection breakdown, two lines (the Deckbuilder's and the Collection Guide's bottom
-- strips): collected, then mastered, foils and the score, in the order of the score:
-- (Hearthstones + Gear + creatures + Settlements collected) x (... mastered + foils + 1)
function TTS:CollectionBreakdown()
    local score, collected, mastered, total, hCollected, hMastered, hTotal, gCollected, gMastered, gTotal,
        fCollected, fTotal, lCollected, lMastered, lTotal, pCollected, pMastered, pTotal = self:GetCollectionScore()
    return L("db.collectionProfessions",
        self:ColoredCount(hCollected, hTotal), self:ColoredCount(gCollected, gTotal), self:ColoredCount(pCollected, pTotal),
        self:ColoredCount(collected, total), self:ColoredCount(lCollected, lTotal),
        self:ColoredCount(hMastered, hTotal), self:ColoredCount(gMastered, gTotal), self:ColoredCount(pMastered, pTotal),
        self:ColoredCount(mastered, total), self:ColoredCount(lMastered, lTotal),
        self:ColoredCount(fCollected, fTotal), self:ColoredScore(score))
end

-- PvE progress: copies of the solo rewards won (zone, dungeon and duel rewards, isReward),
-- out of every copy there is to win. Returns gained, total.
function TTS:PvERewards()
    local gained, total = 0, 0
    for _, card in pairs(TTS.Cards or {}) do
        if card.isReward and not card.isBeta and not card.isPrize then
            total = total + self:CardMaxCopies(card)
            gained = gained + (self:GetOwnedCopies(card) or 0)
        end
    end
    return gained, total
end

local maxScore
function TTS:ColoredScore(n)
    if not n then return "|cFF888888?|r" end
    if not maxScore then
        local _, _, _, total, _, _, hTotal, _, _, gTotal, _, fTotal, _, _, lTotal, _, _, pTotal = self:GetCollectionScore()
        local all = hTotal + gTotal + (pTotal or 0) + total + lTotal
        maxScore = all * (all + fTotal + 1)
    end
    return self:TierColored(maxScore > 0 and math.sqrt(n / maxScore) or 0, self:FormatScore(n))
end

-- "n/max" coloured by n/max (collection counters)
function TTS:ColoredCount(n, max)
    return self:TierColored(max > 0 and n / max or 0, n .. "/" .. max)
end

-- Returns unlocked, reason (the reason says what is still needed)
function TTS:IsEncounterUnlocked(enc)
    local req = enc and enc.requires
    if not req then return true end
    if req.cleared then
        local names = {}
        for _, id in ipairs(req.cleared) do
            local won = self:GetEncounterWins(id) > 0
            if won and not req.all then return true end
            if not won then table.insert(names, ENC[id] and TTS:EncounterName(ENC[id]) or id) end
        end
        if req.all then
            if #names == 0 then return true end
            return false, L("solo.clearFirst", table.concat(names, ", "))
        end
        return false, L("solo.clearFirst", table.concat(names, L("solo.or")))
    end
    if req.killed then
        if KillCount(req.killed) > 0 then return true end
        local boss = TTS.Cards[req.killed]
        return false, L("solo.defeatFirst", boss and TTS:CardName(boss) or req.killed, TTS:EncounterName(enc))
    end
    return true
end

-- Records a win; returns the reward card id and the copies now owned (nil if no reward)
-- (The Daily and Endless record nothing here: Systems\Daily.lua and Systems\Endless.lua handle
-- their own wins.)
local NO_PROGRESS = { practice = true, daily = true, endless = true }

function TTS:RecordEncounterWin(enc)
    if not enc or NO_PROGRESS[enc.kind] then return nil end
    local p = Progress()
    p.cleared[enc.id] = (p.cleared[enc.id] or 0) + 1
    -- A zone or dungeon win may complete another round for a campaign prize (after this win's
    -- own reward line)
    if enc.kind == "zone" or enc.kind == "dungeon" then
        TTS:SafeAfter(1, function() TTS:CheckCampaignPrizes() end)
    end
    if not enc.reward or not TTS.Cards[enc.reward] then return nil end
    local max = TTS:CardMaxCopies(TTS.Cards[enc.reward])
    local before = p.rewards[enc.reward] or 0
    if before < max then
        p.rewards[enc.reward] = before + 1
        if TTS.MarkCardNew then TTS:MarkCardNew(enc.reward) end
    end
    if TTS.DeckBuilderFrame and TTS.DeckBuilderFrame:IsShown() and TTS.DeckBuilderFrame.RefreshAll then
        TTS.DeckBuilderFrame:RefreshAll()
    end
    -- (after this win's own copy, so its chat line comes first)
    if enc.kind == "duel" then TTS:SafeAfter(1, function() TTS:CheckDuelGrants() end) end
    return enc.reward, p.rewards[enc.reward], before >= max
end

-- Duels this character's faction can't reach (enc.faction, NPC DUELS above): once it has
-- beaten every duel it can reach, each of their Settlements is granted in full. Checked after a
-- duel win and at login. The collection is account-wide, so a win on any character counts.
function TTS:CheckDuelGrants()
    if not PlayerFaction() then return end
    local p = Progress()
    local locked, reachable = {}, 0
    for _, enc in pairs(ENC) do
        if DuelLive(enc) then
            if TTS:CanReachDuel(enc) then
                if (p.cleared[enc.id] or 0) == 0 then return end
                reachable = reachable + 1
            else
                table.insert(locked, enc)
            end
        end
    end
    if reachable == 0 then return end
    table.sort(locked, function(a, b) return a.order < b.order end)
    local granted = false
    for _, enc in ipairs(locked) do
        local card = enc.reward and TTS.Cards[enc.reward]
        local max = card and TTS:CardMaxCopies(card)
        if card and (p.rewards[card.id] or 0) < max then
            p.rewards[card.id] = max
            if TTS.MarkCardNew then TTS:MarkCardNew(card.id) end
            local link = TTS.CardLink and TTS:CardLink(card.id) or ("|cFFFFD200" .. TTS:CardName(card) .. "|r")
            DEFAULT_CHAT_FRAME:AddMessage(L("solo.duelGranted", link, max))
            granted = true
        end
    end
    if granted and TTS.DeckBuilderFrame and TTS.DeckBuilderFrame:IsShown() and TTS.DeckBuilderFrame.RefreshAll then
        TTS.DeckBuilderFrame:RefreshAll()
    end
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        TTS:SafeAfter(5, function()
            TTS:CheckDuelGrants()
            TTS:CheckCampaignPrizes()
        end)
    end)
end

-- =========================================================================
-- BOSS RULES
-- Each rule may implement onStart, onAITurnStart, onPlayerTurnStart, onCreatureDeath and
-- statBonus (perm, isRemote -> p, t) and freeCast (cardId -> true if the AI casts it for
-- nothing). Hooks receive (engine, encounter, ...).
-- =========================================================================
local function BossName(id)
    local c = TTS.Cards[id]
    return c and TTS:CardName(c) or id
end

-- Takes a card out of the AI's deck or hand (deck first). Returns true if found.
local function PullFromLibraryOrHand(self, cardId)
    for _, list in ipairs({ self.remoteState.deck, self.remoteState.hand }) do
        for i, id in ipairs(list) do
            if id == cardId then
                table.remove(list, i)
                self.remoteState.handCount = #self.remoteState.hand
                return true
            end
        end
    end
    return false
end

local function OnAIBattlefield(self, cardId)
    for _, p in ipairs(self.remoteState.field) do
        if p.id == cardId then return true end
    end
    return false
end

-- verbKey: locale key of the announcement, filled with the boss name
local function BringInBoss(self, bossId, verbKey)
    PullFromLibraryOrHand(self, bossId)
    self:Log("|cFFFF4444" .. L(verbKey, BossName(bossId)) .. "|r", "SYSTEM")
    self:PutCreatureOntoBattlefield(bossId, true, { ready = true, spawned = true })
end

TTS.EncounterRules = {
    OPENING_BOSS = {
        name = "Free Boss",
        text = "The boss costs the opponent nothing: it's cast as soon as it's drawn.",
        freeCast = function(self, enc, cardId)
            for _, b in ipairs(enc.bosses or {}) do
                if b == cardId then return true end
            end
            return false
        end,
    },
    HEAD_START = {
        name = "Head Start",
        text = "The opponent starts with 2 extra prayers on the battlefield.",
        onStart = function(self, enc)
            -- The two colours the deck leans on most
            local count = {}
            for _, id in ipairs(self.remoteState.deck) do
                local c = TTS.Cards[id]
                if c and c.type == "Land" then count[id] = (count[id] or 0) + 1 end
            end
            local ids = {}
            for id in pairs(count) do table.insert(ids, id) end
            table.sort(ids, function(a, b)
                if count[a] ~= count[b] then return count[a] > count[b] end
                return a < b
            end)
            for i = 1, 2 do
                local id = ids[((i - 1) % math.max(1, #ids)) + 1] or "W01"
                table.insert(self.remoteState.field, { id = id, tapped = false, uid = self:NewUid(), spawned = true })
            end
            self:Log(L("solo.headStart", self.opponent), "SYSTEM")
        end,
    },
    REINFORCEMENTS = {
        name = "Reinforcements",
        text = "At the start of every 3rd turn of the opponent, a random denizen from its deck joins the battle.",
        onAITurnStart = function(self, enc)
            if (self.remoteTurns or 0) % 3 ~= 0 then return end
            local options = {}
            for i, id in ipairs(self.remoteState.deck) do
                local c = TTS.Cards[id]
                if c and c.type == "Creature" then table.insert(options, i) end
            end
            if #options == 0 then return end
            local id = table.remove(self.remoteState.deck, options[self:Rand(#options)])
            self:Log(L("solo.reinforcements", BossName(id), self.opponent), "SYSTEM")
            self:PutCreatureOntoBattlefield(id, true, { spawned = true })
        end,
    },
    ENRAGE = {
        name = "Enrage",
        text = "From turn 10, the opponent's denizens get +2/+0.",
        onPlayerTurnStart = function(self, enc)
            if self.turn == 10 then
                self:Log(L("solo.enraged", self.opponent), "SYSTEM")
            end
        end,
        statBonus = function(self, enc, perm, isRemote)
            if isRemote and (self.turn or 0) >= 10 then return 2, 0 end
            return 0, 0
        end,
    },
    AWAKENING = {
        name = "Awakening",
        text = "The boss joins the battle at the start of the opponent's 5th turn, drawn or not.",
        onAITurnStart = function(self, enc)
            if self.remoteTurns ~= 5 then return end
            for _, b in ipairs(enc.bosses or {}) do
                -- Already in play or already defeated: nothing to awaken
                local inGraveyard = false
                for _, id in ipairs(self.remoteState.graveyard) do if id == b then inGraveyard = true end end
                if not OnAIBattlefield(self, b) and not inGraveyard then
                    BringInBoss(self, b, "solo.bossAwakens")
                end
            end
        end,
    },
    NEXT_BOSS = {
        name = "Next Boss",
        text = "Bosses fight one after another: the first is in the deck, and when a boss dies the next enters. Defeat the last boss to win.",
        onStart = function(self, enc)
            self.bossIndex = 1
            self.opponent = BossName(enc.bosses[1])
        end,
        onCreatureDeath = function(self, enc, perm, isRemote)
            local current = enc.bosses[self.bossIndex or 1]
            if perm.id ~= current then return end
            self.bossIndex = (self.bossIndex or 1) + 1
            local nextId = enc.bosses[self.bossIndex]
            if not nextId then
                self:WinMatch(L("solo.cleared", TTS:EncounterName(enc)))
                return
            end
            self.opponent = BossName(nextId)
            BringInBoss(self, nextId, "solo.bossEnters")
        end,
    },
}

-- =========================================================================
-- ONYXIA (the ONY raid): three phases, set by the opponent's life. The phase (1-3) is kept in
-- self.bossIndex, which an undo and a /reload already save. It moves on at the start of her
-- turn, one phase at a time and never back, whatever healing she gets. One rule per phase,
-- so each shows as a line of its own; the first runs the changes.
-- =========================================================================
local ONYXIA = "BOSS36"
local ONYXIA_WHELP = "TOK19"
local ONYXIA_PHASE_LIFE = { nil, 26, 13 }   -- the life at or under which phases 2 and 3 begin
local DEEP_BREATH_EVERY, DEEP_BREATH_DAMAGE = 3, 3

local function IsDenizen(perm)
    local c = perm and TTS.Cards[perm.id]
    return c ~= nil and c.type == "Creature"
end

TTS.EncounterRules.ONYXIA_GROUND = {
    name = "Phase 1: The Broodmother",
    text = "Onyxia has 40 life, and the fight changes as she loses it. She starts with an Onyxian Warder on the battlefield.",
    onStart = function(self, enc)
        self.bossIndex = 1
        if PullFromLibraryOrHand(self, "ONY01") then
            self:PutCreatureOntoBattlefield("ONY01", true, { spawned = true })
        end
    end,
    onAITurnStart = function(self, enc)
        local nextPhase = (self.bossIndex or 1) + 1
        local at = ONYXIA_PHASE_LIFE[nextPhase]
        if not at or (self.remoteState.life or 0) > at then return end
        self.bossIndex = nextPhase
        if nextPhase == 2 then
            self:Log("|cFFFF4444" .. L("onyxia.flight", BossName(ONYXIA)) .. "|r", "SYSTEM")
        else
            -- (not ready: there's a turn to answer her before she attacks)
            self:Log("|cFFFF4444" .. L("onyxia.landing", BossName(ONYXIA)) .. "|r", "SYSTEM")
            self:PutCreatureOntoBattlefield(ONYXIA, true, { spawned = true })
            self:CheckStateBasedActions()
        end
    end,
}

TTS.EncounterRules.ONYXIA_FLIGHT = {
    name = "Phase 2: Many Whelps",
    text = "Once she's down to 26 life, she takes flight: each of her turns an Onyxian Whelp joins her, and every 3rd turn her Deep Breath deals 3 damage to you and each denizen you control.",
    onAITurnStart = function(self, enc)
        if self.bossIndex ~= 2 then return end
        self:PutCreatureOntoBattlefield(ONYXIA_WHELP, true, { spawned = true, source = ONYXIA })
        local step = (self.remoteTurns or 0) % DEEP_BREATH_EVERY
        if step == DEEP_BREATH_EVERY - 1 then
            -- The turn before: a warning
            self:Log("|cFFFF8040" .. L("onyxia.breathSoon", BossName(ONYXIA)) .. "|r", "SYSTEM")
        elseif step == 0 then
            self:Log("|cFFFF4444" .. L("onyxia.breath", DEEP_BREATH_DAMAGE) .. "|r", "SYSTEM")
            for _, perm in ipairs(self.localState.field) do
                if IsDenizen(perm) then self:DamageCreature(perm, DEEP_BREATH_DAMAGE, ONYXIA) end
            end
            self:CheckStateBasedActions()
            if self.inMatch then self:DamagePlayer(false, DEEP_BREATH_DAMAGE, ONYXIA) end
        end
    end,
}

TTS.EncounterRules.ONYXIA_LANDING = {
    name = "Phase 3: Bellowing Roar",
    text = "Once she's down to 13 life, Onyxia herself lands on the battlefield. At the start of every 2nd turn of yours, her roar Exhausts a random denizen you control. Destroying her wins the game.",
    onPlayerTurnStart = function(self, enc)
        if self.bossIndex ~= 3 or (self.turn or 0) % 2 ~= 0 then return end
        local ready = {}
        for _, perm in ipairs(self.localState.field) do
            if IsDenizen(perm) and not perm.tapped then table.insert(ready, perm) end
        end
        if #ready == 0 then return end
        local perm = ready[self:Rand(#ready)]
        perm.tapped = true
        self:Log("|cFFFF4444" .. L("onyxia.roar", BossName(perm.id)) .. "|r", "SYSTEM")
    end,
    onCreatureDeath = function(self, enc, perm, isRemote)
        if isRemote and perm.id == ONYXIA and self.bossIndex == 3 then
            self:WinMatch(L("solo.cleared", TTS:EncounterName(enc)))
        end
    end,
}

-- =========================================================================
-- THE BARROW DEEPS (the BRW raid): Chillhowl's Blizzard, every 3rd turn of the opponent's,
-- with a warning the turn before; it lasts the whole fight, Chillhowl or not.
-- =========================================================================
local BLIZZARD_EVERY, BLIZZARD_DAMAGE = 3, 2

TTS.EncounterRules.BARROW_BLIZZARD = {
    name = "Blizzard",
    text = "The barrow is bitter cold: every 3rd turn of the opponent's, a Blizzard deals 2 damage to each denizen you control.",
    onAITurnStart = function(self, enc)
        local step = (self.remoteTurns or 0) % BLIZZARD_EVERY
        if step == BLIZZARD_EVERY - 1 then
            self:Log("|cFFFF8040" .. L("barrow.blizzardSoon") .. "|r", "SYSTEM")
        elseif step == 0 then
            self:Log("|cFFFF4444" .. L("barrow.blizzard", BLIZZARD_DAMAGE) .. "|r", "SYSTEM")
            for _, perm in ipairs(self.localState.field) do
                if IsDenizen(perm) then self:DamageCreature(perm, BLIZZARD_DAMAGE, "BRW01") end
            end
            self:CheckStateBasedActions()
        end
    end,
}

-- =========================================================================
-- HYJAL SUMMIT (the HYS raid): once the Wild King takes the field (the 3rd boss of
-- NEXT_BOSS, self.bossIndex), his Dreamfall deals 1 damage to you and each denizen you
-- control at the start of each of his turns.
-- =========================================================================
local WILD_KING_FROM, DREAMFALL_DAMAGE = 3, 1

TTS.EncounterRules.HYJAL_DREAMFALL = {
    name = "Dreamfall",
    text = "Once the Wild King joins the fight, at the start of each of the opponent's turns his Dreamfall deals 1 damage to you and each denizen you control.",
    onAITurnStart = function(self, enc)
        if (self.bossIndex or 1) < WILD_KING_FROM then return end
        local king = enc.bosses[self.bossIndex]
        self:Log("|cFFFF4444" .. L("hyjal.dreamfall", DREAMFALL_DAMAGE) .. "|r", "SYSTEM")
        for _, perm in ipairs(self.localState.field) do
            if IsDenizen(perm) then self:DamageCreature(perm, DREAMFALL_DAMAGE, king) end
        end
        self:CheckStateBasedActions()
        if self.inMatch then self:DamagePlayer(false, DREAMFALL_DAMAGE, king) end
    end,
}

-- =========================================================================
-- MUTATORS (the Daily challenge and Endless: Systems\Daily.lua, Systems\Endless.lua)
-- Rules like the boss rules, on the same hooks, listed after an encounter's own boss rules.
-- mutator = "curse": helps the opponent; "twist": changes both sides. milestoneOnly: only
-- Endless milestone fights (and a Daily whose opponent is a dungeon) get it.
-- Random picks go through E:Rand, so a seeded fight replays the same way. None of them make
-- the player draw cards (20-card Endless decks lose on deck-out).
-- =========================================================================
local function IsBossId(id) return type(id) == "string" and id:match("^BOSS") ~= nil end

local function IsCreature(perm)
    local c = perm and TTS.Cards[perm.id]
    return c and c.type == "Creature"
end

local function RuleName(ruleId)
    local rule = TTS.EncounterRules[ruleId]
    return TTS.Locale:Data("rule." .. ruleId .. ".name", rule and rule.name or ruleId)
end

-- A random creature on a side's battlefield that passes ok (nil when none does)
local function RandomCreature(self, isRemote, ok)
    local list = {}
    for _, perm in ipairs((isRemote and self.remoteState or self.localState).field) do
        if IsCreature(perm) and (not ok or ok(perm)) then table.insert(list, perm) end
    end
    if #list == 0 then return nil end
    return list[self:Rand(#list)]
end

local function SpawnSkeleton(self)
    return self:PutCreatureOntoBattlefield("TOK03", true, { spawned = true })
end

-- The colour of prayer the AI's deck holds most of (ties: the first in W U B R G)
local function MainPrayer(self)
    local count = {}
    for _, id in ipairs(self.remoteState.deck) do
        local c = TTS.Cards[id]
        if c and c.type == "Land" then count[id] = (count[id] or 0) + 1 end
    end
    local best, bestN = "W01", -1
    for _, id in ipairs({ "W01", "U01", "B01", "R01", "G01" }) do
        if (count[id] or 0) > bestN then best, bestN = id, count[id] or 0 end
    end
    return best
end

local MUTATORS = {
    -- CURSES
    FORTIFIED = {
        mutator = "curse", name = "Fortified",
        text = "The opponent's denizens, except bosses, get +1/+1.",
        statBonus = function(self, enc, perm, isRemote)
            if isRemote and not IsBossId(perm.id) then return 1, 1 end
            return 0, 0
        end,
    },
    TYRANNICAL = {
        mutator = "curse", milestoneOnly = true, name = "Tyrannical",
        text = "The opponent's bosses get +2/+2.",
        statBonus = function(self, enc, perm, isRemote)
            if isRemote and IsBossId(perm.id) then return 2, 2 end
            return 0, 0
        end,
    },
    RAGING = {
        mutator = "curse", name = "Raging",
        text = "While the opponent is at half its starting life or less, its denizens get +2/+0.",
        statBonus = function(self, enc, perm, isRemote)
            if not isRemote then return 0, 0 end
            local start = self.remoteStartLife or enc.life or 20
            if (self.remoteState.life or 0) <= math.floor(start / 2) then return 2, 0 end
            return 0, 0
        end,
    },
    BOLSTERING = {
        mutator = "curse", name = "Bolstering",
        text = "When one of the opponent's denizens dies, its other denizens permanently get +1/+1.",
        onCreatureDeath = function(self, enc, perm, isRemote)
            if not isRemote then return end
            local any = false
            for _, other in ipairs(self.remoteState.field) do
                if other ~= perm and IsCreature(other) then
                    other.permPower = (other.permPower or 0) + 1
                    other.permToughness = (other.permToughness or 0) + 1
                    any = true
                end
            end
            if any then self:Log(L("mut.bolstering", self.opponent), "SYSTEM") end
        end,
    },
    BURSTING = {
        mutator = "curse", name = "Bursting",
        text = "When one of the opponent's denizens dies, it deals 1 damage to you.",
        onCreatureDeath = function(self, enc, perm, isRemote)
            if isRemote then self:DamagePlayer(false, 1, RuleName("BURSTING")) end
        end,
    },
    SANGUINE = {
        mutator = "curse", name = "Sanguine",
        text = "When one of the opponent's denizens dies, the opponent gains 2 life.",
        onCreatureDeath = function(self, enc, perm, isRemote)
            if not isRemote then return end
            self.remoteState.life = (self.remoteState.life or 0) + 2
            self:Log(L("mut.sanguine", self.opponent, self.remoteState.life), "SYSTEM")
        end,
    },
    SPITEFUL = {
        mutator = "curse", name = "Spiteful",
        text = "When one of the opponent's denizens dies (not an Add), it leaves a 1/1 Skeleton.",
        onCreatureDeath = function(self, enc, perm, isRemote)
            local c = TTS.Cards[perm.id]
            if not isRemote or (c and c.isToken) then return end
            SpawnSkeleton(self)
            self:Log(L("mut.spiteful", self.opponent), "SYSTEM")
        end,
    },
    AMBUSH = {
        mutator = "curse", name = "Ambush",
        text = "The opponent starts with a random denizen costing 3 or less from its deck on the battlefield.",
        onStart = function(self, enc)
            local options = {}
            for i, id in ipairs(self.remoteState.deck) do
                local c = TTS.Cards[id]
                if c and c.type == "Creature" and (c.cmc or 0) <= 3 and not IsBossId(id) then table.insert(options, i) end
            end
            if #options == 0 then return end
            local id = table.remove(self.remoteState.deck, options[self:Rand(#options)])
            self:Log(L("mut.ambush", self.opponent, BossName(id)), "SYSTEM")
            self:PutCreatureOntoBattlefield(id, true, { spawned = true })
        end,
    },
    ENTRENCHED = {
        mutator = "curse", name = "Entrenched",
        text = "The opponent starts with 1 extra prayer on the battlefield.",
        onStart = function(self, enc)
            table.insert(self.remoteState.field, { id = MainPrayer(self), tapped = false, uid = self:NewUid(), spawned = true })
            self:Log(L("mut.entrenched", self.opponent), "SYSTEM")
        end,
    },
    SWARMING = {
        mutator = "curse", name = "Swarming",
        text = "At the start of every 3rd turn of the opponent, it spawns a 1/1 Skeleton.",
        onAITurnStart = function(self, enc)
            if (self.remoteTurns or 0) % 3 ~= 0 then return end
            SpawnSkeleton(self)
            self:Log(L("mut.swarming", self.opponent), "SYSTEM")
        end,
    },
    VOLCANIC = {
        mutator = "curse", name = "Volcanic",
        text = "At the start of your turn, 1 damage is dealt to a random denizen you control.",
        onPlayerTurnStart = function(self, enc)
            local perm = RandomCreature(self, false)
            if not perm then return end
            self:Log(L("mut.volcanic", BossName(perm.id)), "SYSTEM")
            self:DamageCreature(perm, 1)
            self:CheckStateBasedActions()
        end,
    },
    GRIEVOUS = {
        mutator = "curse", name = "Grievous",
        text = "At the start of your turn, while you're at 10 life or less, you lose 1 life.",
        onPlayerTurnStart = function(self, enc)
            if (self.localState.life or 0) > 10 then return end
            self.localState.life = self.localState.life - 1
            self:Log(L("mut.grievous", self.localState.life), "SYSTEM")
            if self.localState.life <= 0 then self:LoseMatch(L("end.zeroLife")) end
        end,
    },

    -- TWISTS
    SUDDEN_DEATH = {
        mutator = "twist", name = "Sudden Death",
        text = "Both players start at 10 life.",
        onStart = function(self, enc)
            self.localState.life = 10
            self.remoteState.life = 10
            self:Log(L("mut.suddenDeath", 10), "SYSTEM")
        end,
    },
    QUAKING = {
        mutator = "twist", name = "Quaking",
        text = "At the start of every 3rd turn of yours, 1 damage is dealt to each denizen.",
        onPlayerTurnStart = function(self, enc)
            if (self.turn or 0) % 3 ~= 0 then return end
            self:Log(L("mut.quaking"), "SYSTEM")
            for _, field in ipairs({ self.localState.field, self.remoteState.field }) do
                for _, perm in ipairs(field) do
                    if IsCreature(perm) then self:DamageCreature(perm, 1) end
                end
            end
            self:CheckStateBasedActions()
        end,
    },
    BLIZZARD = {
        mutator = "twist", name = "Blizzard",
        text = "At the start of each player's turn, a random denizen that player controls is Frozen for the turn.",
        -- Frozen for its controller's turn only: the Freeze is lifted again as the other
        -- side's turn starts, so the denizen untaps as usual at its next untap
        onPlayerTurnStart = function(self, enc) self:BlizzardFreeze(false) end,
        onAITurnStart = function(self, enc) self:BlizzardFreeze(true) end,
    },
    BLESSING_OF_KINGS = {
        mutator = "twist", name = "Blessing of Kings",
        text = "Every denizen gets +1/+1.",
        statBonus = function(self, enc, perm, isRemote) return 1, 1 end,
    },
}

function E:BlizzardFreeze(isRemote)
    for _, perm in ipairs((isRemote and self.localState or self.remoteState).field) do
        if perm.blizzardFrozen then
            perm.blizzardFrozen = nil
            perm.freezeUntap = nil
        end
    end
    local perm = RandomCreature(self, isRemote, function(p) return not p.tapped end)
    if not perm then return end
    perm.tapped = true
    perm.freezeUntap = true
    perm.blizzardFrozen = true
    self:Log(L("mut.blizzard", BossName(perm.id)), "SYSTEM")
end

for id, rule in pairs(MUTATORS) do TTS.EncounterRules[id] = rule end

-- The mutator ids, in a fixed order (seeded picks need one)
TTS.MUTATOR_CURSES = { "FORTIFIED", "TYRANNICAL", "RAGING", "BOLSTERING", "BURSTING", "SANGUINE",
    "SPITEFUL", "AMBUSH", "ENTRENCHED", "SWARMING", "VOLCANIC", "GRIEVOUS" }
TTS.MUTATOR_TWISTS = { "SUDDEN_DEATH", "QUAKING", "BLIZZARD", "BLESSING_OF_KINGS" }

-- Sum of the stat bonuses the encounter's rules give a creature
function E:EncounterStatBonus(perm, isRemote)
    local enc = self.encounter
    if not (enc and enc.rules) then return 0, 0 end
    local p, t = 0, 0
    for _, ruleId in ipairs(enc.rules) do
        local rule = TTS.EncounterRules[ruleId]
        if rule and rule.statBonus then
            local bp, bt = rule.statBonus(self, enc, perm, isRemote)
            p, t = p + (bp or 0), t + (bt or 0)
        end
    end
    return p, t
end

-- True if a rule lets the AI cast this card for nothing (Free Boss)
function E:EncounterFreeCast(cardId)
    local enc = self.encounter
    if not (self.isSolo and enc and enc.rules) then return false end
    for _, ruleId in ipairs(enc.rules) do
        local rule = TTS.EncounterRules[ruleId]
        if rule and rule.freeCast and rule.freeCast(self, enc, cardId) then return true end
    end
    return false
end

-- Rule names and text for display, one line each
function TTS:GetEncounterRuleLines(enc)
    local lines = {}
    for _, ruleId in ipairs(enc and enc.rules or {}) do
        local rule = TTS.EncounterRules[ruleId]
        if rule then
            table.insert(lines, {
                name = TTS.Locale:Data("rule." .. ruleId .. ".name", rule.name),
                text = TTS.Locale:Data("rule." .. ruleId .. ".text", rule.text),
            })
        end
    end
    return lines
end

local progressFrame = CreateFrame("Frame")
progressFrame:RegisterEvent("ADDON_LOADED")
progressFrame:SetScript("OnEvent", function(self, event, name)
    if name == "ForeverCCG" then
        Progress()
        self:UnregisterAllEvents()
    end
end)
