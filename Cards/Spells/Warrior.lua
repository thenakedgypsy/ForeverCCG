--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- CLASS SPELLS (10 per playable class)
-- Resolved generically by TTS.Engine:ResolveSpell (see CardLogic.lua).
-- effect.target: enemy_creature | friendly_creature | creature | enemy_any | friendly_any | any | enemy_player | player | nil (no target)
-- =========================================================================
TTS:AddCards({
    -- WARRIOR
    ["WAR01"] = {
        id = "WAR01", name = "Heroic Strike", cost = "{R}", cmc = 1, color = "R", type = "Sorcery", class = "Warrior",
        text = "Target denizen you control permanently gets +2/+1.",
        art = "Interface\\Icons\\Ability_Rogue_Ambush",
        effect = { target = "friendly_creature", ops = { { op = "buff", to = "target", p = 2, t = 1, perm = true } } }
    },
    ["WAR02"] = {
        id = "WAR02", name = "Charge", cost = "{R}", cmc = 1, color = "R", type = "Sorcery", class = "Warrior",
        text = "Target denizen you control permanently gets +2/+0 and gains Charge.",
        art = "Interface\\Icons\\Ability_Warrior_Charge",
        effect = { target = "friendly_creature", ops = { { op = "buff", to = "target", p = 2, kw = { "haste" }, perm = true } } }
    },
    ["WAR03"] = {
        id = "WAR03", name = "Rend", cost = "{1}{R}", cmc = 2, color = "R", type = "Sorcery", class = "Warrior",
        text = "Deal 3 damage to target denizen (yours too), then DoT 1 for 3 turns.",
        art = "Interface\\Icons\\Ability_Gouge",
        effect = { target = "creature", ops = { { op = "damage", to = "target", n = 3 }, { op = "dot", to = "target", n = 1, turns = 3 } } }
    },
    ["WAR04"] = {
        id = "WAR04", name = "Bloodrage", cost = "{R}", cmc = 1, color = "R", type = "Sorcery", class = "Warrior",
        text = "You take 2 damage. Add {R}{R}{R} to your mana pool.",
        art = "Interface\\Icons\\Ability_Racial_BloodRage",
        effect = { ops = { { op = "damage", to = "self_player", n = 2 }, { op = "mana", n = 3, color = "R" } } }
    },
    ["WAR05"] = {
        id = "WAR05", name = "Thunder Clap", cost = "{1}{R}", cmc = 2, color = "R", type = "Sorcery", class = "Warrior",
        text = "Deal 1 damage to each enemy denizen and Exhaust them.",
        art = "Interface\\Icons\\Spell_Nature_ThunderClap",
        effect = { ops = { { op = "damage", to = "enemy_creatures", n = 1 }, { op = "tap", to = "enemy_creatures" } } }
    },
    ["WAR06"] = {
        id = "WAR06", name = "Overpower", cost = "{1}{R}", cmc = 2, color = "R", type = "Sorcery", class = "Warrior",
        text = "Target denizen you control permanently gets +2/+2 and gains Ambush.",
        art = "Interface\\Icons\\Ability_MeleeDamage",
        effect = { target = "friendly_creature", ops = { { op = "buff", to = "target", p = 2, t = 2, kw = { "firstStrike" }, perm = true } } }
    },
    ["WAR07"] = {
        id = "WAR07", name = "Execute", cost = "{2}{R}{R}", cmc = 4, color = "R", type = "Sorcery", class = "Warrior",
        text = "Destroy target enemy denizen if it has been dealt damage this turn. Otherwise, it permanently gets -0/-1.",
        art = "Interface\\Icons\\INV_Sword_48",
        effect = { target = "enemy_creature", ops = { { op = "destroy", to = "target", damaged = true,
            orElse = { op = "buff", to = "target", p = 0, t = -1, perm = true } } } }
    },
    ["WAR08"] = {
        id = "WAR08", name = "Shield Wall", cost = "{1}{W}", cmc = 2, color = "W", type = "Sorcery", class = "Warrior",
        text = "Prevent the next 6 damage to you. Draw 1.",
        art = "Interface\\Icons\\Ability_Warrior_ShieldWall",
        effect = { ops = { { op = "shield", to = "self_player", n = 6 }, { op = "draw", n = 1 } } }
    },
    ["WAR09"] = {
        id = "WAR09", name = "Mortal Strike", cost = "{2}{R}", cmc = 3, color = "R", type = "Sorcery", class = "Warrior",
        text = "Deal 4 damage to target enemy denizen or the opponent.",
        art = "Interface\\Icons\\Ability_Warrior_SavageBlow",
        effect = { target = "enemy_any", ops = { { op = "damage", to = "target", n = 4 } } }
    },
    ["WAR10"] = {
        id = "WAR10", name = "Whirlwind", cost = "{2}{R}{R}", cmc = 4, color = "R", type = "Sorcery", class = "Warrior",
        text = "Deal 3 damage to each enemy denizen.",
        art = "Interface\\Icons\\Ability_Whirlwind",
        effect = { ops = { { op = "damage", to = "enemy_creatures", n = 3 } } }
    },
    -- Level 55 and 60 (tiers 11 and 12): removal and a board wipe
    ["WAR11"] = {
        id = "WAR11", name = "Slam", cost = "{3}{R}", cmc = 4, color = "R", type = "Sorcery", class = "Warrior",
        text = "Deal 5 damage to target denizen.",
        art = "Interface\\Icons\\Ability_Warrior_DecisiveStrike",
        effect = { target = "creature", ops = { { op = "damage", to = "target", n = 5 } } }
    },
    ["WAR12"] = {
        id = "WAR12", name = "Sweeping Strikes", cost = "{3}{R}{R}", cmc = 5, color = "R", type = "Sorcery", class = "Warrior",
        text = "Deal 3 damage to each denizen.",
        art = "Interface\\Icons\\Ability_Rogue_SliceDice",
        effect = { ops = { { op = "damage", to = "all_creatures", n = 3 } } }
    },
    ["WAR13"] = {
        id = "WAR13", name = "Retaliation", cost = "{2}{R}", cmc = 3, color = "R", type = "Trap", class = "Warrior",
        text = "When your opponent attacks and you have a denizen, each denizen you control gains Thorns 2 until end of turn.",
        art = "Interface\\Icons\\Ability_Warrior_Challange",
        trap = { on = "attack", needsDenizen = true },
        effect = { ops = { { op = "buff", to = "friendly_creatures", kwN = { fireShield = 2 } } } }
    },
})
