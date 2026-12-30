--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- DUNGEON CREATURES & BOSSES - UNLOCKED BY KILLING THEM (same isMob/isBoss tracking as zone creatures)
-- Names / displayIds / npcId come from the classicdb creature_template table; all are dungeon elites.
-- Final dungeon bosses keep their dedicated BOSSxx cards below.
-- =========================================================================
TTS:AddCards({
    -- SCARLET MONASTERY
    ["SMO01"] = {
        id = "SMO01", name = "Scarlet Torturer", cost = "{2}{W}", cmc = 3, color = "W", type = "Creature",
        power = 2, toughness = 3, chainPull = true, isMob = true, isBoss = true, displayId = 2607,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 4306,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Chain Pull."
    },
    ["SMO02"] = {
        id = "SMO02", name = "Scarlet Tracking Hound", cost = "{1}{G}", cmc = 2, color = "G", type = "Creature",
        power = 3, toughness = 2, haste = true, truesight = true, isMob = true, isBoss = true, displayId = 2709,
        zone = "Scarlet Monastery", creatureType = "Beast", faction = "Scarlet Crusade", npcId = 4304,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Charge. Truesight."
    },
    ["SMO03"] = {
        id = "SMO03", name = "Scarlet Monk", cost = "{2}{W}", cmc = 3, color = "W", type = "Creature",
        power = 4, toughness = 3, firstStrike = true, isMob = true, isBoss = true, displayId = 2604,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 4540,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Ambush."
    },
    ["SMO04"] = {
        id = "SMO04", name = "Scarlet Adept", cost = "{2}{W}", cmc = 3, color = "W", type = "Creature",
        power = 3, toughness = 4, lifelink = true, isMob = true, isBoss = true, displayId = 5725,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 4296,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Leech."
    },
    ["SMO05"] = {
        id = "SMO05", name = "Haunting Phantasm", cost = "{2}{B}", cmc = 3, color = "B", type = "Creature",
        power = 2, toughness = 3, unblockable = true, isMob = true, isBoss = true, displayId = 4629,
        zone = "Scarlet Monastery", creatureType = "Undead", npcId = 6427,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Stealth."
    },
    ["SMO06"] = {
        id = "SMO06", name = "Scarlet Myrmidon", cost = "{2}{R}{R}", cmc = 4, color = "R", type = "Creature",
        power = 6, toughness = 4, enrage = true, trample = true, isMob = true, isBoss = true, displayId = 2515,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 4295,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Cleave. Enrage."
    },
    ["SMO07"] = {
        id = "SMO07", name = "Scarlet Champion", cost = "{2}{W}{W}", cmc = 4, color = "W", type = "Creature",
        power = 3, toughness = 3, support = true, isMob = true, isBoss = true, displayId = 2460,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 4302,
        rally = { tag = "faction", value = "Scarlet Crusade", p = 1, t = 1 },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Support. Gets +1/+1 for each other Scarlet Crusade you control."
    },
    ["SMO08"] = {
        id = "SMO08", name = "Interrogator Vishas", cost = "{2}{B}{B}", cmc = 4, color = "B", type = "Creature",
        power = 5, toughness = 6, deathtouch = true, isMob = true, isBoss = true, displayId = 2044,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 3983,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Execute."
    },
    ["SMO09"] = {
        id = "SMO09", name = "Houndmaster Loksey", cost = "{3}{G}{G}", cmc = 5, color = "G", type = "Creature",
        power = 5, toughness = 5, haste = true, isMob = true, isBoss = true, displayId = 2040,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 3974,
        anthem = { tag = "type", value = "Beast", kw = { "haste" } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Charge. Other Beasts you control have Charge."
    },
    ["SMO10"] = {
        dropChance = { 100, 25, 12, 6 }, rareSpawn = true,   -- rare spawn: normal rates
        id = "SMO10", name = "Fallen Champion", cost = "{3}{B}{B}", cmc = 5, color = "B", type = "Creature",
        power = 7, toughness = 7, bulwark = 2, lifelink = true, isMob = true, isBoss = true, displayId = 5230,
        zone = "Scarlet Monastery", creatureType = "Undead", npcId = 6488,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Leech. Shield Wall 2."
    },
    ["SMO11"] = {
        dropChance = { 100, 25, 12, 6 }, rareSpawn = true,   -- rare spawn: normal rates
        id = "SMO11", name = "Ironspine", cost = "{3}{B}{B}", cmc = 5, color = "B", type = "Creature",
        power = 7, toughness = 8, support = true, isMob = true, isBoss = true, displayId = 5231,
        zone = "Scarlet Monastery", creatureType = "Undead", npcId = 6489,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Support."
    },
    ["SMO12"] = {
        id = "SMO12", name = "High Inquisitor Fairbanks", cost = "{3}{W}{W}", cmc = 5, color = "W", type = "Creature",
        power = 6, toughness = 8, shielded = true, lifelink = true, isMob = true, isBoss = true, displayId = 2605,
        zone = "Scarlet Monastery", creatureType = "Undead", faction = "Scarlet Crusade", npcId = 4542,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Leech. Absorb."
    },
    ["SMO13"] = {
        id = "SMO13", name = "Scarlet Commander Mograine", cost = "{4}{W}{W}", cmc = 6, color = "W", type = "Creature",
        power = 7, toughness = 8, support = true, isMob = true, isBoss = true, displayId = 2042,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 3976,
        anthem = { tag = "faction", value = "Scarlet Crusade", p = 1, t = 1 },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Support. Other Scarlet Crusade you control get +1/+1."
    },
    -- Solo reward
    ["SMO14"] = {
        dropChance = { 100, 25, 12, 6 }, rareSpawn = true,   -- rare spawn: normal rates
        id = "SMO14", name = "Azshir the Sleepless", cost = "{3}{B}{B}", cmc = 5, color = "B", type = "Creature",
        power = 5, toughness = 6, isReward = true, displayId = 5534,
        zone = "Scarlet Monastery", creatureType = "Undead", npcEntry = 6490,
        anthem = { tag = "zone", value = "Scarlet Monastery", p = 1, t = 1 },
        etb = { ops = { { op = "raise", src = "own" } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Arrival: Return a denizen card from your graveyard to the battlefield. Other Scarlet Monastery denizens you control get +1/+1."
    },
})
