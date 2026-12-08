--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- RAID: ONYXIA'S LAIR
-- Onyxia herself is BOSS36-BOSS40, one of each colour (Cards\Bosses.lua), and comes only from
-- her booster packs. Her whelps
-- are Adds (TOK19, Cards\Tokens.lua): the fight spawns far too many for them to drop cards.
-- =========================================================================
TTS:AddCards({
    -- displayId: the black dragonspawn model the client's cache gives Onyxia's Elite Guard
    -- (12739); the Warder's own isn't in any source yet
    ["ONY01"] = {
        id = "ONY01", name = "Onyxian Warder", cost = "{3}{R}", cmc = 4, color = "R", type = "Creature",
        power = 4, toughness = 5, trample = true, sunder = 1, isMob = true, isBoss = true, displayId = 2554,
        zone = "Onyxia's Lair", creatureType = "Dragonkin", npcId = 12129,
        modelCam = { zoom = 0.80, camScale = 0.95, z = -0.12, rotation = 0.15 },
        text = "Cleave. Sunder 1."
    },

    -- The raid encounter's reward: he unmasked Lady Katrana Prestor in Stormwind Keep
    ["ONY02"] = {
        id = "ONY02", name = "Marshal Reginald Windsor", cost = "{4}{W}{W}", cmc = 6, color = "W", type = "Creature",
        power = 5, toughness = 6, vigilance = true, isReward = true, displayId = 9052,
        zone = "Onyxia's Lair", creatureType = "Humanoid", npcEntry = 9682,
        etb = { ops = { { op = "damage", to = "strongest_enemy", n = 5 } } },
        modelCam = { zoom = 0.80, camScale = 1.00, z = -0.10, rotation = 0.15 },
        text = "Vigilant. Arrival: Deal 5 damage to the enemy denizen with the highest power."
    },
})
