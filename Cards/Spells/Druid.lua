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
    -- DRUID
    ["DRU01"] = {
        id = "DRU01", name = "Wrath", cost = "{1}{G}", cmc = 2, color = "G", type = "Sorcery", class = "Druid",
        text = "Deal 2 damage to target enemy denizen or the opponent. Raze the opponent's Settlement.",
        art = "Interface\\Icons\\Spell_Nature_AbolishMagic",
        effect = { target = "enemy_any", ops = { { op = "damage", to = "target", n = 2 }, { op = "raze" } } }
    },
    ["DRU02"] = {
        id = "DRU02", name = "Moonfire", cost = "{U}", cmc = 1, color = "U", type = "Sorcery", class = "Druid",
        text = "Deal 2 damage to target enemy denizen or the opponent, then DoT 1 for 2 turns.",
        art = "Interface\\Icons\\Spell_Nature_StarFall",
        effect = { target = "enemy_any", ops = { { op = "damage", to = "target", n = 2 }, { op = "dot", to = "target", n = 1, turns = 2 } } }
    },
    ["DRU03"] = {
        id = "DRU03", name = "Healing Touch", cost = "{2}{G}", cmc = 3, color = "G", type = "Sorcery", class = "Druid",
        text = "You regain 8 health, or target denizen you control permanently gets +0/+3. Draw 1.",
        art = "Interface\\Icons\\Spell_Nature_HealingTouch",
        effect = { target = "friendly_any", ops = { { op = "heal", to = "target", n = 8, t = 3 }, { op = "draw", n = 1 } } }
    },
    ["DRU04"] = {
        id = "DRU04", name = "Rejuvenation", cost = "{G}", cmc = 1, color = "G", type = "Sorcery", class = "Druid",
        text = "You or target denizen you control: HoT 2 for 3 turns. Draw 1.",
        art = "Interface\\Icons\\Spell_Nature_Rejuvenation",
        effect = { target = "friendly_any", ops = { { op = "hot", to = "target", n = 2, turns = 3 }, { op = "draw", n = 1 } } }
    },
    ["DRU05"] = {
        id = "DRU05", name = "Regrowth", cost = "{1}{G}", cmc = 2, color = "G", type = "Sorcery", class = "Druid",
        text = "You regain 3 health, or target denizen you control permanently gets +0/+1. Then HoT 1 for 3 turns. Draw 1.",
        art = "Interface\\Icons\\Spell_Nature_ResistNature",
        effect = { target = "friendly_any", ops = { { op = "heal", to = "target", n = 3, t = 1 }, { op = "hot", to = "target", n = 1, turns = 3 }, { op = "draw", n = 1 } } }
    },
    ["DRU06"] = {
        id = "DRU06", name = "Mark of the Wild", cost = "{1}{G}", cmc = 2, color = "G", type = "Sorcery", class = "Druid",
        text = "Target denizen you control permanently gets +2/+2.",
        art = "Interface\\Icons\\Spell_Nature_Regeneration",
        effect = { target = "friendly_creature", ops = { { op = "buff", to = "target", p = 2, t = 2, perm = true } } }
    },
    ["DRU07"] = {
        id = "DRU07", name = "Entangling Roots", cost = "{1}{G}", cmc = 2, color = "G", type = "Sorcery", class = "Druid",
        text = "Freeze target enemy denizen.",
        art = "Interface\\Icons\\Spell_Nature_StrangleVines",
        effect = { target = "enemy_creature", ops = { { op = "freeze", to = "target" } } }
    },
    ["DRU08"] = {
        id = "DRU08", name = "Thorns", cost = "{G}", cmc = 1, color = "G", type = "Sorcery", class = "Druid",
        text = "Target denizen you control permanently gets +0/+1 and gains Thorns 2.",
        art = "Interface\\Icons\\Spell_Nature_Thorns",
        effect = { target = "friendly_creature", ops = { { op = "buff", to = "target", t = 1, kwN = { fireShield = 2 }, perm = true } } }
    },
    ["DRU09"] = {
        id = "DRU09", name = "Innervate", cost = "{G}", cmc = 1, color = "G", type = "Sorcery", class = "Druid",
        text = "Add {G}{G}{G} to your mana pool.",
        art = "Interface\\Icons\\Spell_Nature_Lightning",
        effect = { ops = { { op = "mana", n = 3, color = "G" } } }
    },
    ["DRU10"] = {
        id = "DRU10", name = "Starfire", cost = "{3}{U}", cmc = 4, color = "U", type = "Sorcery", class = "Druid",
        text = "Deal 5 damage to target enemy denizen or the opponent.",
        art = "Interface\\Icons\\Spell_Nature_StarFall",
        effect = { target = "enemy_any", ops = { { op = "damage", to = "target", n = 5 } } }
    },
    -- Level 55 and 60 (tiers 11 and 12): removal and a one-sided wipe
    ["DRU11"] = {
        id = "DRU11", name = "Insect Swarm", cost = "{3}{G}", cmc = 4, color = "G", type = "Sorcery", class = "Druid",
        text = "Destroy target denizen with power 5 or more.",
        art = "Interface\\Icons\\Spell_Nature_InsectSwarm",
        effect = { target = "creature", ops = { { op = "destroy", to = "target", only = { minPower = 5 } } } }
    },
    ["DRU12"] = {
        id = "DRU12", name = "Hurricane", cost = "{4}{G}{G}", cmc = 6, color = "G", type = "Sorcery", class = "Druid",
        text = "Deal 3 damage to each enemy denizen, then destroy each enemy Airborne denizen.",
        art = "Interface\\Icons\\Spell_Nature_Cyclone",
        effect = { ops = { { op = "damage", to = "enemy_creatures", n = 3 },
            { op = "destroy", to = "enemy_creatures", only = { kw = "flying" } } } }
    },
    ["DRU13"] = {
        id = "DRU13", name = "Nature's Grasp", cost = "{1}{G}", cmc = 2, color = "G", type = "Trap", class = "Druid",
        text = "When your opponent attacks, Freeze each attacker.",
        art = "Interface\\Icons\\Spell_Nature_NaturesWrath",
        trap = { on = "attack" },
        effect = { ops = { { op = "freeze", to = "attackers" } } }
    },
})
