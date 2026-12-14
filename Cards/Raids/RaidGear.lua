--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- RAID GEAR
-- Gear Cards made from the raids' own loot: Onyxia's Lair, The Barrow Deeps and Hyjal Summit.
-- Colourless, generic cost, equipped like the zones' Gear (Cards\Gear.lua), but stronger,
-- and found only in their raid's booster packs: a pack has a P.RAID_GEAR_CHANCE chance that
-- one of its random cards is one of its raid's Gear instead (Systems\Packs.lua RAID GEAR).
-- raidGear: counted with the Gear Cards in the collection score. isBoss: copies are kept with
-- the kill counts (TTS_KilledBosses), as for every pack card (Packs.lua P:Grant).
-- art: the item's own icon, by file data id; wear = itemId, wearSlot: what a humanoid
-- denizen's model puts on while it's equipped (UI\Board.lua DressGear). Item and icon ids
-- from forever.warcraftdb.com (2026-12-14).
-- =========================================================================
local function RaidGear(id, name, cmc, zone, icon, p, t, kw, text, extraOps, wearSlot, item)
    local ops = { { op = "buff", to = "target", p = p, t = t, kw = kw, perm = true } }
    for _, op in ipairs(extraOps or {}) do
        -- (a numbered keyword, Thorns or Sunder, rides on the buff itself)
        if op.kwN then ops[1].kwN = op.kwN else table.insert(ops, op) end
    end
    return {
        id = id, name = name, cost = "{" .. cmc .. "}", cmc = cmc, color = "C", type = "Sorcery", subType = "Gear",
        zone = zone, packOnly = true, raidGear = true, isBoss = true,
        text = text,
        art = icon,
        wear = item, wearSlot = item and (wearSlot or "weapon") or nil,
        effect = { target = "friendly_creature", ops = ops },
    }
end

local ONY, BRW, HYS = "Onyxia's Lair", "The Barrow Deeps", "Hyjal Summit"
local SHIELDED = { op = "shielded", to = "target" }
local DRAW = { op = "draw", n = 1 }

TTS:AddCards({
    -- ONYXIA'S LAIR
    ["ONY03"] = RaidGear("ONY03", "Deathbringer", 5, ONY, 132400, 4, 2, { "lifelink" },
        "Equip: +4/+2 and Leech. Deal 2 damage to the enemy denizen with the highest power.",
        { { op = "damage", to = "strongest_enemy", n = 2 } }, "weapon", 17068),
    ["ONY04"] = RaidGear("ONY04", "Vis'kag the Bloodletter", 5, ONY, 135316, 3, 2, { "firstStrike", "lifelink" },
        "Equip: +3/+2, Ambush and Leech.", nil, "weapon", 17075),
    ["ONY05"] = RaidGear("ONY05", "Ancient Cornerstone Grimoire", 4, ONY, 133739, 0, 4, nil,
        "Equip: +0/+4 and Absorb. Draw a card.", { SHIELDED, DRAW }),
    ["ONY06"] = RaidGear("ONY06", "Sapphiron Drape", 3, ONY, 133768, 1, 2, { "hexproof" },
        "Equip: +1/+2 and Anti-Magic."),
    ["ONY07"] = RaidGear("ONY07", "Ring of Binding", 3, ONY, 133355, 0, 3, { "bulwark" },
        "Equip: +0/+3 and Shield Wall 2."),
    ["ONY08"] = RaidGear("ONY08", "Shard of the Scale", 4, ONY, 134317, 2, 2, { "flying" },
        "Equip: +2/+2 and Airborne."),

    -- THE BARROW DEEPS
    ["BRW37"] = RaidGear("BRW37", "Hexcalibur", 7, BRW, 7816780, 5, 3, { "trample", "deathtouch" },
        "Equip: +5/+3, Cleave and Execute.", nil, "weapon", 278661),
    ["BRW38"] = RaidGear("BRW38", "Chillhowl's Dominion", 5, BRW, 132966, 1, 5, { "bulwark" },
        "Equip: +1/+5 and Shield Wall 2. Freeze the enemy denizen with the highest power.",
        { { op = "freeze", to = "strongest_enemy" } }),
    ["BRW39"] = RaidGear("BRW39", "Strataspike", 6, BRW, 7816731, 4, 3, { "reach" },
        "Equip: +4/+3, Ranged and Sunder 1.", { { kwN = { sunder = 1 } } }, "weapon", 278614),
    ["BRW40"] = RaidGear("BRW40", "The Tangleclaw", 4, BRW, 134296, 3, 1, { "haste", "firstStrike" },
        "Equip: +3/+1, Charge and Ambush.", nil, "weapon", 278668),
    ["BRW41"] = RaidGear("BRW41", "Crown of the Blackmaw", 4, BRW, 133122, 1, 4, { "vigilance" },
        "Equip: +1/+4, Vigilant and Absorb.", { SHIELDED }, "head", 278960),
    ["BRW42"] = RaidGear("BRW42", "The Hanging Thread", 3, BRW, 136113, 2, 0, { "deathtouch" },
        "Equip: +2/+0 and Execute."),

    -- HYJAL SUMMIT
    ["HYS37"] = RaidGear("HYS37", "Dreampiercer", 6, HYS, 5199689, 4, 3, { "trample", "reach" },
        "Equip: +4/+3, Cleave and Ranged.", nil, "weapon", 278202),
    ["HYS38"] = RaidGear("HYS38", "Eskhandar's Left Claw", 4, HYS, 134297, 3, 1, { "haste", "enrage" },
        "Equip: +3/+1, Charge and Enrage.", nil, "weapon", 18202),
    ["HYS39"] = RaidGear("HYS39", "Wyr'raendor, the Rotcleaver", 7, HYS, 7957675, 6, 2, { "trample" },
        "Equip: +6/+2, Cleave and Sunder 1.", { { kwN = { sunder = 1 } } }, "weapon", 278217),
    ["HYS40"] = RaidGear("HYS40", "Featherstorm Longbow", 5, HYS, 7957680, 3, 2, { "reach" },
        "Equip: +3/+2 and Ranged. Deal 1 damage to each enemy denizen.",
        { { op = "damage", to = "enemy_creatures", n = 1 } }, "weapon", 278219),
    ["HYS41"] = RaidGear("HYS41", "Soulrip Staff", 5, HYS, 7957678, 2, 3, { "lifelink", "hexproof" },
        "Equip: +2/+3, Leech and Anti-Magic.", nil, "weapon", 278229),
    ["HYS42"] = RaidGear("HYS42", "Eventide Blade", 5, HYS, 7957676, 3, 3, { "vigilance", "firstStrike" },
        "Equip: +3/+3, Vigilant and Ambush.", nil, "weapon", 278221),
    ["HYS43"] = RaidGear("HYS43", "Despair's End", 3, HYS, 136017, 1, 2, nil,
        "Equip: +1/+2 and Thorns 2.", { { kwN = { fireShield = 2 } } }),
    ["HYS44"] = RaidGear("HYS44", "Gharalis' Nightmare", 4, HYS, 136155, 2, 2, { "unblockable" },
        "Equip: +2/+2 and Stealth."),
})
