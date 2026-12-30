--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}

-- =========================================================================
-- CARD DATABASE
-- This is the only file that creates TTS.Cards. Every other file under Cards\
-- adds to it through TTS:AddCards (or `TTS.Cards["ID"] = { ... }`); never
-- reassign the table, or cards from files loaded earlier are lost.
-- =========================================================================
TTS.Cards = {
    -- =========================================================================
    -- PRAYERS (LANDS)
    -- =========================================================================
    ["W01"] = {
        id = "W01", name = "Prayer of Light", cost = "", cmc = 0, color = "W", type = "Land",
        text = "{T}: Add {W}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Symbols\\W.png"
    },
    ["U01"] = {
        id = "U01", name = "Prayer of Arcane", cost = "", cmc = 0, color = "U", type = "Land",
        text = "{T}: Add {U}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Symbols\\U.png"
    },
    ["B01"] = {
        id = "B01", name = "Prayer of Shadow", cost = "", cmc = 0, color = "B", type = "Land",
        text = "{T}: Add {B}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Symbols\\B.png"
    },
    ["R01"] = {
        id = "R01", name = "Prayer of Fire", cost = "", cmc = 0, color = "R", type = "Land",
        text = "{T}: Add {R}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Symbols\\R.png"
    },
    ["G01"] = {
        id = "G01", name = "Prayer of Nature", cost = "", cmc = 0, color = "G", type = "Land",
        text = "{T}: Add {G}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Symbols\\G.png"
    },

    -- =========================================================================
    -- NON-BASIC PRAYERS
    -- nameHorde = the name Horde players see; colors = the colours it can make;
    -- entersTapped = arrives Exhausted;
    -- isGift = handed out by NPCs (giftNpcs = the npcId
    -- in each faction, Alliance / Horde / Neutral; they share one cooldown per card, see
    -- UI\NpcGossip.lua), one copy a day up to 4
    -- =========================================================================
    ["PRY01"] = {
        id = "PRY01", name = "Lakeshire Hearth", nameHorde = "Sun Rock Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "R" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 6727, Horde = 7731 },   -- Brianna, Lakeshire / Jayka, Sun Rock Retreat
        text = "{T}: Add {W} or {R}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_Y_R.png"
    },
    ["PRY02"] = {
        id = "PRY02", name = "Thelsamar Hearth", nameHorde = "Crossroads Hearth", cost = "", cmc = 0, color = "G", colors = { "G", "R" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 6734, Horde = 3934 },   -- Hearthstove, Thelsamar / Boorand Plainswind, Crossroads
        text = "{T}: Add {G} or {R}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_R_G.png"
    },
    ["PRY03"] = {
        id = "PRY03", name = "Auberdine Hearth", nameHorde = "Sepulcher Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "G" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 6737, Horde = 6739 },   -- Shaussiy, Auberdine / Bates, The Sepulcher
        text = "{T}: Add {U} or {G}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_U_G.png"
    },
    -- Levels 1-10
    ["PRY04"] = {
        id = "PRY04", name = "Dolanaar Hearth", nameHorde = "Bloodhoof Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "G" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 6736, Horde = 6747 },   -- Keldamyr, Dolanaar / Kauth, Bloodhoof Village
        text = "{T}: Add {W} or {G}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_Y_G.png"
    },
    ["PRY05"] = {
        id = "PRY05", name = "Kharanos Hearth", nameHorde = "Brill Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "B" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 1247, Horde = 5688 },   -- Belm, Kharanos / Renee, Brill
        text = "{T}: Add {U} or {B}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_U_P.png"
    },
    ["PRY06"] = {
        id = "PRY06", name = "Goldshire Hearth", nameHorde = "Razor Hill Hearth", cost = "", cmc = 0, color = "B", colors = { "B", "R" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 295, Horde = 6928 },   -- Farley, Goldshire / Grosk, Razor Hill
        text = "{T}: Add {B} or {R}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_P_R.png"
    },
    -- Levels 18-30
    ["PRY07"] = {
        id = "PRY07", name = "Southshore Hearth", nameHorde = "Tarren Mill Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "B" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 2352, Horde = 2388 },   -- Anderson, Southshore / Shay, Tarren Mill
        text = "{T}: Add {W} or {B}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_Y_P.png"
    },
    ["PRY08"] = {
        id = "PRY08", name = "Darkshire Hearth", nameHorde = "Splintertree Hearth", cost = "", cmc = 0, color = "B", colors = { "B", "G" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 6790, Horde = 12196 },   -- Trelayne, Darkshire / Kaylisk, Splintertree Post
        text = "{T}: Add {B} or {G}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_P_G.png"
    },
    -- Levels 35-50
    ["PRY09"] = {
        id = "PRY09", name = "Aerie Peak Hearth", nameHorde = "Revantusk Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "U" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 7744, Horde = 14731 },   -- Thulfram, Aerie Peak / Lard, Revantusk Village
        text = "{T}: Add {W} or {U}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_Y_U.png"
    },
    ["PRY10"] = {
        id = "PRY10", name = "Theramore Hearth", nameHorde = "Kargath Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "R" }, type = "Land",
        isGift = true, giftNpcs = { Alliance = 6272, Horde = 9356 },   -- Janene, Theramore / Shul'kar, Kargath
        text = "{T}: Add {U} or {R}.",
        art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_U_R.png"
    },

    -- =========================================================================
    -- DARK HEARTHSTONES: one per colour pair, from the innkeepers of the smaller towns
    -- (Neutral ones serve both factions). They arrive Exhausted (entersTapped), return a
    -- basic prayer to hand as they do (bouncesPrayer), and make both colours on their own
    -- (makesBoth, noPartner).
    -- =========================================================================
    -- Levels 10-25
    ["PRY21"] = { id = "PRY21", name = "Sentinel Hill Dark Hearth", nameHorde = "Taurajo Dark Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "G" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Alliance = 8931, Horde = 7714 },   -- Heather, Sentinel Hill / Byula, Camp Taurajo
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {W}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_Y_G.png" },
    ["PRY22"] = { id = "PRY22", name = "Ratchet Dark Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "R" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Neutral = 6791 },   -- Wiley, Ratchet
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {U}{R}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_U_R.png" },
    ["PRY23"] = { id = "PRY23", name = "Stonetalon Dark Hearth", nameHorde = "Freewind Dark Hearth", cost = "", cmc = 0, color = "R", colors = { "R", "G" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Alliance = 16458, Horde = 11116 },   -- Faralia, Stonetalon Peak / Abeqwa, Freewind Post
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {R}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_R_G.png" },
    -- Levels 20-40
    ["PRY24"] = { id = "PRY24", name = "Menethil Dark Hearth", nameHorde = "Hammerfall Dark Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "B" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Alliance = 1464, Horde = 9501 },   -- Helbrek, Menethil Harbor / Adegwa, Hammerfall
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {W}{B}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_Y_P.png" },
    ["PRY25"] = { id = "PRY25", name = "Astranaar Dark Hearth", nameHorde = "Stonard Dark Hearth", cost = "", cmc = 0, color = "B", colors = { "B", "G" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Alliance = 6738, Horde = 6930 },   -- Kimlya, Astranaar / Karakul, Stonard
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {B}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_P_G.png" },
    ["PRY26"] = { id = "PRY26", name = "Nijel's Point Dark Hearth", nameHorde = "Shadowprey Dark Hearth", cost = "", cmc = 0, color = "B", colors = { "B", "R" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Alliance = 11103, Horde = 11106 },   -- Lyshaerya, Nijel's Point / Sikewa, Shadowprey Village
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {B}{R}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_P_R.png" },
    ["PRY27"] = { id = "PRY27", name = "Booty Bay Dark Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "B" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Neutral = 6807 },   -- Skindle, Booty Bay
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {U}{B}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_U_P.png" },
    -- Levels 40-60
    ["PRY28"] = { id = "PRY28", name = "Feathermoon Dark Hearth", nameHorde = "Mojache Dark Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "G" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Alliance = 7736, Horde = 7737 },   -- Shyria, Feathermoon Stronghold / Greul, Camp Mojache
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {U}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_U_G.png" },
    ["PRY29"] = { id = "PRY29", name = "Gadgetzan Dark Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "R" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Neutral = 7733 },   -- Fizzgrimble, Gadgetzan
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {W}{R}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_Y_R.png" },
    ["PRY30"] = { id = "PRY30", name = "Everlook Dark Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "U" }, makesBoth = true, noPartner = true, entersTapped = true, bouncesPrayer = true, type = "Land",
        isGift = true, giftNpcs = { Neutral = 11118 },   -- Vizzie, Everlook
        text = "Arrives Exhausted. Arrival: Return a basic Prayer you control to your hand. {T}: Add {W}{U}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\dark_rune_Y_U.png" },

    -- =========================================================================
    -- GREATER HEARTHSTONES: make both colours at once (makesBoth), but another untapped
    -- prayer of yours is tapped with them. Any capital city innkeeper (TTS.GIFT_POOLS.capital)
    -- hands out a random one the player doesn't have all 4 of; one wait for the whole pool.
    -- =========================================================================
    ["PRY11"] = { id = "PRY11", name = "Cracked Dawn Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "U" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {W}{U}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_Y_U.png" },
    ["PRY12"] = { id = "PRY12", name = "Cracked Ember Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "R" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {W}{R}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_Y_R.png" },
    ["PRY13"] = { id = "PRY13", name = "Cracked Twilight Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "B" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {W}{B}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_Y_P.png" },
    ["PRY14"] = { id = "PRY14", name = "Cracked Blossom Hearth", cost = "", cmc = 0, color = "W", colors = { "W", "G" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {W}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_Y_G.png" },
    ["PRY15"] = { id = "PRY15", name = "Cracked Moonshadow Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "B" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {U}{B}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_U_P.png" },
    ["PRY16"] = { id = "PRY16", name = "Cracked Storm Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "R" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {U}{R}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_U_R.png" },
    ["PRY17"] = { id = "PRY17", name = "Cracked Tide Hearth", cost = "", cmc = 0, color = "U", colors = { "U", "G" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {U}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_U_G.png" },
    ["PRY18"] = { id = "PRY18", name = "Cracked Cinder Hearth", cost = "", cmc = 0, color = "B", colors = { "B", "R" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {B}{R}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_P_R.png" },
    ["PRY19"] = { id = "PRY19", name = "Cracked Thorn Hearth", cost = "", cmc = 0, color = "B", colors = { "B", "G" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {B}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_P_G.png" },
    ["PRY20"] = { id = "PRY20", name = "Cracked Wild Hearth", cost = "", cmc = 0, color = "R", colors = { "R", "G" }, makesBoth = true, type = "Land",
        isGift = true, giftPool = "capital", text = "{T}(1): Add {R}{G}.", art = "Interface\\AddOns\\ForeverCCG\\Textures\\Hearths\\rune_cracked_R_G.png" },
}

-- Gift trails for each faction, by level: once an NPC has given all its copies, it points
-- the player to the next one on its trail still worth visiting, by name and place
-- (npc.<npcId>.name, place.<npcId>), and after the last to the trail's pool if it has one
-- (UI\NpcGossip.lua). inn: the town innkeepers (Neutral ones on both trails), then the
-- capitals; gear: the zones' weapon merchants (added by Cards\Gear.lua).
TTS.GIFT_TRAILS = {
    inn = {
        Alliance = { 295, 1247, 6736, 6734, 6737, 8931, 6791, 6727, 16458, 6738, 6790, 1464, 2352,
            11103, 6807, 6272, 7733, 7736, 7744, 11118 },
        Horde = { 6928, 6747, 5688, 3934, 6739, 7714, 6791, 7731, 12196, 2388, 11116, 9501, 11106,
            6807, 6930, 9356, 7733, 7737, 14731, 11118 },
        pool = "capital",
    },
}

-- NPCs that share one pool of gift cards (cards with giftPool = <key>): each gift is a
-- random card of the pool, with one wait for the whole pool (UI\NpcGossip.lua)
TTS.GIFT_POOLS = {
    capital = { npcs = {
        6740,   -- Innkeeper Allison, Stormwind
        5111,   -- Innkeeper Firebrew, Ironforge
        6735,   -- Innkeeper Saelienne, Darnassus
        6929,   -- Innkeeper Gryshka, Orgrimmar
        6741,   -- Innkeeper Norman, Undercity
        6746,   -- Innkeeper Pala, Thunder Bluff
    } },
}

-- Adds a batch of cards; warns in chat when an ID is defined twice.
function TTS:AddCards(cards)
    for id, card in pairs(cards) do
        if TTS.Cards[id] then
            local msg = string.format("|cFFFF2222[TTSE]|r Card %s is defined more than once.", id)
            if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(msg) else print(msg) end
        end
        TTS.Cards[id] = card
    end
end


-- =========================================================================
-- FACTIONS
-- card.faction is a denizen's main faction (what it sorts under); card.moreFactions = { ... }
-- lists any others. It counts as each of them, so read them through these.
-- =========================================================================
-- Every faction of a card, the main one first (an empty list if it has none)
function TTS:CardFactions(card)
    if not (card and card.faction) then return {} end
    local list = { card.faction }
    for _, f in ipairs(card.moreFactions or {}) do list[#list + 1] = f end
    return list
end

function TTS:CardHasFaction(card, faction)
    if not card or faction == nil then return false end
    if card.faction == faction then return true end
    for _, f in ipairs(card.moreFactions or {}) do
        if f == faction then return true end
    end
    return false
end

-- Whether two cards have a faction in common
function TTS:ShareFaction(a, b)
    for _, f in ipairs(self:CardFactions(a)) do
        if self:CardHasFaction(b, f) then return true end
    end
    return false
end

-- =========================================================================
-- SAVED DECK CLEANUP
-- Cards from earlier versions of the database no longer exist; drop them from saved decks once saved variables are loaded.
-- =========================================================================
function TTS:PruneRemovedCards()
    if not TTS_SavedDecks then return end
    local removed = 0
    for _, deck in pairs(TTS_SavedDecks) do
        if deck.cards then
            for id, qty in pairs(deck.cards) do
                if not TTS.Cards[id] then
                    deck.cards[id] = nil
                    removed = removed + qty
                end
            end
        end
    end
    if removed > 0 and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cFFFFA500[TTSE]|r Removed %d card(s) that no longer exist from your saved decks.", removed))
    end
end

local pruneFrame = CreateFrame("Frame")
pruneFrame:RegisterEvent("PLAYER_LOGIN")
pruneFrame:SetScript("OnEvent", function(self)
    TTS:PruneRemovedCards()
    self:UnregisterAllEvents()
end)
