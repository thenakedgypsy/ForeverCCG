--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- RAID: HYJAL SUMMIT (WoW Forever, 20 players, opened 9 December 2026)
-- Every card here is packOnly: it never drops from a kill, and comes only from Hyjal Summit
-- booster packs, in their guaranteed slots (Systems\Packs.lua). raidBoss: a boss, a quarter
-- as likely in a pack as the rest (P.RAID_BOSS_WEIGHT), and a 25% chance of a pack when
-- killed; anything else here 1% (Packs.lua RAID KILLS). The Wild King's four forms are the
-- pack's chase cards, and all four give Valdrus Blackthorne (BOSS43-BOSS47, Cards\Bosses.lua).
-- npcIds and types from Wowhead (Forever)'s tooltips (zone 16597), displayIds and abilities
-- from Wowhead (gathered by Claude Desktop, 2026-12-14). Creatures sharing a name with another
-- card or a creature elsewhere (Ghoul, Hydra, Dryad, Druid of the Claw...) have no card here,
-- by the user's rule; they still roll for packs (Packs.lua RAID_NPCS_EXTRA).
-- Council of Thorns: a faction of its own, so the four grow with each other (rally).
-- modelCams are the default until set by eye in game.
-- =========================================================================
local CAM = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 }
local ZONE = "Hyjal Summit"
local COUNCIL = { tag = "faction", value = "Council of Thorns", p = 1, t = 1 }

