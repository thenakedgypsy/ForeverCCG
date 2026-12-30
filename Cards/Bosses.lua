--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- BOSS CARDS (WITH RESTORED ART PATHS & 3D MODEL DATA)
-- packDrop = "<pack key>": every kill of this boss that the collection credits also gives
-- one booster pack of that kind (Systems\Packs.lua P.TYPES): the final dungeon bosses here
-- give "dungeon"; a raid boss's card names its raid's pack ("onyxia", "hyjal", ...).
-- packOnly = true: never drops from the kill itself, and never comes from a pack's ordinary
-- slots: only as the chase card of its own pack (Systems\Packs.lua P.TYPES chase).
-- maxCopies = n: the most copies a player can own and play (TTS:CardMaxCopies; default 4).
-- =========================================================================
TTS:AddCards({
    -- RFC: Bazzalan
    ["BOSS01"] = {
        id = "BOSS01", name = "Bazzalan", cost = "{2}{B}", cmc = 3, color = "B", type = "Creature",
        power = 3, toughness = 4, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 2007,
        zone = "Ragefire Chasm", creatureType = "Demon", faction = "Burning Blade", moreFactions = { "Satyr" }, npcId = 11519,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.10, rotation = 0.15 },
        text = "{T}: Deal 2 damage to the opponent. You gain 2 life."
    },

    -- Deadmines: Edwin VanCleef
    ["BOSS02"] = {
        id = "BOSS02", name = "Edwin VanCleef", cost = "{1}{R}{B}", cmc = 3, color = "B", type = "Creature",
        power = 4, toughness = 3, haste = true, firstStrike = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 2029,
        zone = "The Deadmines", creatureType = "Humanoid", faction = "Defias", npcId = 639,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.12, rotation = 0.20 },
        anthem = { tag = "faction", value = "Defias", p = 1 },
        text = "Charge. Ambush. Other Defias you control get +1/+0."
    },

    -- Wailing Caverns: Mutanus the Devourer
    ["BOSS03"] = {
        id = "BOSS03", name = "Mutanus the Devourer", cost = "{3}{U}{B}", cmc = 5, color = "U", type = "Creature",
        power = 7, toughness = 8, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 4088,
        zone = "Wailing Caverns", creatureType = "Humanoid", faction = "Murloc", npcId = 3654,
        modelCam = { zoom = 0.55, camScale = 1.25, z = -0.18, rotation = 0.15 },
        text = "Aggro: The defending player discards a card and takes 1 damage."
    },

    -- Shadowfang Keep: Archmage Arugal
    ["BOSS04"] = {
        id = "BOSS04", name = "Archmage Arugal", cost = "{2}{U}{U}", cmc = 4, color = "U", type = "Creature",
        power = 4, toughness = 5, blink = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 2353,
        zone = "Shadowfang Keep", creatureType = "Humanoid", npcId = 4275,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.10, rotation = 0.15 },
        text = "Blink. {T}, {2}{U}: Put target Exhausted denizen on top of its owner's deck."
    },

    -- Blackfathom Deeps: Aku'mai
    ["BOSS05"] = {
        id = "BOSS05", name = "Aku'mai", cost = "{4}{G}{U}", cmc = 6, color = "G", type = "Creature",
        power = 8, toughness = 9, trample = true, bulwark = 2, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 2837,
        zone = "Blackfathom Deeps", creatureType = "Beast", npcId = 4829,
        modelCam = { zoom = 0.50, camScale = 0.95, z = 0.00, rotation = 0 },
        text = "Cleave. Shield Wall 2."
    },

    -- Stockade: Bazil Thredd
    ["BOSS06"] = {
        id = "BOSS06", name = "Bazil Thredd", cost = "{2}{B}", cmc = 3, color = "B", type = "Creature",
        power = 4, toughness = 4, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 1621,
        zone = "The Stockade", creatureType = "Humanoid", faction = "Defias", npcId = 1716,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.12, rotation = 0.15 },
        anthem = { tag = "faction", value = "Defias", p = 1, t = 1 },
        text = "Other Defias you control get +1/+1."
    },

    -- Gnomeregan: Mekgineer Thermaplugg
    ["BOSS07"] = {
        id = "BOSS07", name = "Mekgineer Thermaplugg", cost = "{3}{R}{R}", cmc = 5, color = "R", type = "Creature",
        power = 7, toughness = 7, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 6980,
        zone = "Gnomeregan", creatureType = "Humanoid", npcId = 7800,
        modelCam = { zoom = 0.70, camScale = 0.90, z = 0.05, rotation = 0.15 },
        text = "{T}, {1}{R}: Deal 1 damage to each enemy denizen."
    },

    -- Razorfen Kraul: Charlga Razorflank
    ["BOSS08"] = {
        id = "BOSS08", name = "Charlga Razorflank", cost = "{2}{G}{G}", cmc = 4, color = "G", type = "Creature",
        power = 5, toughness = 6, reach = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 4642,
        zone = "Razorfen Kraul", creatureType = "Humanoid", faction = "Quilboar", npcId = 4421,
        modelCam = { zoom = 0.70, camScale = 1.10, z = -0.12, rotation = 0.15 },
        text = "{T}, {1}{G}: Freeze target denizen. Ranged."
    },

    -- SM Graveyard: Bloodmage Thalnos
    ["BOSS09"] = {
        id = "BOSS09", name = "Bloodmage Thalnos", cost = "{1}{B}", cmc = 2, color = "B", type = "Creature",
        power = 2, toughness = 2, deathtouch = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 11396,
        zone = "Scarlet Monastery", creatureType = "Undead", faction = "Scarlet Crusade", npcId = 4543,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.10, rotation = 0.15 },
        text = "Execute. Martyrdom: Draw 1."
    },

    -- SM Library: Arcanist Doan
    ["BOSS10"] = {
        id = "BOSS10", name = "Arcanist Doan", cost = "{2}{U}{R}", cmc = 4, color = "R", type = "Creature",
        power = 5, toughness = 5, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 5266,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 6487,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.12, rotation = 0.15 },
        text = "{T}, {1}{R}: Deal 1 damage to each enemy denizen."
    },

    -- SM Armory: Herod
    ["BOSS11"] = {
        id = "BOSS11", name = "Herod", cost = "{2}{R}{R}", cmc = 4, color = "R", type = "Creature",
        power = 6, toughness = 5, enrage = true, bulwark = 2, haste = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 2041,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 3975,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.15, rotation = 0.20 },
        text = "Charge. Enrage. Shield Wall 2. Attacks each combat if able. Aggro: Gets +2/+0 until end of turn."
    },

    -- SM Cathedral: High Inquisitor Whitemane
    ["BOSS12"] = {
        id = "BOSS12", name = "High Inquisitor Whitemane", cost = "{2}{W}{W}", cmc = 4, color = "W", type = "Creature",
        power = 4, toughness = 6, shielded = true, lifelink = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 2043,
        zone = "Scarlet Monastery", creatureType = "Humanoid", faction = "Scarlet Crusade", npcId = 3977,
        modelCam = { zoom = 0.85, camScale = 1.0, z = -0.15, rotation = 0.20 },
        enterSound = 5840,   -- "Arise, my champion!" (Sound.lua)
        text = "Leech. Absorb. Arrival: Return the last other denizen card put into your graveyard to the battlefield."
    },

    -- Razorfen Downs: Amnennar the Coldbringer
    ["BOSS13"] = {
        id = "BOSS13", name = "Amnennar the Coldbringer", cost = "{3}{U}{B}", cmc = 5, color = "U", type = "Creature",
        power = 6, toughness = 8, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 7971,
        zone = "Razorfen Downs", creatureType = "Undead", npcId = 7358,
        modelCam = { zoom = 0.65, camScale = 1.20, z = -0.15, rotation = 0.15 },
        text = "Aggro: Freeze the ready enemy denizen with the highest power."
    },

    -- Uldaman: Archaedas
    ["BOSS14"] = {
        id = "BOSS14", name = "Archaedas", cost = "{4}{W}{W}", cmc = 6, color = "W", type = "Creature",
        power = 8, toughness = 10, vigilance = true, hexproof = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 5988,
        zone = "Uldaman", creatureType = "Giant", npcId = 2748,
        modelCam = { zoom = 0.40, camScale = 1.40, z = -0.22, rotation = 0.15 },
        text = "Vigilant. Anti-Magic."
    },

    -- Zul'Farrak: Chief Ukorz Sandscalp
    ["BOSS15"] = {
        id = "BOSS15", name = "Chief Ukorz Sandscalp", cost = "{3}{R}{R}", cmc = 5, color = "R", type = "Creature",
        power = 7, toughness = 7, enrage = true, bulwark = 2, haste = true, trample = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 6439,
        zone = "Zul'Farrak", creatureType = "Humanoid", faction = "Troll", npcId = 7267,
        modelCam = { zoom = 0.70, camScale = 1.15, z = -0.15, rotation = 0.15 },
        text = "Cleave. Charge. Enrage. Shield Wall 2. Gets +3/+0 while your life is 10 or less."
    },

    -- Maraudon: Princess Theradras
    ["BOSS16"] = {
        id = "BOSS16", name = "Princess Theradras", cost = "{4}{G}{G}", cmc = 6, color = "G", type = "Creature",
        power = 9, toughness = 9, trample = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 12292,
        zone = "Maraudon", creatureType = "Elemental", npcId = 12201,
        modelCam = { zoom = 0.35, camScale = 1.60, z = -0.25, rotation = 0.10 },
        text = "Cleave. Aggro: If unblocked, destroy one of the defending player's Prayers."
    },

    -- Sunken Temple: Shade of Eranikus
    ["BOSS17"] = {
        id = "BOSS17", name = "Shade of Eranikus", cost = "{3}{U}{G}", cmc = 5, color = "G", type = "Creature",
        power = 8, toughness = 8, flying = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 7806,
        zone = "Sunken Temple", creatureType = "Dragonkin", npcId = 5709,
        modelCam = { zoom = 0.25, camScale = 1.80, z = -0.05, rotation = -0.20 },
        text = "Airborne. Freezes any denizen it deals combat damage to."
    },

    -- BRD: Emperor Dagran Thaurissan
    ["BOSS18"] = {
        id = "BOSS18", name = "Emperor Dagran Thaurissan", cost = "{3}{R}{W}", cmc = 5, color = "R", type = "Creature",
        power = 7, toughness = 7, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 8807,
        zone = "Blackrock Depths", creatureType = "Humanoid", faction = "Dark Iron", npcId = 9019,
        modelCam = { zoom = 0.75, camScale = 0.95, z = 0.00, rotation = 0.15 },
        text = "Other denizens you control gain +1/+1 and Support."
    },

    -- LBRS: Overlord Wyrmthalak
    ["BOSS19"] = {
        id = "BOSS19", name = "Overlord Wyrmthalak", cost = "{4}{R}{B}", cmc = 6, color = "R", type = "Creature",
        power = 9, toughness = 8, trample = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 8711,
        zone = "Blackrock Spire", creatureType = "Dragonkin", faction = "Blackrock", npcId = 9568,
        modelCam = { zoom = 0.50, camScale = 1.35, z = -0.20, rotation = 0.15 },
        text = "Cleave. Arrival: Deal 3 damage to each enemy denizen."
    },

    -- UBRS: General Drakkisath
    ["BOSS20"] = {
        id = "BOSS20", name = "General Drakkisath", cost = "{5}{R}{R}", cmc = 7, color = "R", type = "Creature",
        power = 10, toughness = 9, bulwark = 2, hexproof = true, trample = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 10115,
        zone = "Blackrock Spire", creatureType = "Dragonkin", faction = "Blackrock", npcId = 10363,
        modelCam = { zoom = 0.40, camScale = 1.50, z = -0.25, rotation = 0.15 },
        text = "Cleave. Anti-Magic. Shield Wall 2. All other denizens lose and cannot gain Charge."
    },

    -- Dire Maul East: Alzzin the Wildshaper
    ["BOSS21"] = {
        id = "BOSS21", name = "Alzzin the Wildshaper", cost = "{3}{G}{G}", cmc = 5, color = "G", type = "Creature",
        power = 7, toughness = 8, deathtouch = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 14416,
        zone = "Dire Maul", creatureType = "Demon", faction = "Satyr", npcId = 11492,
        modelCam = { zoom = 0.70, camScale = 1.10, z = -0.15, rotation = 0.15 },
        text = "{T}: You gain 4 life. Execute."
    },

    -- Dire Maul West: Prince Tortheldrin
    ["BOSS22"] = {
        id = "BOSS22", name = "Prince Tortheldrin", cost = "{2}{U}{B}", cmc = 4, color = "U", type = "Creature",
        power = 5, toughness = 5, bulwark = 2, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 11256,
        zone = "Dire Maul", creatureType = "Humanoid", npcId = 11486,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.12, rotation = 0.15 },
        text = "Shield Wall 2. {2}{U}: Draw 1, then discard a card. Gets +1/+1 until end of turn."
    },

    -- Dire Maul North: King Gordok
    ["BOSS23"] = {
        id = "BOSS23", name = "King Gordok", cost = "{4}{G}{R}", cmc = 6, color = "R", type = "Creature",
        power = 10, toughness = 8, enrage = true, trample = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 11583,
        zone = "Dire Maul", creatureType = "Humanoid", faction = "Ogre", npcId = 11501,
        modelCam = { zoom = 0.45, camScale = 1.45, z = -0.22, rotation = 0.15 },
        text = "Cleave. Enrage. Aggro: Gets +2/+0 until end of turn."
    },

    -- Scholomance: Darkmaster Gandling
    ["BOSS24"] = {
        id = "BOSS24", name = "Darkmaster Gandling", cost = "{3}{B}{B}", cmc = 5, color = "B", type = "Creature",
        power = 6, toughness = 7, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 11070,
        zone = "Scholomance", creatureType = "Humanoid", npcId = 1853,
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.12, rotation = 0.15 },
        text = "Whenever another denizen you control dies: Draw 1."
    },

    -- Stratholme: Baron Rivendare
    ["BOSS25"] = {
        id = "BOSS25", name = "Baron Rivendare", cost = "{4}{B}{B}", cmc = 6, color = "B", type = "Creature",
        power = 8, toughness = 8, lifelink = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 10729,
        zone = "Stratholme", creatureType = "Undead", npcId = 10440,
        modelCam = { zoom = 0.70, camScale = 1.15, z = -0.18, rotation = 0.15 },
        text = "Leech. Whenever an opposing denizen dies, its controller takes 2 damage."
    },

    -- Stratholme: Balnazzar
    ["BOSS26"] = {
        id = "BOSS26", name = "Balnazzar", cost = "{4}{B}{U}", cmc = 6, color = "B", type = "Creature",
        power = 8, toughness = 9, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 10691,
        zone = "Stratholme", creatureType = "Demon", npcId = 10813,
        modelCam = { zoom = 0.55, camScale = 1.30, z = -0.20, rotation = 0.15 },
        text = "Arrival: Gain control of the enemy denizen with the highest power of 4 or less."
    },

    -- The Hall of Thanes: Durgen Dirgehammer
    ["BOSS27"] = {
        id = "BOSS27", name = "Durgen Dirgehammer", cost = "{2}{R}{B}", cmc = 4, color = "R", type = "Creature",
        power = 5, toughness = 5, vigilance = true, firstStrike = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 142837,
        zone = "The Hall of Thanes", creatureType = "Humanoid", faction = "Dark Iron", npcId = 261319,
        anthem = { tag = "faction", value = "Dark Iron", p = 1, t = 1 },
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.10, rotation = 0.15 },
        text = "Ambush. Vigilant. Other Dark Iron you control get +1/+1."
    },

    -- Ruins of Lordaeron: Rath'mael
    ["BOSS28"] = {
        id = "BOSS28", name = "Rath'mael", cost = "{3}{B}{R}", cmc = 5, color = "B", type = "Creature",
        power = 6, toughness = 6, lifelink = true, deathtouch = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 144175,
        zone = "Ruins of Lordaeron", creatureType = "Undead", npcId = 250657,
        anthem = { tag = "type", value = "Undead", p = 1 },
        modelCam = { zoom = 0.80, camScale = 1.0, z = -0.10, rotation = 0.15 },
        text = "Execute. Leech. Other Undead you control get +1/+0."
    },

    -- Excavation Site: Relic Guardian
    ["BOSS29"] = {
        id = "BOSS29", name = "Relic Guardian", cost = "{4}{G}{W}", cmc = 6, color = "G", type = "Creature",
        power = 8, toughness = 9, trample = true, vigilance = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 144224,
        zone = "Excavation Site", creatureType = "Elemental", npcId = 260326,
        modelCam = { zoom = 0.55, camScale = 1.30, z = -0.20, rotation = 0.15 },
        text = "Cleave. Vigilant."
    },

    -- City of Dalaran: Shade of the Archmage
    ["BOSS30"] = {
        id = "BOSS30", name = "Shade of the Archmage", cost = "{4}{U}{U}", cmc = 6, color = "U", type = "Creature",
        power = 6, toughness = 7, blink = true, flying = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 130061,
        zone = "City of Dalaran", creatureType = "Elemental", npcId = 246020,
        etb = { ops = { { op = "tap", to = "enemy_creatures" } } },
        modelCam = { zoom = 0.55, camScale = 1.30, z = -0.20, rotation = 0.15 },
        text = "Airborne. Blink. Arrival: Exhaust each enemy denizen."
    },

    -- The Drowned City: Min'loth the Serpent
    ["BOSS31"] = {
        id = "BOSS31", name = "Min'loth the Serpent", cost = "{3}{U}{U}", cmc = 5, color = "U", type = "Creature",
        power = 6, toughness = 7, trample = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 142286,
        zone = "The Drowned City", creatureType = "Humanoid", faction = "Naga", npcId = 260243,
        anthem = { tag = "faction", value = "Naga", p = 1, t = 1 },
        modelCam = { zoom = 0.60, camScale = 1.20, z = -0.15, rotation = 0.15 },
        text = "Cleave. Other Naga you control get +1/+1."
    },

    -- Alcaz Prison: Blazeroar
    ["BOSS32"] = {
        id = "BOSS32", name = "Blazeroar", cost = "{4}{R}{R}", cmc = 6, color = "R", type = "Creature",
        power = 7, toughness = 6, flying = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 6374,
        zone = "Alcaz Prison", creatureType = "Dragonkin", npcId = 255702,
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 2 } } },
        modelCam = { zoom = 0.45, camScale = 1.40, z = -0.15, rotation = 0.15 },
        text = "Airborne. Arrival: Deal 2 damage to each enemy denizen."
    },

    -- Krol'dok Stronghold: Overlord Mugg
    ["BOSS33"] = {
        id = "BOSS33", name = "Overlord Mugg", cost = "{4}{R}{R}", cmc = 6, color = "R", type = "Creature",
        power = 7, toughness = 8, trample = true, bulwark = 2, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 141218,
        zone = "Krol'dok Stronghold", creatureType = "Humanoid", faction = "Ogre", moreFactions = { "Twilight's Hammer" }, npcId = 258968,
        anthem = { tag = "faction", value = "Ogre", p = 1, t = 1 },
        modelCam = { zoom = 0.60, camScale = 1.20, z = -0.18, rotation = 0.15 },
        text = "Cleave. Shield Wall 2. Other Ogres you control get +1/+1."
    },

    -- Blackmaw Hold: Varrox Bleakhoof
    ["BOSS34"] = {
        id = "BOSS34", name = "Varrox Bleakhoof", cost = "{4}{B}{R}", cmc = 6, color = "B", type = "Creature",
        power = 7, toughness = 7, firstStrike = true, lifelink = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 130447,
        zone = "Blackmaw Hold", creatureType = "Demon", faction = "Satyr", npcId = 247234,
        anthem = { tag = "faction", value = "Satyr", p = 1, t = 1 },
        modelCam = { zoom = 0.70, camScale = 1.10, z = -0.15, rotation = 0.15 },
        text = "Ambush. Leech. Other Satyrs you control get +1/+1."
    },

    -- Shaper's Terrace: Nanaya
    ["BOSS35"] = {
        id = "BOSS35", name = "Nanaya", cost = "{4}{G}{G}", cmc = 6, color = "G", type = "Creature",
        power = 8, toughness = 9, trample = true, vigilance = true, isMob = true, isBoss = true, packDrop = "dungeon", displayId = 143832,
        zone = "Shaper's Terrace", creatureType = "Giant", npcId = 261809,
        anthem = { tag = "type", value = "Beast", p = 1, t = 1 },
        modelCam = { zoom = 0.40, camScale = 1.40, z = -0.22, rotation = 0.15 },
        text = "Cleave. Vigilant. Beasts you control get +1/+1."
    },

    -- Onyxia's Lair: Onyxia (npc 10184), the first raid boss, in five cards: one of each
    -- colour. One copy of each at most, and only from her own packs (Systems\Packs.lua P.TYPES
    -- chase), so she can be stronger than anything else. uniqueGroup: the five are one Unique
    -- denizen, so a side has only one Onyxia on the battlefield (E:FindUniqueCopy).
    -- BOSS36 carries her npc id (kills, tooltips, the raid encounter's Onyxia); the others
    -- don't, so a kill always finds the same card.
    ["BOSS36"] = {
        id = "BOSS36", name = "Onyxia", cost = "{6}{B}{B}", cmc = 8, color = "B", type = "Creature",
        power = 10, toughness = 10, flying = true, hexproof = true, unique = true, uniqueGroup = "ONYXIA", isMob = true, isBoss = true,
        packDrop = "onyxia", packCount = 8, packOnly = true, maxCopies = 1, displayId = 8570,
        zone = "Onyxia's Lair", creatureType = "Dragonkin", npcId = 10184,
        etb = { ops = { { op = "destroy", to = "strongest_enemy" } } },
        onAttack = { ops = { { op = "token", id = "TOK19", n = 2 } } },
        modelCam = { zoom = 0.45, camScale = 1.10, z = -0.08, rotation = -0.20 },
        text = "Unique. Airborne. Anti-Magic. Arrival: Destroy the enemy denizen with the most power. Aggro: Spawn: 2 Onyxian Whelp Adds (1/1, Airborne)."
    },

    -- Red: her Deep Breath
    ["BOSS37"] = {
        id = "BOSS37", name = "Onyxia", cost = "{6}{R}{R}", cmc = 8, color = "R", type = "Creature",
        power = 10, toughness = 10, flying = true, haste = true, unique = true, uniqueGroup = "ONYXIA", isMob = true, isBoss = true,
        packDrop = "onyxia", packOnly = true, maxCopies = 1, displayId = 8570,
        zone = "Onyxia's Lair", creatureType = "Dragonkin",
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 5 } } },
        modelCam = { zoom = 0.45, camScale = 1.10, z = -0.08, rotation = -0.20 },
        text = "Unique. Airborne. Charge. Arrival: Deal 5 damage to each enemy denizen."
    },

    -- White: Lady Katrana Prestor's court
    ["BOSS38"] = {
        id = "BOSS38", name = "Onyxia", cost = "{6}{W}{W}", cmc = 8, color = "W", type = "Creature",
        power = 9, toughness = 11, flying = true, vigilance = true, lifelink = true, unique = true, uniqueGroup = "ONYXIA", isMob = true, isBoss = true,
        packDrop = "onyxia", packOnly = true, maxCopies = 1, displayId = 8570,
        zone = "Onyxia's Lair", creatureType = "Dragonkin",
        etb = { ops = { { op = "tap", to = "enemy_creatures" }, { op = "heal", to = "self_player", n = 5 } } },
        modelCam = { zoom = 0.45, camScale = 1.10, z = -0.08, rotation = -0.20 },
        text = "Unique. Airborne. Vigilant. Leech. Arrival: Exhaust each enemy denizen. You gain 5 life."
    },

    -- Blue: the schemer
    ["BOSS39"] = {
        id = "BOSS39", name = "Onyxia", cost = "{6}{U}{U}", cmc = 8, color = "U", type = "Creature",
        power = 9, toughness = 10, flying = true, hexproof = true, unique = true, uniqueGroup = "ONYXIA", isMob = true, isBoss = true,
        packDrop = "onyxia", packOnly = true, maxCopies = 1, displayId = 8570,
        zone = "Onyxia's Lair", creatureType = "Dragonkin",
        etb = { ops = { { op = "freeze", to = "enemy_creatures" }, { op = "draw", n = 2 } } },
        modelCam = { zoom = 0.45, camScale = 1.10, z = -0.08, rotation = -0.20 },
        text = "Unique. Airborne. Anti-Magic. Arrival: Freeze each enemy denizen. Draw 2."
    },

    -- Green: the broodmother
    ["BOSS40"] = {
        id = "BOSS40", name = "Onyxia", cost = "{6}{G}{G}", cmc = 8, color = "G", type = "Creature",
        power = 12, toughness = 12, flying = true, trample = true, bulwark = 2, unique = true, uniqueGroup = "ONYXIA", isMob = true, isBoss = true,
        packDrop = "onyxia", packOnly = true, maxCopies = 1, displayId = 8570,
        zone = "Onyxia's Lair", creatureType = "Dragonkin",
        anthem = { tag = "type", value = "Dragonkin", p = 2, t = 2 },
        modelCam = { zoom = 0.45, camScale = 1.10, z = -0.08, rotation = -0.20 },
        text = "Unique. Airborne. Cleave. Shield Wall 2. Other Dragonkin you control get +2/+2."
    },

    -- Rainbow: all five in one. Never dropped or found in a pack (packOnly keeps it out of
    -- kills and pools); collectSet gives it the moment all five colours are owned
    -- (Systems\Packs.lua COMPLETED SETS). rainbow: its foil glow runs through all five colours
    -- and its frame is Textures\Cards\card_frame_rainbow*.png (UI\Board.lua), the black one
    -- until that's there. Same uniqueGroup: still one Onyxia on the battlefield.
    ["BOSS41"] = {
        id = "BOSS41", name = "Onyxia", cost = "{1}{B}{R}{W}{U}{G}", cmc = 6, color = "B", type = "Creature",
        power = 12, toughness = 12, flying = true, haste = true, vigilance = true, lifelink = true, hexproof = true,
        unique = true, uniqueGroup = "ONYXIA", isMob = true, isBoss = true,
        packOnly = true, maxCopies = 1, displayId = 8570, alwaysFoil = true, rainbow = true,
        collectSet = { "BOSS36", "BOSS37", "BOSS38", "BOSS39", "BOSS40" },
        zone = "Onyxia's Lair", creatureType = "Dragonkin",
        etb = { ops = {
            { op = "destroy", to = "strongest_enemy" },
            { op = "damage", to = "enemy_creatures", n = 3 },
            { op = "draw", n = 2 },
        } },
        onAttack = { ops = { { op = "token", id = "TOK19", n = 2 } } },
        modelCam = { zoom = 0.45, camScale = 1.10, z = -0.08, rotation = -0.20 },
        text = "Unique. Airborne. Charge. Vigilant. Leech. Anti-Magic. Arrival: Destroy the enemy denizen with the most power, then deal 3 damage to each enemy denizen. Draw 2. Aggro: Spawn: 2 Onyxian Whelp Adds (1/1, Airborne)."
    },

    -- The Barrow Deeps: Sonya Darkhallow, its final boss and its pack's chase card
    -- (Systems\Packs.lua P.TYPES). One copy, only from Barrow Deeps packs. raidFinal: her kill
    -- always gives a pack (Packs.lua RAID KILLS). 278397 is a second Sonya with the same model.
    ["BOSS42"] = {
        id = "BOSS42", name = "Sonya Darkhallow", cost = "{5}{B}{B}", cmc = 7, color = "B", type = "Creature",
        power = 7, toughness = 6, haste = true, firstStrike = true, unblockable = true, unique = true,
        isMob = true, isBoss = true, packOnly = true, raidFinal = true, maxCopies = 1, displayId = 142071,
        zone = "The Barrow Deeps", creatureType = "Humanoid", npcId = 259912, npcIds = { 278397 },
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 2 } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Unique. Charge. Ambush. Stealth. Arrival: Deal 2 damage to each enemy denizen."
    },

    -- Hyjal Summit: the Wild King's four forms, its pack's chase cards. One copy of each, only
    -- from Hyjal Summit packs; uniqueGroup: one Wild King on the battlefield. Owning all four
    -- gives Valdrus Blackthorne himself (BOSS47). Forms matched to npc ids by Wowhead's model
    -- pictures (2026-12-14).
    ["BOSS43"] = {   -- Dread Raven Form: Dreadful Screech
        id = "BOSS43", name = "The Wild King", cost = "{5}{B}{B}", cmc = 7, color = "B", type = "Creature",
        power = 7, toughness = 6, flying = true, unique = true, uniqueGroup = "WILDKING",
        isMob = true, isBoss = true, packOnly = true, raidFinal = true, maxCopies = 1, displayId = 139553,
        zone = "Hyjal Summit", creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 256409,
        etb = { ops = { { op = "tap", to = "enemy_creatures" } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Unique. Airborne. Arrival: Exhaust each enemy denizen."
    },
    ["BOSS44"] = {   -- Spider Form
        id = "BOSS44", name = "The Wild King", cost = "{5}{G}{G}", cmc = 7, color = "G", type = "Creature",
        power = 6, toughness = 8, reach = true, deathtouch = true, unique = true, uniqueGroup = "WILDKING",
        isMob = true, isBoss = true, packOnly = true, raidFinal = true, maxCopies = 1, displayId = 139559,
        zone = "Hyjal Summit", creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 256411,
        etb = { ops = { { op = "freeze", to = "strongest_enemy" } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Unique. Ranged. Execute. Arrival: Freeze the enemy denizen with the highest power."
    },
    ["BOSS45"] = {   -- Thunder Lizard Form: Chain Lightning
        id = "BOSS45", name = "The Wild King", cost = "{5}{U}{U}", cmc = 7, color = "U", type = "Creature",
        power = 7, toughness = 7, trample = true, unique = true, uniqueGroup = "WILDKING",
        isMob = true, isBoss = true, packOnly = true, raidFinal = true, maxCopies = 1, displayId = 139561,
        zone = "Hyjal Summit", creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 256412,
        etb = { ops = { { op = "damage", to = "enemy_creatures", n = 2 }, { op = "damage", to = "enemy_player", n = 2 } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Unique. Cleave. Arrival: Deal 2 damage to each enemy denizen and to the opponent."
    },
    ["BOSS46"] = {   -- Wild Form: the Wild Gods in one
        id = "BOSS46", name = "The Wild King", cost = "{5}{R}{R}", cmc = 7, color = "R", type = "Creature",
        power = 8, toughness = 7, haste = true, trample = true, enrage = true, unique = true, uniqueGroup = "WILDKING",
        isMob = true, isBoss = true, packOnly = true, raidFinal = true, maxCopies = 1, displayId = 139660,
        zone = "Hyjal Summit", creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 256466,
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Unique. Charge. Cleave. Enrage."
    },

    -- Valdrus Blackthorne, the Wild King himself: given the moment all four forms are owned
    -- (collectSet, Systems\Packs.lua COMPLETED SETS), never found in a pack or from a kill.
    -- Carries the npc id of the one fought (kill credit and loot), so his kill gives its pack.
    ["BOSS47"] = {
        id = "BOSS47", name = "Valdrus Blackthorne", cost = "{1}{B}{G}{U}{R}{W}", cmc = 6, color = "G", type = "Creature",
        power = 11, toughness = 11, flying = true, reach = true, haste = true, trample = true, deathtouch = true,
        unique = true, uniqueGroup = "WILDKING", isMob = true, isBoss = true, packOnly = true, raidFinal = true,
        maxCopies = 1, displayId = 136172, alwaysFoil = true, rainbow = true,   -- (all five colours: the rainbow frame, as BOSS41)
        collectSet = { "BOSS43", "BOSS44", "BOSS45", "BOSS46" },
        setPreviewMsg = "packs.setPreviewWildKing", setCompleteMsg = "packs.setCompleteWildKing",
        zone = "Hyjal Summit", creatureType = "Humanoid", faction = "Blackthorne Pact", npcId = 250079,
        etb = { ops = { { op = "tap", to = "enemy_creatures" }, { op = "damage", to = "enemy_creatures", n = 3 } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Unique. Airborne. Ranged. Charge. Cleave. Execute. Arrival: Exhaust each enemy denizen, then deal 3 damage to each enemy denizen."
    },
})
