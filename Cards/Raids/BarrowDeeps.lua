--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- RAID: THE BARROW DEEPS (WoW Forever, 10 players, opened 9 December 2026)
-- Every card here is packOnly: it never drops from a kill, and comes only from Barrow Deeps
-- booster packs, in their guaranteed slots (Systems\Packs.lua). raidBoss: a boss, a quarter
-- as likely in a pack as the rest (P.RAID_BOSS_WEIGHT), and a 25% chance of a pack when
-- killed; anything else here 1% (Packs.lua RAID KILLS). The final boss, Sonya Darkhallow, is
-- the pack's chase card (BOSS42, Cards\Bosses.lua).
-- npcIds and types from Wowhead (Forever)'s tooltips (zone 16871), displayIds from Wowhead's
-- model viewer (gathered by Claude Desktop, 2026-12-14). Creatures sharing a name with another
-- card or with a creature outside the raid (Blackmaw Shaman, Deepscar Yeti, Ice Elemental...)
-- have no card here, by the user's rule; they still roll for packs (Packs.lua RAID_NPCS_EXTRA).
-- Darlissa's displayId (2834) is a classic model and may be Wowhead's placeholder.
-- modelCams are the default until set by eye in game.
-- =========================================================================
local CAM = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 }
local ZONE = "The Barrow Deeps"

