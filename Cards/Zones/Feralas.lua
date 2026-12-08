--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- ZONE CREATURES (10 per zone) - UNLOCKED BY KILLING THEM (isBoss = true reuses BossTracker as-is)
-- Names / displayIds / creatureId come from the classicdb creature_template table.
-- =========================================================================
TTS:AddCards({
    -- FERALAS
    ["FER01"] = {
        id = "FER01", name = "Woodpaw Mystic", cost = "{W}", cmc = 1, color = "W", type = "Creature",
        power = 1, toughness = 2, isMob = true, isBoss = true, displayId = 10794,
        zone = "Feralas", creatureType = "Humanoid", faction = "Gnoll", npcId = 5254,
        modelCam = { zoom = 0.79, camScale = 1.04, z = -0.11, rotation = 0.15 },
        text = ""
    },
    ["FER02"] = {
        id = "FER02", name = "Woodpaw Reaver", cost = "{R}", cmc = 1, color = "R", type = "Creature",
        power = 1, toughness = 1, enrage = true, bulwark = 2, firstStrike = true, isMob = true, isBoss = true, displayId = 10795,
        zone = "Feralas", creatureType = "Humanoid", faction = "Gnoll", npcId = 5255,
        modelCam = { zoom = 0.79, camScale = 1.04, z = -0.11, rotation = 0.15 },
        text = "Ambush. Enrage. Shield Wall 2."
    },
    ["FER03"] = {
        id = "FER03", name = "Groddoc Ape", cost = "{1}{G}", cmc = 2, color = "G", type = "Creature",
        power = 2, toughness = 2, isMob = true, isBoss = true, displayId = 3186,
        zone = "Feralas", creatureType = "Beast", npcId = 5260,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = ""
    },
    ["FER04"] = {
        id = "FER04", name = "Hatecrest Sorceress", cost = "{1}{U}", cmc = 2, color = "U", type = "Creature",
        power = 3, toughness = 2, blink = true, isMob = true, isBoss = true, displayId = 11260,
        zone = "Feralas", creatureType = "Humanoid", faction = "Naga", npcId = 5336,
        modelCam = { zoom = 0.80, camScale = 1.04, z = -0.11, rotation = 0.15 },
        text = "Blink."
    },
    ["FER05"] = {
        id = "FER05", name = "Longtooth Howler", cost = "{2}{W}", cmc = 3, color = "W", type = "Creature",
        power = 3, toughness = 2, haste = true, isMob = true, isBoss = true, displayId = 3202,
        zone = "Feralas", creatureType = "Beast", npcId = 5287,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Charge."
    },
    ["FER06"] = {
        id = "FER06", name = "Grizzled Ironfur Bear", cost = "{2}{G}", cmc = 3, color = "G", type = "Creature",
        power = 2, toughness = 4, isMob = true, isBoss = true, displayId = 8838,
        zone = "Feralas", creatureType = "Beast", npcId = 5272,
        modelCam = { zoom = 0.79, camScale = 1.04, z = -0.11, rotation = 0.15 },
        text = ""
    },
    ["FER07"] = {
        id = "FER07", name = "Frayfeather Patriarch", cost = "{2}{U}{U}", cmc = 4, color = "U", type = "Creature",
        power = 4, toughness = 4, isMob = true, isBoss = true, displayId = 6756,
        zone = "Feralas", creatureType = "Beast", npcId = 5306,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = ""
    },
    ["FER08"] = {
        id = "FER08", name = "Sea Spray", cost = "{3}{U}{U}", cmc = 5, color = "U", type = "Creature",
        power = 4, toughness = 6, hexproof = true, isMob = true, isBoss = true, displayId = 5562,
        zone = "Feralas", creatureType = "Elemental", npcId = 5462,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Anti-Magic."
    },
    ["FER09"] = {
        id = "FER09", name = "Sea Elemental", cost = "{4}{U}{U}", cmc = 6, color = "U", type = "Creature",
        power = 5, toughness = 7, support = true, isMob = true, isBoss = true, displayId = 5450,
        zone = "Feralas", creatureType = "Elemental", npcId = 5461,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Support."
    },
    ["FER10"] = {
        dropChance = { 100, 25, 12, 6 }, rareSpawn = true,   -- rare spawn: normal rates
        id = "FER10", name = "Antilus the Soarer", cost = "{5}{U}{U}", cmc = 7, color = "U", type = "Creature",
        power = 9, toughness = 9, flying = true, isMob = true, isNamed = true, isBoss = true, displayId = 10889,
        zone = "Feralas", creatureType = "Beast", npcId = 5347,
        modelCam = { zoom = 0.58, camScale = 1.20, z = -0.14, rotation = 0.15 },
        text = "Airborne."
    },
    -- Solo reward
    ["FER11"] = {
        id = "FER11", name = "Kindal Moonweaver", cost = "{2}{G}{G}", cmc = 4, color = "G", type = "Creature",
        power = 3, toughness = 4, isReward = true, displayId = 7044,
        zone = "Feralas", creatureType = "Humanoid", npcEntry = 7956,
        anthem = { tag = "zone", value = "Feralas", p = 1, t = 1 },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Other Feralas denizens you control get +1/+1."
    },
    -- DRAGONKIN (Feralas)
    ["FER12"] = {
        id = "FER12", name = "Sprite Darter", cost = "{U}", cmc = 1, color = "U", type = "Creature",
        power = 1, toughness = 1, flying = true, isMob = true, isBoss = true, displayId = 2158,
        zone = "Feralas", creatureType = "Dragonkin", npcId = 5278,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Airborne."
    },
    ["FER13"] = {
        id = "FER13", name = "Sprite Dragon", cost = "{2}{U}", cmc = 3, color = "U", type = "Creature",
        power = 2, toughness = 2, flying = true, isMob = true, isBoss = true, displayId = 8471,
        zone = "Feralas", creatureType = "Dragonkin", npcId = 5276,
        etb = { ops = { { op = "draw", n = 1 } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Airborne. Arrival: Draw 1."
    },
    ["FER14"] = {
        id = "FER14", name = "Jademir Boughguard", cost = "{3}{G}{G}", cmc = 5, color = "G", type = "Creature",
        power = 5, toughness = 6, support = true, isMob = true, isBoss = true, displayId = 12509,
        zone = "Feralas", creatureType = "Dragonkin", npcId = 5320,
        modelCam = { zoom = 0.70, camScale = 1.08, z = -0.12, rotation = 0.15 },
        text = "Support."
    },
})