TTS:AddCards({
    -- BOSSES
    ["HYS01"] = {   -- Thorns Aura, Entangling Roots
        id = "HYS01", name = "Bandalar, Summit Guardian", cost = "{4}{G}{G}", cmc = 6, color = "G", type = "Creature",
        power = 5, toughness = 7, vigilance = true, fireShield = 2, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136071,
        zone = ZONE, creatureType = "Humanoid", npcId = 249790,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Vigilant. Thorns 2. Arrival: Freeze the enemy denizen with the highest power."
    },
    -- The Time-Lost Battalion
    ["HYS02"] = {   -- The Colossus: Avalanche Wave
        id = "HYS02", name = "Basaltus", cost = "{4}{W}{W}", cmc = 6, color = "W", type = "Creature",
        power = 6, toughness = 7, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136166,
        zone = ZONE, creatureType = "Giant", npcId = 250080,
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 1 } } },
        modelCam = CAM,
        text = "Arrival: Deal 1 damage to each enemy denizen."
    },
    ["HYS03"] = {   -- The Sightless: Metamorphosis, Chaos Brand
        id = "HYS03", name = "Vaelorian", cost = "{3}{B}{R}", cmc = 5, color = "R", type = "Creature",
        power = 5, toughness = 4, enrage = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136165,
        zone = ZONE, creatureType = "Humanoid", npcId = 250081, npcIds = { 263895 },
        etb = { ops = { { op = "damage", to = "strongest_enemy", n = 2 }, { op = "dot", to = "strongest_enemy", n = 1, turns = 2 } } },
        modelCam = CAM,
        text = "Enrage. Arrival: Deal 2 damage to the enemy denizen with the highest power, then DoT 1 for 2 turns."
    },
    ["HYS04"] = {   -- Beseech the Mists
        id = "HYS04", name = "Old Gloomlurker", cost = "{4}{B}{B}", cmc = 6, color = "B", type = "Creature",
        power = 4, toughness = 6, unblockable = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 140148,
        zone = ZONE, creatureType = "Elemental", npcId = 250070,
        etb = { ops = { { op = "token", id = "TOK25", n = 1 } } },
        modelCam = CAM,
        text = "Stealth. Arrival: Spawn: 1 Mist-Forgotten Horror Add (3/3)."
    },
    ["HYS05"] = {   -- Kathris the Haunted: Cause Insanity, fragmented souls
        id = "HYS05", name = "Kathris", cost = "{4}{B}{B}", cmc = 6, color = "B", type = "Creature",
        power = 5, toughness = 5, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136184,
        zone = ZONE, creatureType = "Undead", npcId = 250077,
        etb = { ops = { { op = "steal", to = "strongest_enemy", untilEnd = true, only = { maxPower = 4 } } } },
        onDeath = { ops = { { op = "token", id = "TOK26", n = 2 } } },
        modelCam = CAM,
        text = "Arrival: Gain control of the enemy denizen with the highest power of 4 or less until end of turn. Martyrdom: Spawn: 2 Fragmented Soul Adds (1/1)."
    },
    ["HYS06"] = {   -- Enfeeble, Cyclone
        id = "HYS06", name = "Elder Minderel", cost = "{3}{U}{U}", cmc = 5, color = "U", type = "Creature",
        power = 4, toughness = 5, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 138023,
        zone = ZONE, creatureType = "Humanoid", npcId = 253861,
        etb = { ops = { { op = "tap", to = "strongest_enemy" }, { op = "buff", to = "strongest_enemy", p = -2, perm = true } } },
        modelCam = CAM,
        text = "Arrival: Exhaust the enemy denizen with the highest power, then it permanently gets -2/-0."
    },
    ["HYS07"] = {   -- Strength of the Moon (Elder Minderel's fight)
        id = "HYS07", name = "Ala'ro", cost = "{3}{W}", cmc = 4, color = "W", type = "Creature",
        power = 3, toughness = 4, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136173,
        zone = ZONE, creatureType = "Humanoid", npcId = 250073,
        anthem = { tag = "any", p = 1 },
        modelCam = CAM,
        text = "Other denizens you control get +1/+0."
    },
    -- The Council of Thorns
    ["HYS08"] = {   -- Druid of Thorns: Force of Nature
        id = "HYS08", name = "Elder Sendariel", cost = "{3}{G}{G}", cmc = 5, color = "G", type = "Creature",
        power = 3, toughness = 4, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136168,
        zone = ZONE, creatureType = "Humanoid", faction = "Council of Thorns", npcId = 250082,
        rally = COUNCIL,
        etb = { ops = { { op = "token", id = "TOK16", n = 2 } } },
        modelCam = CAM,
        text = "Arrival: Spawn: 2 Treant Adds (2/1). Gets +1/+1 for each other Council of Thorns you control."
    },
    ["HYS09"] = {   -- Augur of Thorns: Starsurge
        id = "HYS09", name = "Lady Starsong", cost = "{3}{U}{U}", cmc = 5, color = "U", type = "Creature",
        power = 3, toughness = 4, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136169,
        zone = ZONE, creatureType = "Humanoid", faction = "Council of Thorns", npcId = 250083,
        rally = COUNCIL,
        etb = { ops = { { op = "damage", to = "strongest_enemy", n = 3 } } },
        modelCam = CAM,
        text = "Arrival: Deal 3 damage to the enemy denizen with the highest power. Gets +1/+1 for each other Council of Thorns you control."
    },
    ["HYS10"] = {   -- Naturalist of Thorns: Dire Bear and Dire Cat Form
        id = "HYS10", name = "Baelin Ashleaf", cost = "{3}{G}{G}", cmc = 5, color = "G", type = "Creature",
        power = 4, toughness = 4, haste = true, trample = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136171,
        zone = ZONE, creatureType = "Humanoid", faction = "Council of Thorns", npcId = 250084, npcIds = { 263142, 263143 },
        rally = COUNCIL,
        modelCam = CAM,
        text = "Charge. Cleave. Gets +1/+1 for each other Council of Thorns you control."
    },
    ["HYS11"] = {   -- Priestess of Thorns: Tranquility
        id = "HYS11", name = "Mave Whisperwind", cost = "{3}{W}{W}", cmc = 5, color = "W", type = "Creature",
        power = 2, toughness = 5, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136170,
        zone = ZONE, creatureType = "Humanoid", faction = "Council of Thorns", npcId = 250085,
        rally = COUNCIL,
        etb = { ops = { { op = "heal", to = "self_player", n = 4 }, { op = "heal", to = "friendly_creatures", n = 0, t = 1 } } },
        modelCam = CAM,
        text = "Arrival: You gain 4 life. Denizens you control get +0/+1. Gets +1/+1 for each other Council of Thorns you control."
    },
    ["HYS12"] = {   -- Putrid Strike, Putrefaction
        id = "HYS12", name = "Ancient of Decay", cost = "{4}{B}{G}", cmc = 6, color = "G", type = "Creature",
        power = 6, toughness = 6, trample = true, sunder = 2, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 137771,
        zone = ZONE, creatureType = "Elemental", npcId = 250076,
        modelCam = CAM,
        text = "Cleave. Sunder 2."
    },
    ["HYS13"] = {   -- Ricochet, Elune's Grace
        id = "HYS13", name = "Sylvestris Dusksong", cost = "{4}{G}", cmc = 5, color = "G", type = "Creature",
        power = 4, toughness = 4, reach = true, shielded = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 140306,
        zone = ZONE, creatureType = "Humanoid", npcId = 257638,
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 1 } } },
        modelCam = CAM,
        text = "Ranged. Absorb. Arrival: Deal 1 damage to each enemy denizen."
    },
    ["HYS14"] = {   -- no abilities known yet: from his name and his loot
        id = "HYS14", name = "Gharalis the Abyssal", cost = "{4}{B}{B}", cmc = 6, color = "B", type = "Creature",
        power = 6, toughness = 6, deathtouch = true, hexproof = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 138177,
        zone = ZONE, creatureType = "Undead", npcId = 250075,
        modelCam = CAM,
        text = "Execute. Anti-Magic."
    },
    ["HYS15"] = {   -- Priestess of the Eclipse: Lunar and Umbral
        id = "HYS15", name = "Anara Chillwind", cost = "{3}{W}{B}", cmc = 5, color = "W", type = "Creature",
        power = 4, toughness = 5, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136065,
        zone = ZONE, creatureType = "Humanoid", npcId = 249787,
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 2 }, { op = "heal", to = "self_player", n = 2 } } },
        modelCam = CAM,
        text = "Arrival: Deal 2 damage to each enemy denizen. You gain 2 life."
    },
    ["HYS16"] = {   -- Freezing Arrow, Pierce Armor
        id = "HYS16", name = "Tracker Stillwind", cost = "{3}{G}{G}", cmc = 5, color = "G", type = "Creature",
        power = 5, toughness = 4, haste = true, sunder = 1, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 136167,
        zone = ZONE, creatureType = "Humanoid", npcId = 250074,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Charge. Sunder 1. Arrival: Freeze the enemy denizen with the highest power."
    },
    ["HYS17"] = {   -- Breath of Decay
        id = "HYS17", name = "Nythus the Dreambound", cost = "{4}{G}{G}", cmc = 6, color = "G", type = "Creature",
        power = 5, toughness = 6, flying = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 137726,
        zone = ZONE, creatureType = "Dragonkin", npcId = 250078, npcIds = { 270696 },
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 2 } } },
        modelCam = CAM,
        text = "Airborne. Arrival: Deal 2 damage to each enemy denizen."
    },

    -- NAMED
    ["HYS18"] = {
        id = "HYS18", name = "Huntress Aelandra", cost = "{3}{W}", cmc = 4, color = "W", type = "Creature",
        power = 3, toughness = 3, firstStrike = true, reach = true, isMob = true, isBoss = true, packOnly = true, displayId = 138055,
        zone = ZONE, creatureType = "Humanoid", npcId = 254160,
        modelCam = CAM,
        text = "Ranged. Ambush."
    },
    ["HYS19"] = {
        id = "HYS19", name = "Huntress Sylandris", cost = "{3}{W}", cmc = 4, color = "W", type = "Creature",
        power = 3, toughness = 3, firstStrike = true, vigilance = true, isMob = true, isBoss = true, packOnly = true, displayId = 138056,
        zone = ZONE, creatureType = "Humanoid", npcId = 254161,
        modelCam = CAM,
        text = "Vigilant. Ambush."
    },
    ["HYS20"] = {   -- Spritewing Matriarch: Prismatic Aegis
        id = "HYS20", name = "Astraea", cost = "{3}{U}", cmc = 4, color = "U", type = "Creature",
        power = 2, toughness = 3, flying = true, shielded = true, isMob = true, isBoss = true, packOnly = true, displayId = 142976,
        zone = ZONE, creatureType = "Dragonkin", npcId = 261790,
        modelCam = CAM,
        text = "Airborne. Absorb."
    },
    ["HYS21"] = {   -- Steelbark Skin
        id = "HYS21", name = "Steelbark Ancient", cost = "{5}{G}", cmc = 6, color = "G", type = "Creature",
        power = 5, toughness = 8, bulwark = 2, isMob = true, isBoss = true, packOnly = true, displayId = 137912,
        zone = ZONE, creatureType = "Elemental", npcId = 253745,
        modelCam = CAM,
        text = "Shield Wall 2."
    },
    ["HYS22"] = {   -- Valdrus Blackthorne's own model; what it does in the raid isn't known yet
        id = "HYS22", name = "Spirit of the Wild King", cost = "{4}{G}", cmc = 5, color = "G", type = "Creature",
        power = 4, toughness = 4, vigilance = true, hexproof = true, isMob = true, isBoss = true, packOnly = true, displayId = 136172,
        zone = ZONE, creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 267796,
        modelCam = CAM,
        text = "Vigilant. Anti-Magic."
    },

    -- GIANTS AND THE BLACKTHORNE PACT
    ["HYS23"] = {   -- Frost Nova
        id = "HYS23", name = "Snow Giant", cost = "{5}{U}", cmc = 6, color = "U", type = "Creature",
        power = 5, toughness = 7, isMob = true, isBoss = true, packOnly = true, displayId = 10317,
        zone = ZONE, creatureType = "Giant", npcId = 256479,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Arrival: Freeze the enemy denizen with the highest power."
    },
    -- (270731 is Elder Minderel's helper, who freezes him in his fight)
    ["HYS24"] = {
        id = "HYS24", name = "Blackthorne Sentinel", cost = "{2}{W}", cmc = 3, color = "W", type = "Creature",
        power = 2, toughness = 3, vigilance = true, truesight = true, isMob = true, isBoss = true, packOnly = true, displayId = 139672,
        zone = ZONE, creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 256481, npcIds = { 265271, 270731 },
        modelCam = CAM,
        text = "Vigilant. Truesight."
    },
    ["HYS25"] = {
        id = "HYS25", name = "Blackthorne Huntress", cost = "{2}{G}", cmc = 3, color = "G", type = "Creature",
        power = 3, toughness = 2, firstStrike = true, isMob = true, isBoss = true, packOnly = true, displayId = 139679,
        zone = ZONE, creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 256490,
        modelCam = CAM,
        text = "Ambush."
    },
    ["HYS26"] = {   -- Multi-Shot, Rain of Arrows
        id = "HYS26", name = "Blackthorne Ranger", cost = "{3}{G}", cmc = 4, color = "G", type = "Creature",
        power = 3, toughness = 3, reach = true, isMob = true, isBoss = true, packOnly = true, displayId = 139675,
        zone = ZONE, creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 256506, npcIds = { 265272 },
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 1 } } },
        modelCam = CAM,
        text = "Ranged. Arrival: Deal 1 damage to each enemy denizen."
    },

    -- BEASTS
    ["HYS27"] = {   -- Thrash, Cleave
        id = "HYS27", name = "Elder Frostsaber", cost = "{3}{G}", cmc = 4, color = "G", type = "Creature",
        power = 4, toughness = 3, trample = true, isMob = true, isBoss = true, packOnly = true, displayId = 9958,
        zone = ZONE, creatureType = "Beast", npcId = 260787,
        modelCam = CAM,
        text = "Cleave."
    },
    ["HYS28"] = {   -- Corrosive Breath
        id = "HYS28", name = "Howling Matriarch", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 3, toughness = 4, sunder = 1, isMob = true, isBoss = true, packOnly = true, displayId = 12683,
        zone = ZONE, creatureType = "Beast", npcId = 265265,
        modelCam = CAM,
        text = "Sunder 1."
    },
    ["HYS29"] = {   -- Pierce Armor
        id = "HYS29", name = "Underdusk Frenzy", cost = "{2}{R}", cmc = 3, color = "R", type = "Creature",
        power = 3, toughness = 2, haste = true, sunder = 1, isMob = true, isBoss = true, packOnly = true, displayId = 143191,
        zone = ZONE, creatureType = "Beast", npcId = 262443,
        modelCam = CAM,
        text = "Charge. Sunder 1."
    },

    -- THE MISTS
    ["HYS30"] = {   -- Terrifying Howl
        id = "HYS30", name = "Spectral Mauler", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 4, toughness = 3, isMob = true, isBoss = true, packOnly = true, displayId = 143704,
        zone = ZONE, creatureType = "Elemental", npcId = 263407,
        etb = { ops = { { op = "tap", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Arrival: Exhaust the enemy denizen with the highest power."
    },
    ["HYS31"] = {   -- Mistrot
        id = "HYS31", name = "Mistborn Ravager", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 3, toughness = 3, deathtouch = true, isMob = true, isBoss = true, packOnly = true, displayId = 4124,
        zone = ZONE, creatureType = "Elemental", npcId = 263450,
        modelCam = CAM,
        text = "Execute."
    },
    ["HYS32"] = {   -- Shadow Bolt Volley
        id = "HYS32", name = "Seeping Wretch", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 2, toughness = 4, isMob = true, isBoss = true, packOnly = true, displayId = 144350,
        zone = ZONE, creatureType = "Elemental", npcId = 265016,
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 1 } } },
        modelCam = CAM,
        text = "Arrival: Deal 1 damage to each enemy denizen."
    },
    ["HYS33"] = {   -- Ferocious Rush
        id = "HYS33", name = "Sunless Atrocity", cost = "{4}{B}", cmc = 5, color = "B", type = "Creature",
        power = 5, toughness = 4, haste = true, isMob = true, isBoss = true, packOnly = true, displayId = 144353,
        zone = ZONE, creatureType = "Elemental", npcId = 265018,
        modelCam = CAM,
        text = "Charge."
    },
    ["HYS34"] = {
        id = "HYS34", name = "Foglurker", cost = "{2}{B}", cmc = 3, color = "B", type = "Creature",
        power = 2, toughness = 2, unblockable = true, isMob = true, isBoss = true, packOnly = true, displayId = 148230,
        zone = ZONE, creatureType = "Humanoid", npcId = 265113,
        modelCam = CAM,
        text = "Stealth."
    },
    ["HYS35"] = {   -- Blooming Rot
        id = "HYS35", name = "Rotting Keeper", cost = "{3}{G}", cmc = 4, color = "G", type = "Creature",
        power = 3, toughness = 4, fireShield = 1, isMob = true, isBoss = true, packOnly = true, displayId = 143675,
        zone = ZONE, creatureType = "Humanoid", npcId = 263338,
        modelCam = CAM,
        text = "Thorns 1."
    },

    -- The solo raid's reward (Systems\SoloEncounters.lua ENC.HYS), not a pack card. Listed
    -- with the raid on Wowhead (Humanoid, Elite) but its part there is unknown: here, one of
    -- the summit's guardians (npc 256469, model from the roster)
    ["HYS36"] = {
        id = "HYS36", name = "Ancient of War", cost = "{4}{G}{G}", cmc = 6, color = "G", type = "Creature",
        power = 5, toughness = 7, reach = true, bulwark = 2, isReward = true, displayId = 143127,
        zone = ZONE, creatureType = "Humanoid", npcEntry = 256469,
        anthem = { tag = "zone", value = ZONE, p = 1, t = 1 },
        modelCam = CAM,
        text = "Ranged. Shield Wall 2. Other Hyjal Summit denizens you control get +1/+1."
    },
})
