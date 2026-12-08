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
    -- WINTERSPRING
    ["WIN01"] = {
        id = "WIN01", name = "Winterspring Owl", cost = "{W}", cmc = 1, color = "W", type = "Creature",
        power = 1, toughness = 1, flying = true, isMob = true, isBoss = true, displayId = 6212,
        zone = "Winterspring", creatureType = "Beast", npcId = 7455,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Airborne."
    },
    ["WIN02"] = {
        id = "WIN02", name = "Ice Thistle Yeti", cost = "{U}", cmc = 1, color = "U", type = "Creature",
        power = 1, toughness = 2, isMob = true, isBoss = true, displayId = 10579,
        zone = "Winterspring", creatureType = "Humanoid", npcId = 7458,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = ""
    },
    ["WIN03"] = {
        id = "WIN03", name = "Shardtooth Mauler", cost = "{1}{R}", cmc = 2, color = "R", type = "Creature",
        power = 2, toughness = 2, isMob = true, isBoss = true, displayId = 8842,
        zone = "Winterspring", creatureType = "Beast", npcId = 7443,
        modelCam = { zoom = 0.79, camScale = 1.04, z = -0.11, rotation = 0.15 },
        text = ""
    },
    ["WIN04"] = {
        id = "WIN04", name = "Chillwind Chimaera", cost = "{1}{U}", cmc = 2, color = "U", type = "Creature",
        power = 1, toughness = 2, bulwark = 2, flying = true, isMob = true, isBoss = true, displayId = 10810,
        zone = "Winterspring", creatureType = "Beast", npcId = 7448,
        modelCam = { zoom = 0.77, camScale = 1.06, z = -0.11, rotation = 0.15 },
        text = "Airborne. Shield Wall 2."
    },
    ["WIN05"] = {
        id = "WIN05", name = "Moontouched Owlbeast", cost = "{2}{W}", cmc = 3, color = "W", type = "Creature",
        power = 3, toughness = 3, isMob = true, isBoss = true, displayId = 12237,
        zone = "Winterspring", creatureType = "Humanoid", npcId = 7453,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = ""
    },
    ["WIN06"] = {
        id = "WIN06", name = "Elder Shardtooth", cost = "{2}{G}", cmc = 3, color = "G", type = "Creature",
        power = 2, toughness = 4, isMob = true, isBoss = true, displayId = 8837,
        zone = "Winterspring", creatureType = "Beast", npcId = 7445,
        modelCam = { zoom = 0.73, camScale = 1.08, z = -0.12, rotation = 0.15 },
        text = ""
    },
    ["WIN07"] = {
        id = "WIN07", name = "Chillwind Ravager", cost = "{2}{U}{U}", cmc = 4, color = "U", type = "Creature",
        power = 4, toughness = 4, enrage = true, isMob = true, isBoss = true, displayId = 10809,
        zone = "Winterspring", creatureType = "Beast", npcId = 7449,
        modelCam = { zoom = 0.73, camScale = 1.08, z = -0.12, rotation = 0.15 },
        text = "Enrage."
    },
    ["WIN08"] = {
        id = "WIN08", name = "Winterspring Screecher", cost = "{3}{W}{W}", cmc = 5, color = "W", type = "Creature",
        power = 5, toughness = 5, flying = true, isMob = true, isBoss = true, displayId = 10833,
        zone = "Winterspring", creatureType = "Beast", npcId = 7456,
        modelCam = { zoom = 0.79, camScale = 1.04, z = -0.11, rotation = 0.15 },
        text = "Airborne."
    },
    ["WIN09"] = {
        id = "WIN09", name = "Frostsaber Huntress", cost = "{4}{U}{U}", cmc = 6, color = "U", type = "Creature",
        power = 7, toughness = 6, enrage = true, firstStrike = true, isMob = true, isBoss = true, displayId = 11444,
        zone = "Winterspring", creatureType = "Beast", npcId = 7433,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Ambush. Enrage."
    },
    ["WIN10"] = {
        dropChance = { 100, 25, 12, 6 }, rareSpawn = true,   -- rare spawn: normal rates
        id = "WIN10", name = "Lady Hederine", cost = "{5}{B}{B}", cmc = 7, color = "B", type = "Creature",
        power = 10, toughness = 10, isMob = true, isNamed = true, isBoss = true, displayId = 10925,
        zone = "Winterspring", creatureType = "Demon", npcId = 10201,
        modelCam = { zoom = 0.79, camScale = 1.04, z = -0.11, rotation = 0.15 },
        text = ""
    },
    -- Solo reward
    ["WIN11"] = {
        id = "WIN11", name = "Donova Snowden", cost = "{4}{U}", cmc = 5, color = "U", type = "Creature",
        power = 3, toughness = 4, isReward = true, displayId = 8949,
        zone = "Winterspring", creatureType = "Humanoid", npcEntry = 9298,
        etb = { ops = { { op = "tap", to = "enemy_creatures" } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Arrival: Exhaust each enemy denizen."
    },
    -- DRAGONKIN (Winterspring: Mazthoril's blue dragonflight)
    ["WIN12"] = {
        id = "WIN12", name = "Cobalt Whelp", cost = "{1}{U}", cmc = 2, color = "U", type = "Creature",
        power = 2, toughness = 1, flying = true, isMob = true, isBoss = true, displayId = 10585,
        zone = "Winterspring", creatureType = "Dragonkin", npcId = 10659,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Airborne."
    },
    ["WIN13"] = {
        id = "WIN13", name = "Spell Eater", cost = "{2}{U}", cmc = 3, color = "U", type = "Creature",
        power = 2, toughness = 3, hexproof = true, isMob = true, isBoss = true, displayId = 10583,
        zone = "Winterspring", creatureType = "Dragonkin", npcId = 10661,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Anti-Magic."
    },
    ["WIN14"] = {
        id = "WIN14", name = "Cobalt Mageweaver", cost = "{3}{U}", cmc = 4, color = "U", type = "Creature",
        power = 3, toughness = 3, isMob = true, isBoss = true, displayId = 8316,
        zone = "Winterspring", creatureType = "Dragonkin", npcId = 7437,
        etb = { target = "enemy_creature", ops = { { op = "bounce", to = "target" } } },
        modelCam = { zoom = 0.70, camScale = 1.08, z = -0.12, rotation = 0.15 },
        text = "Arrival: Return target enemy denizen to its owner's hand."
    },
    ["WIN15"] = {
        id = "WIN15", name = "Scryer", cost = "{4}{U}{U}", cmc = 6, color = "U", type = "Creature",
        power = 5, toughness = 5, flying = true, isMob = true, isNamed = true, isBoss = true, displayId = 6373,
        zone = "Winterspring", creatureType = "Dragonkin", npcId = 10664,
        etb = { ops = { { op = "draw", n = 1 } } },
        modelCam = { zoom = 0.63, camScale = 1.16, z = -0.13, rotation = 0.15 },
        text = "Airborne. Arrival: Draw 1."
    },
})