TTS:AddCards({
    -- BOSSES
    ["BRW01"] = {   -- Blizzard, Furious Smash
        id = "BRW01", name = "Chillhowl", cost = "{4}{U}{U}", cmc = 6, color = "U", type = "Creature",
        power = 6, toughness = 6, trample = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 141938,
        zone = ZONE, creatureType = "Beast", npcId = 259867,
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 2 } } },
        modelCam = CAM,
        text = "Cleave. Arrival: Deal 2 damage to each enemy denizen."
    },
    ["BRW02"] = {   -- Coiled Gallows, Enrage
        id = "BRW02", name = "Khalith the Dreadspinner", cost = "{3}{B}{B}", cmc = 5, color = "B", type = "Creature",
        power = 5, toughness = 5, deathtouch = true, enrage = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 144154,
        zone = ZONE, creatureType = "Beast", npcId = 259902,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Execute. Enrage. Arrival: Freeze the enemy denizen with the highest power."
    },
    ["BRW03"] = {   -- Crystal Breaker, Amethyst Attunement
        id = "BRW03", name = "Amethrax", cost = "{4}{W}{W}", cmc = 6, color = "W", type = "Creature",
        power = 5, toughness = 8, trample = true, bulwark = 2, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 144670,
        zone = ZONE, creatureType = "Giant", npcId = 259907,
        modelCam = CAM,
        text = "Cleave. Shield Wall 2."
    },
    -- Ravus and Darlissa: Eternal Bondage
    ["BRW04"] = {
        id = "BRW04", name = "Ravus", cost = "{3}{B}{R}", cmc = 5, color = "B", type = "Creature",
        power = 4, toughness = 4, lifelink = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 105317,
        zone = ZONE, creatureType = "Demon", npcId = 259905,
        rally = { tag = "type", value = "Demon", p = 1, t = 1 },
        modelCam = CAM,
        text = "Leech. Gets +1/+1 for each other Demon you control."
    },
    ["BRW05"] = {   -- Primal Attraction
        id = "BRW05", name = "Darlissa", cost = "{3}{B}{R}", cmc = 5, color = "R", type = "Creature",
        power = 4, toughness = 4, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 2834,
        zone = ZONE, creatureType = "Demon", npcId = 259906,
        rally = { tag = "type", value = "Demon", p = 1, t = 1 },
        etb = { ops = { { op = "tap", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Arrival: Exhaust the enemy denizen with the highest power. Gets +1/+1 for each other Demon you control."
    },
    ["BRW06"] = {   -- Summon Totem, Furious Assault
        id = "BRW06", name = "Elder Tangleclaw", cost = "{3}{G}{G}", cmc = 5, color = "G", type = "Creature",
        power = 4, toughness = 5, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 145087,
        zone = ZONE, creatureType = "Humanoid", faction = "Furbolg", npcId = 259904,
        etb = { ops = { { op = "token", id = "TOK17", n = 1 }, { op = "token", id = "TOK18", n = 1 } } },
        modelCam = CAM,
        text = "Arrival: Spawn: 1 Windfury Totem Add (0/2, Protection; other denizens you control get +1/+0) and 1 Stoneskin Totem Add (0/2, Protection; other denizens you control get +0/+1)."
    },
    ["BRW07"] = {   -- Summon Tears, Violent Swell
        id = "BRW07", name = "Well of Sorrow", cost = "{4}{U}{U}", cmc = 6, color = "U", type = "Creature",
        power = 4, toughness = 7, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 144287,
        zone = ZONE, creatureType = "Elemental", npcId = 259866,
        etb = { ops = { { op = "token", id = "TOK21", n = 2 } } },
        onAttack = { ops = { { op = "damage", to = "enemy_creatures", n = 1 } } },
        modelCam = CAM,
        text = "Arrival: Spawn: 2 Corrupted Tear Adds (2/2). Aggro: Deal 1 damage to each enemy denizen."
    },
    ["BRW08"] = {   -- Astral Presence (his images), Time Stop
        id = "BRW08", name = "Del'lynar Songwood", cost = "{4}{U}{U}", cmc = 6, color = "U", type = "Creature",
        power = 4, toughness = 5, hexproof = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 142070,
        zone = ZONE, creatureType = "Humanoid", npcId = 259911,
        etb = { ops = { { op = "token", id = "TOK22", n = 2 }, { op = "tap", to = "enemy_creatures" } } },
        modelCam = CAM,
        text = "Anti-Magic. Arrival: Spawn: 2 Arcane Image Adds (1/1, Absorb, Protection). Exhaust each enemy denizen."
    },
    ["BRW09"] = {   -- not one of the guide's bosses: Death Explosion, Summon
        id = "BRW09", name = "Umbrinoth", cost = "{4}{B}{R}", cmc = 6, color = "B", type = "Creature",
        power = 6, toughness = 6, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 144614,
        zone = ZONE, creatureType = "Demon", npcId = 259913,
        onDeath = { ops = { { op = "damage", to = "all_creatures", n = 3 } } },
        modelCam = CAM,
        text = "Martyrdom: Deal 3 damage to each denizen."
    },
    ["BRW10"] = {   -- Dreadful Pierce, Ruinous Blight
        id = "BRW10", name = "Broodweaver Arrax", cost = "{3}{B}{G}", cmc = 5, color = "G", type = "Creature",
        power = 5, toughness = 5, deathtouch = true, isMob = true, isBoss = true, packOnly = true, raidBoss = true, displayId = 146609,
        zone = ZONE, creatureType = "Beast", npcId = 271308,
        etb = { ops = { { op = "token", id = "TOK23", n = 2 } } },
        modelCam = CAM,
        text = "Execute. Arrival: Spawn: 2 Deathvenom Spiderling Adds (1/1)."
    },

    -- FROST AND STONE
    ["BRW11"] = {
        id = "BRW11", name = "Hoarfrost Revenant", cost = "{3}{U}", cmc = 4, color = "U", type = "Creature",
        power = 3, toughness = 5, shielded = true, isMob = true, isBoss = true, packOnly = true, displayId = 142231,
        zone = ZONE, creatureType = "Elemental", npcId = 260151,
        modelCam = CAM,
        text = "Absorb."
    },
    ["BRW12"] = {
        id = "BRW12", name = "Frost Elemental", cost = "{3}{U}", cmc = 4, color = "U", type = "Creature",
        power = 3, toughness = 4, isMob = true, isBoss = true, packOnly = true, displayId = 11712,
        zone = ZONE, creatureType = "Elemental", npcId = 260152,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Arrival: Freeze the enemy denizen with the highest power."
    },
    ["BRW13"] = {
        id = "BRW13", name = "Frost Giant", cost = "{5}{U}", cmc = 6, color = "U", type = "Creature",
        power = 5, toughness = 7, bulwark = 2, isMob = true, isBoss = true, packOnly = true, displayId = 9490,
        zone = ZONE, creatureType = "Giant", npcId = 260154,
        modelCam = CAM,
        text = "Shield Wall 2."
    },
    ["BRW14"] = {
        id = "BRW14", name = "Rime Elemental", cost = "{2}{U}", cmc = 3, color = "U", type = "Creature",
        power = 2, toughness = 3, reach = true, sunder = 1, isMob = true, isBoss = true, packOnly = true, displayId = 146644,
        zone = ZONE, creatureType = "Elemental", npcId = 271381,
        modelCam = CAM,
        text = "Ranged. Sunder 1."
    },
    -- (Hyjal Summit has Stone Giants too, 260786: its kills roll for a Hyjal pack, Packs.lua)
    ["BRW15"] = {
        id = "BRW15", name = "Stone Giant", cost = "{5}{W}", cmc = 6, color = "W", type = "Creature",
        power = 5, toughness = 7, trample = true, isMob = true, isBoss = true, packOnly = true, displayId = 142608,
        zone = ZONE, creatureType = "Giant", npcId = 271356,
        modelCam = CAM,
        text = "Cleave."
    },
    ["BRW16"] = {
        id = "BRW16", name = "Crystal Revenant", cost = "{3}{W}", cmc = 4, color = "W", type = "Creature",
        power = 2, toughness = 5, shielded = true, fireShield = 1, isMob = true, isBoss = true, packOnly = true, displayId = 145174,
        zone = ZONE, creatureType = "Elemental", npcId = 267834,
        modelCam = CAM,
        text = "Absorb. Thorns 1."
    },

    -- FUNGI AND SPIRITS
    ["BRW17"] = {   -- Curative Spores
        id = "BRW17", name = "Blistering Carbuncle", cost = "{2}{G}", cmc = 3, color = "G", type = "Creature",
        power = 1, toughness = 4, isMob = true, isBoss = true, packOnly = true, displayId = 144567,
        zone = ZONE, creatureType = "Elemental", npcId = 265648,
        etb = { ops = { { op = "heal", to = "friendly_creatures", n = 0, t = 1 } } },
        modelCam = CAM,
        text = "Arrival: Denizens you control get +0/+1."
    },
    ["BRW18"] = {
        id = "BRW18", name = "Fungal Abomination", cost = "{4}{G}", cmc = 5, color = "G", type = "Creature",
        power = 4, toughness = 6, enrage = true, isMob = true, isBoss = true, packOnly = true, displayId = 142421,
        zone = ZONE, creatureType = "Elemental", npcId = 260433,
        modelCam = CAM,
        text = "Enrage."
    },
    ["BRW19"] = {
        id = "BRW19", name = "Fungal Brute", cost = "{3}{G}", cmc = 4, color = "G", type = "Creature",
        power = 4, toughness = 4, trample = true, isMob = true, isBoss = true, packOnly = true, displayId = 16109,
        zone = ZONE, creatureType = "Elemental", npcId = 265713,
        modelCam = CAM,
        text = "Cleave."
    },
    ["BRW20"] = {   -- a Druid of the Claw
        id = "BRW20", name = "Phantom Druid", cost = "{3}{G}", cmc = 4, color = "G", type = "Creature",
        power = 3, toughness = 4, support = true, isMob = true, isBoss = true, packOnly = true, displayId = 142450,
        zone = ZONE, creatureType = "Undead", npcId = 260452,
        modelCam = CAM,
        text = "Support."
    },
    ["BRW21"] = {
        id = "BRW21", name = "Spectral Wildkin", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 3, toughness = 4, reach = true, isMob = true, isBoss = true, packOnly = true, displayId = 142455,
        zone = ZONE, creatureType = "Undead", npcId = 260456,
        modelCam = CAM,
        text = "Ranged."
    },

    -- SPIDERS
    ["BRW22"] = {
        id = "BRW22", name = "Deathvenom Spider", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 3, toughness = 3, deathtouch = true, isMob = true, isBoss = true, packOnly = true, displayId = 2433,
        zone = ZONE, creatureType = "Beast", npcId = 260575,
        etb = { ops = { { op = "token", id = "TOK23", n = 1 } } },
        modelCam = CAM,
        text = "Execute. Arrival: Spawn: 1 Deathvenom Spiderling Add (1/1)."
    },
    ["BRW23"] = {
        id = "BRW23", name = "Deathvenom Crawler", cost = "{2}{B}", cmc = 3, color = "B", type = "Creature",
        power = 2, toughness = 3, deathtouch = true, isMob = true, isBoss = true, packOnly = true, displayId = 144598,
        zone = ZONE, creatureType = "Beast", npcId = 265694,
        modelCam = CAM,
        text = "Execute."
    },
    ["BRW24"] = {
        id = "BRW24", name = "Deepfrost Weaver", cost = "{3}{U}", cmc = 4, color = "U", type = "Creature",
        power = 2, toughness = 4, reach = true, isMob = true, isBoss = true, packOnly = true, displayId = 118566,
        zone = ZONE, creatureType = "Beast", npcId = 266586,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" } } },
        modelCam = CAM,
        text = "Ranged. Arrival: Freeze the enemy denizen with the highest power."
    },
    ["BRW25"] = {   -- Poison Charge
        id = "BRW25", name = "Deepfrost Matriarch", cost = "{4}{G}", cmc = 5, color = "G", type = "Creature",
        power = 4, toughness = 4, haste = true, isMob = true, isBoss = true, packOnly = true, displayId = 144598,
        zone = ZONE, creatureType = "Beast", npcId = 266605,
        etb = { ops = { { op = "token", id = "TOK24", n = 2 } } },
        modelCam = CAM,
        text = "Charge. Arrival: Spawn: 2 Deepfrost Spiderling Adds (1/1)."
    },

    -- DEEPSCAR AND BLACKMAW
    ["BRW26"] = {
        id = "BRW26", name = "Deepscar Wendigo", cost = "{4}{U}", cmc = 5, color = "U", type = "Creature",
        power = 4, toughness = 5, enrage = true, isMob = true, isBoss = true, packOnly = true, displayId = 10943,
        zone = ZONE, creatureType = "Humanoid", npcId = 266592,
        modelCam = CAM,
        text = "Enrage."
    },
    ["BRW27"] = {
        id = "BRW27", name = "Deepscar Seer", cost = "{2}{U}", cmc = 3, color = "U", type = "Creature",
        power = 1, toughness = 4, support = true, isMob = true, isBoss = true, packOnly = true, displayId = 7336,
        zone = ZONE, creatureType = "Humanoid", npcId = 266595,
        etb = { ops = { { op = "draw", n = 1 } } },
        modelCam = CAM,
        text = "Support. Arrival: Draw 1."
    },
    ["BRW28"] = {
        id = "BRW28", name = "Blackmaw Avenger", cost = "{3}{R}", cmc = 4, color = "R", type = "Creature",
        power = 4, toughness = 3, haste = true, enrage = true, isMob = true, isBoss = true, packOnly = true, displayId = 5851,
        zone = ZONE, creatureType = "Humanoid", faction = "Furbolg", npcId = 267528,
        modelCam = CAM,
        text = "Charge. Enrage."
    },
    ["BRW29"] = {
        id = "BRW29", name = "Blackmaw Augur", cost = "{2}{G}", cmc = 3, color = "G", type = "Creature",
        power = 2, toughness = 3, isMob = true, isBoss = true, packOnly = true, displayId = 6825,
        zone = ZONE, creatureType = "Humanoid", faction = "Furbolg", npcId = 267530,
        anthem = { tag = "faction", value = "Furbolg", t = 1 },
        modelCam = CAM,
        text = "Other Furbolgs you control get +0/+1."
    },
    ["BRW30"] = {
        id = "BRW30", name = "Blackmaw Defender", cost = "{3}{W}", cmc = 4, color = "W", type = "Creature",
        power = 2, toughness = 6, defender = true, bulwark = 2, isMob = true, isBoss = true, packOnly = true, displayId = 11363,
        zone = ZONE, creatureType = "Humanoid", faction = "Furbolg", npcId = 267531,
        modelCam = CAM,
        text = "Protection. Shield Wall 2."
    },
    ["BRW31"] = {
        id = "BRW31", name = "Blackmaw Hunter", cost = "{3}{G}", cmc = 4, color = "G", type = "Creature",
        power = 3, toughness = 3, reach = true, firstStrike = true, isMob = true, isBoss = true, packOnly = true, displayId = 6828,
        zone = ZONE, creatureType = "Humanoid", faction = "Furbolg", npcId = 267799,
        modelCam = CAM,
        text = "Ranged. Ambush."
    },
    ["BRW32"] = {
        id = "BRW32", name = "Blackmaw Screecher", cost = "{1}{G}", cmc = 2, color = "G", type = "Creature",
        power = 2, toughness = 1, haste = true, isMob = true, isBoss = true, packOnly = true, displayId = 146349,
        zone = ZONE, creatureType = "Beast", npcId = 271419,
        modelCam = CAM,
        text = "Charge."
    },

    -- LEGASHI
    ["BRW33"] = {
        id = "BRW33", name = "Legashi Spiritcaller", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 3, toughness = 4, lifelink = true, isMob = true, isBoss = true, packOnly = true, displayId = 2010,
        zone = ZONE, creatureType = "Demon", faction = "Satyr", npcId = 271405,
        modelCam = CAM,
        text = "Leech."
    },
    ["BRW34"] = {
        id = "BRW34", name = "Legashi Warlock", cost = "{3}{B}", cmc = 4, color = "B", type = "Creature",
        power = 2, toughness = 3, isMob = true, isBoss = true, packOnly = true, displayId = 2007,
        zone = ZONE, creatureType = "Demon", faction = "Satyr", npcId = 271411,
        etb = { ops = { { op = "damage", to = "enemy_player", n = 2 } } },
        modelCam = CAM,
        text = "Arrival: Deal 2 damage to the opponent."
    },
    ["BRW35"] = {
        id = "BRW35", name = "Enslaved Felhunter", cost = "{2}{B}", cmc = 3, color = "B", type = "Creature",
        power = 2, toughness = 3, hexproof = true, isMob = true, isBoss = true, packOnly = true, displayId = 1913,
        zone = ZONE, creatureType = "Demon", npcId = 271413,
        modelCam = CAM,
        text = "Anti-Magic."
    },

    -- The solo raid's reward (Systems\SoloEncounters.lua ENC.BRW), not a pack card: the
    -- Watchers' agent in Winterspring who takes the Corrupted Gemstone and opens the barrow's
    -- sealed door (npc and model from forever.warcraftdb.com)
    ["BRW36"] = {
        id = "BRW36", name = "Thera Duskwhisper", cost = "{3}{U}{U}", cmc = 5, color = "U", type = "Creature",
        power = 3, toughness = 5, vigilance = true, isReward = true, displayId = 145525,
        zone = ZONE, creatureType = "Humanoid", npcEntry = 268606,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" }, { op = "draw", n = 1 } } },
        modelCam = CAM,
        text = "Vigilant. Arrival: Freeze the enemy denizen with the highest power, then draw a card."
    },
})
