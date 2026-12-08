--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
local L = TTS.L
local Loc = TTS.Locale

-- =========================================================================
-- NPC GOSSIP
-- Talking to an NPC that hands out a gift card (card.isGift, card.giftNpcs = its
-- npcId in each faction: innkeepers' Hearthstones in Cards\Core.lua, weapon merchants'
-- Gear in Cards\Gear.lua) adds a line it says under its greeting
-- in the gossip window, and an "Any spare cards?" option at the end of its list.
-- Up to 4 copies; after each one the next comes 24 to 168 hours later. The wait belongs
-- to the card, not the NPC, and the saved data is account-wide, so the Alliance and Horde
-- innkeepers of a card (or several characters) can't hand it out early. Its lines
-- (npc.<npcId>.*):
--   give     handing over a copy (shown under the NPC's own greeting); also sends
--            "/e was gifted a Forever: CCG card by <NPC>!" from the player's click
--   comeBack asked too early; followed by a hint at how long is left (npc.wait.*)
--   allOut   the player already has all 4 copies
--   giftHow  how to get the card (collection hints, for the player's faction)
-- Blizzard's list is a ScrollBox: after GossipFrame:Update fills it, we hand it
-- a copy of its data with our line and option added. If the window isn't built
-- that way, a panel under the window says it instead.
--
-- TTS_NpcGifts = { copies = { [cardId] = n }, next = { [cardId] = server time the next copy can be given } }
-- (last = { [cardId or npcId] = time of the last gift } is from older saves, read once then dropped)
-- =========================================================================

-- After each gift the next copy of that card comes 24 to 168 hours later (rolled then)
local HOUR = 60 * 60
local MIN_WAIT_HOURS, MAX_WAIT_HOURS = 24, 168
local MAX_GIFT_COPIES = 4
local CARD_BACK_ICON = "Interface\\AddOns\\ForeverCCG\\Textures\\Symbols\\tracker.png"         -- (the tracker emblem, not the card back; also in tooltip lines)

-- How long is left, as the hint the NPC gives (npc.wait.<key>)
local WAIT_HINTS = {
    { hours = 24, key = "tomorrow" },
    { hours = 72, key = "days" },
    { hours = 120, key = "fewDays" },
    { hours = math.huge, key = "week" },
}

-- What the NPC we are talking to last said back (npc.<npcId>.<reply>); nil = its greeting.
-- waitHint: for "comeBack", the npc.wait.<key> hint at how long is left
local reply, replyNpc, waitHint

local function IsSecret(v) return issecretvalue and issecretvalue(v) or false end

-- The npcId of the creature we are talking to, or nil (secret inside instances)
local function GossipNpcId()
    local guid = UnitGUID("npc")
    if not guid or IsSecret(guid) or type(guid) ~= "string" then return nil end
    local id = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    return id and tonumber(id)
end

-- DialogueUI's window (it replaces the gossip and quest windows) while it's up, or nil
local function DialogueUIFrame()
    local f = _G.DUIQuestFrame
    if f and f:IsShown() then return f end
end

-- Server time, so changing the computer's clock doesn't bring the next gift forward
local function Now() return (GetServerTime and GetServerTime()) or time() end

local function Gifts()
    TTS_NpcGifts = TTS_NpcGifts or {}
    TTS_NpcGifts.copies = TTS_NpcGifts.copies or {}
    TTS_NpcGifts.last = TTS_NpcGifts.last or {}
    TTS_NpcGifts.next = TTS_NpcGifts.next or {}
    return TTS_NpcGifts
end

-- What an NPC hands out, or nil: { key, cards }. Either its own card (card.giftNpcs; the
-- wait is the card's, key = card id) or a random card of a pool it belongs to
-- (TTS.GIFT_POOLS, cards with giftPool = <pool>; one wait for the whole pool,
-- key = "pool:<pool>"). Cards are in id order.
local function GiftSource(npcId)
    if not npcId then return nil end
    for pool, def in pairs(TTS.GIFT_POOLS or {}) do
        for _, id in pairs(def.npcs) do
            if id == npcId then
                if def.profession then
                    -- A profession trainer: only once unlocked, and never for a profession the
                    -- character knows. Lowest tier first (Professions.lua).
                    local cards = TTS.Professions and TTS.Professions:TrainerCards(def.profession)
                    if cards then return { key = "pool:" .. pool, cards = cards, inOrder = true } end
                else
                    local cards = {}
                    for _, card in pairs(TTS.Cards or {}) do
                        if card.isGift and card.giftPool == pool then table.insert(cards, card) end
                    end
                    table.sort(cards, function(a, b) return a.id < b.id end)
                    return { key = "pool:" .. pool, cards = cards }
                end
            end
        end
    end
    for _, card in pairs(TTS.Cards or {}) do
        if card.isGift and card.giftNpcs then
            for _, id in pairs(card.giftNpcs) do
                if id == npcId then return { key = card.id, cards = { card } } end
            end
        end
    end
end
local function GiftCardOf(npcId) return GiftSource(npcId) ~= nil end

-- =========================================================================
-- DUELS
-- An NPC with a duel (TTS:AddDuel, SoloEncounters.lua) gets a "Fancy a game of Forever: CCG?"
-- option too: it starts a solo game against their deck for their Settlement card.
-- =========================================================================
local function DuelOf(npcId) return TTS.DuelForNpc and TTS:DuelForNpc(npcId) or nil end

-- Whether we add anything to this NPC's gossip
local function HasOptions(npcId) return GiftCardOf(npcId) or DuelOf(npcId) ~= nil end

-- The duel NPC whose panel is showing because they're targeted (TARGETED DUEL NPCS, below),
-- or nil while it's showing for a window they opened (unit "npc")
local targetNpc
local DismissTarget   -- (TARGETED DUEL NPCS, below)

local function StartDuel()
    local fromTarget = targetNpc ~= nil and not GossipNpcId()
    local enc = DuelOf(GossipNpcId() or targetNpc)
    if not enc then return end
    local blocker = TTS:SoloStartBlocker(enc)
    if blocker then
        if UIErrorsFrame then UIErrorsFrame:AddMessage(blocker, 1, 0.2, 0.2) end
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFF2222[TTSE]|r " .. blocker)
        return
    end
    if fromTarget then DismissTarget() end   -- (back next time they're targeted)
    if C_GossipInfo and C_GossipInfo.CloseGossip then C_GossipInfo.CloseGossip() elseif CloseGossip then CloseGossip() end
    -- DialogueUI stays up over a quest greeting (no gossip to close): put it away for the game
    local dui = DialogueUIFrame()
    if dui and type(dui.HideUI) == "function" then pcall(dui.HideUI, dui) end
    if TTS.NpcGossipPanel then TTS.NpcGossipPanel:Hide() end
    local E = TTS.Engine
    -- The NPC actually asked (a duel can have one for each faction), else the duel's name
    local npcName = UnitName(fromTarget and "target" or "npc")
    local opponent = (npcName and not IsSecret(npcName) and npcName ~= "") and npcName or TTS:EncounterOpponent(enc)
    TTS.DeckPicker:Open({
        opponent = opponent,
        onPick = function()
            if E.inMatch then return end
            E:StartMatch(opponent, true, true, enc)
            if E.inMatch then TTS:RecordEncounterAttempt(enc) end
        end,
    })
end

-- A profession trainer's pool, or nil
local function TrainerPool(npcId)
    for _, def in pairs(TTS.GIFT_POOLS or {}) do
        if def.profession then
            for _, id in pairs(def.npcs) do
                if id == npcId then return def end
            end
        end
    end
end

-- What an NPC says: its own npc.<npcId>.<line>, or the words all trainers share
local function NpcLine(npcId, line)
    local trainer = TrainerPool(npcId)
    if trainer then return L("npc.trainer." .. line, TTS.Professions:Name(trainer.profession)) end
    return L("npc." .. npcId .. "." .. line)
end

-- =========================================================================
-- THE OTHER FACTION'S GEAR CARDS
-- Gear Cards only the other faction's merchants hand out (no npc for the player's faction
-- and no Neutral one). Once the player has all 4 copies of every Gear Card their own
-- side's merchants give, those merchants switch to gifting a random one of these instead,
-- up to 4 copies each, with one wait shared by all of them (key "pool:otherGear").
-- =========================================================================
local function PlayerFaction() return UnitFactionGroup and UnitFactionGroup("player") end

-- Whether the player's faction can get a Gear Card from a merchant
local function OwnSideGives(card, faction)
    local npcs = card.giftNpcs or {}
    return (npcs[faction] or npcs.Neutral) and true or false
end

-- Gear Cards split by who gives them to this player: own (their merchants) and other
-- (only the other faction's merchants), each in id order
function TTS:GearCardsBySide()
    local faction = PlayerFaction()
    local own, other = {}, {}
    for _, card in pairs(TTS.Cards or {}) do
        if card.subType == "Gear" and card.isGift then
            table.insert(OwnSideGives(card, faction) and own or other, card)
        end
    end
    local function byId(a, b) return a.id < b.id end
    table.sort(own, byId)
    table.sort(other, byId)
    return own, other
end

-- Whether merchants have switched to the other faction's Gear Cards: every own-side one
-- has all its copies
function TTS:OtherGearUnlocked()
    local own = TTS:GearCardsBySide()
    for _, card in ipairs(own) do
        if (TTS:GetOwnedCopies(card) or 0) < MAX_GIFT_COPIES then return false end
    end
    return #own > 0
end

-- What the merchants give once they've switched, or nil while it's locked (or there's nothing in it)
local function OtherGearSource()
    if not TTS:OtherGearUnlocked() then return nil end
    local _, other = TTS:GearCardsBySide()
    if #other == 0 then return nil end
    return { key = "pool:otherGear", cards = other }
end

-- A weapon merchant the player's faction asks (their side's gear trail, Neutral ones included)
local function IsOwnMerchant(npcId)
    local trail = TTS.GIFT_TRAILS and TTS.GIFT_TRAILS.gear
    for _, id in ipairs(trail and trail[PlayerFaction()] or {}) do
        if id == npcId then return true end
    end
    return false
end

-- The NPC that hands out a gift card to the player's faction (a Neutral one serves both),
-- or nil for a pool card
function TTS:GiftNpcFor(card)
    local npcs = card and card.giftNpcs
    if not npcs then return nil end
    local faction = PlayerFaction()
    return npcs[faction] or npcs.Neutral or npcs.Alliance or npcs.Horde
end

-- How to get a gift card (collection hints): "Ask Innkeeper ... for spare cards". The other
-- faction's Gear Cards add that the player's own merchants give them too, once they've switched.
function TTS:GiftHow(card)
    if card and card.isProfession then return TTS.Professions:HowToEarn(card) end
    if card and card.giftPool then return L("gift." .. card.giftPool .. ".how") end
    local how = L("npc." .. tostring(TTS:GiftNpcFor(card)) .. ".giftHow")
    if card and card.subType == "Gear" and not OwnSideGives(card, PlayerFaction()) then
        how = L(TTS:OtherGearUnlocked() and "gift.otherGear.open" or "gift.otherGear.locked", how)
    end
    return how
end

-- When the next gift from a source can be handed out (server time), or nil if it can now.
-- Older saves only kept when a card was last given (per card, or per NPC before that): 24 hours on.
local function NextGift(g, source)
    local nextAt = tonumber(g.next[source.key])
    if nextAt then return nextAt end
    local card = source.cards[1]
    if #source.cards ~= 1 or not card then return nil end
    local last = tonumber(g.last[card.id])
    for _, id in pairs(card.giftNpcs or {}) do
        local old = tonumber(g.last[id])
        if old and (not last or old > last) then last = old end
    end
    return last and last + MIN_WAIT_HOURS * HOUR
end

-- Adds one copy of a gift or profession card to the collection, up to 4, marks it new and
-- says so in chat: message = the line's key (default npc.gotCard; false says nothing, for
-- several cards at once). Returns the copies now owned, or nil if it was already complete.
function TTS:AddGiftCopy(card, message)
    local copies = (TTS:GetOwnedCopies(card) or 0) + 1
    if copies > MAX_GIFT_COPIES then return nil end
    Gifts().copies[card.id] = copies
    TTS:MarkCardNew(card.id)
    if message ~= false then
        local link = TTS.CardLink and TTS:CardLink(card.id) or ("|cFFFFD200" .. TTS:CardName(card) .. "|r")
        DEFAULT_CHAT_FRAME:AddMessage(L(message or "npc.gotCard", link, copies))
        if TTS.CardToast then TTS.CardToast:OnCopy(card, copies) end   -- (its pop-up, UI\CardToast.lua)
    end
    if TTS.DeckBuilderFrame and TTS.DeckBuilderFrame:IsShown() and TTS.DeckBuilderFrame.RefreshAll then
        TTS.DeckBuilderFrame:RefreshAll()
    end
    return copies
end

-- Gives the player a copy of a source's card (a random one not yet complete for a pool, or
-- the first of them with source.inOrder) once its wait is over. Returns "give", "comeBack"
-- (with the npc.wait.<key> hint at how long is left) or "allOut".
local function GiveFrom(source)
    if not source then return "allOut" end
    local open = {}
    for _, c in ipairs(source.cards) do
        if (TTS:GetOwnedCopies(c) or 0) < MAX_GIFT_COPIES then table.insert(open, c) end
    end
    if #open == 0 then return "allOut" end

    local g = Gifts()
    local nextAt = NextGift(g, source)
    if nextAt and Now() < nextAt then
        local hoursLeft = (nextAt - Now()) / HOUR
        for _, h in ipairs(WAIT_HINTS) do
            if hoursLeft <= h.hours then return "comeBack", h.key end
        end
    end

    local card = source.inOrder and open[1] or open[math.random(#open)]
    g.next[source.key] = Now() + math.random(MIN_WAIT_HOURS, MAX_WAIT_HOURS) * HOUR
    g.last[card.id] = nil
    for _, id in pairs(card.giftNpcs or {}) do g.last[id] = nil end   -- older saves' entries
    TTS:AddGiftCopy(card)
    -- "/e was gifted [Card Name] by Innkeeper Brianna!" (a card link, UI\CardLinks.lua;
    -- sent from the gossip click)
    local npcName = UnitName("npc")
    if npcName and not IsSecret(npcName) and npcName ~= "" then
        local tag = TTS.CardTag and TTS:CardTag(card.id) or TTS:CardName(card)
        TTS.Dialog:SendEmote(L("emote.giftedCard", tag, npcName), nil, "cards")
        -- then a /ty (the THANK emote token), a moment later so it doesn't collide with the text above
        TTS.Dialog:DoEmote("THANK", 0.5, "cards")
    end
    return "give"
end

-- Asks an NPC for a card: its own, or (the player's own merchants, once their Gear Cards
-- are all collected) the other faction's Gear Cards. Returns which line the NPC answers
-- with: "give", "comeBack" or "allOut", and for "comeBack" the npc.wait.<key> hint at how
-- long is left.
function TTS:AskNpcForCard(npcId)
    local answer, hint = GiveFrom(GiftSource(npcId))
    if answer == "give" or not IsOwnMerchant(npcId) then return answer, hint end
    local extra = OtherGearSource()
    if not extra then return answer, hint end
    local answer2, hint2 = GiveFrom(extra)
    -- A gift, or a wait instead of "all out"; otherwise the innkeeper's own answer
    if answer2 == "give" or (answer == "allOut" and answer2 == "comeBack") then return answer2, hint2 end
    return answer, hint
end

-- Once the NPC has answered (a card, or no), the option goes until the next visit
local function CanAsk(npcId)
    return not (replyNpc == npcId and reply)
end

-- Whether the player still has copies to collect from a source; ready = and its wait is
-- over, so it would give one right now
local function SourceHasMore(source, ready)
    local open = false
    for _, c in ipairs(source and source.cards or {}) do
        if (TTS:GetOwnedCopies(c) or 0) < MAX_GIFT_COPIES then open = true; break end
    end
    if not open or not ready then return open end
    local nextAt = NextGift(Gifts(), source)
    return not nextAt or Now() >= nextAt
end

-- The same for everything an NPC can give (an own merchant: the other faction's Gear Cards too)
local function HasMoreToGive(npcId, ready)
    if SourceHasMore(GiftSource(npcId), ready) then return true end
    return IsOwnMerchant(npcId) and SourceHasMore(OtherGearSource(), ready)
end

-- Where an all-out NPC sends the player next (TTS.GIFT_TRAILS): the next NPC on its trail
-- (the player's faction's; a Neutral merchant on the other faction's trail sends them along
-- theirs from its start) that still has cards for them, going round to the start for any
-- skipped, then the trail's
-- pool if it has one (the innkeepers' capitals). A pool NPC sends them to the first on the
-- trail that still has cards. Only NPCs with a card ready right now are named, with their
-- place (npc.<id>.name, place.<id>), so the player isn't sent round in circles: with cards
-- left but none ready anywhere the NPC says so (npc.trail[.<trail>].none), and with nothing
-- left at all, that the player has them all (...done, only once the NPC itself is all out).
local function TrailHint(npcId)
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    -- Where this NPC could send the player, in order: npc ids, "pool" for the rumour
    local places, trailKey, pool
    for key, def in pairs(TTS.GIFT_TRAILS or {}) do
        local p = def.pool and TTS.GIFT_POOLS and TTS.GIFT_POOLS[def.pool]
        for _, id in ipairs(p and p.npcs or {}) do
            if id == npcId then
                places, trailKey, pool = { unpack(def[faction] or {}) }, key, def.pool
            end
        end
        if not places then
            local trail = def[faction] or {}
            for i, id in ipairs(trail) do
                if id == npcId then
                    places, trailKey, pool = {}, key, def.pool
                    for step = 1, #trail - 1 do table.insert(places, trail[(i - 1 + step) % #trail + 1]) end
                    if pool then table.insert(places, "pool") end
                end
            end
            -- On the other faction's trail only (a Neutral merchant): the player's own trail
            -- from its start
            for side, other in pairs(def) do
                if not places and side ~= faction and side ~= "pool" then
                    for _, id in ipairs(other) do
                        if id == npcId then
                            places, trailKey, pool = { unpack(trail) }, key, def.pool
                            if pool then table.insert(places, "pool") end
                            break
                        end
                    end
                end
            end
        end
        if places then break end
    end
    if not places then return nil end

    -- Lines of the innkeepers' trail are npc.trail.*, others npc.trail.<trail>.*
    local prefix = (trailKey == "inn") and "npc.trail" or ("npc.trail." .. trailKey)
    local anyLeft = HasMoreToGive(npcId)
    for _, p in ipairs(places) do
        local id = (p == "pool") and TTS.GIFT_POOLS[pool].npcs[1] or p
        if HasMoreToGive(id, true) then
            if p == "pool" then return L(prefix .. "." .. pool) end
            return L(prefix, L("npc." .. p .. ".name"), L("place." .. p))
        end
        anyLeft = anyLeft or HasMoreToGive(id)
    end
    return L(prefix .. (anyLeft and ".none" or ".done"))
end

-- The NPC's answer, then (when it has nothing for the player) where else to try
local function Said(npcId)
    if not (replyNpc == npcId and reply) then return nil end
    local said = NpcLine(npcId, reply)
    if reply == "comeBack" and waitHint then said = said .. " " .. L("npc.wait." .. waitHint) end
    if reply == "comeBack" or reply == "allOut" then
        local hint = TrailHint(npcId)
        if hint then said = said .. " " .. hint end
    end
    return said
end

-- =========================================================================
-- FALLBACK PANEL
-- Under the gossip window when we can't add to its list, beside the merchant window (a
-- vendor with nothing else to say, like most weapon merchants, opens it straight away), or
-- on its own when another addon (Immersion, DialogueUI...) shows gossip in its own window.
-- =========================================================================
local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
local G = CreateFrame("Frame", "TTS_NpcGossipPanel", UIParent, backdropTemplate)
TTS.NpcGossipPanel = G
G:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 }
})
G:EnableMouse(true)
G:Hide()

-- The NPC's name, as a gossip window titles it (shown on its own: beside the merchant
-- window, or when another addon shows the gossip)
local title = G:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 18, -18)
title:SetPoint("RIGHT", G, "RIGHT", -20, 0)
title:SetJustifyH("LEFT")

local icon = G:CreateTexture(nil, "ARTWORK")
icon:SetSize(32, 32)
icon:SetPoint("TOPLEFT", 18, -18)
icon:SetTexture(CARD_BACK_ICON)

local text = G:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
text:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 0)
text:SetPoint("RIGHT", G, "RIGHT", -20, 0)
text:SetJustifyH("LEFT")
text:SetJustifyV("TOP")

local ask = CreateFrame("Button", nil, G, "UIPanelButtonTemplate")
ask:SetSize(150, 24)
Loc:Bind(ask, "npc.ask")

local duelBtn = CreateFrame("Button", nil, G, "UIPanelButtonTemplate")
duelBtn:SetSize(150, 24)
Loc:Bind(duelBtn, "npc.duel")
duelBtn:SetScript("OnClick", StartDuel)

-- Only on the panel shown for a targeted duel NPC (there's no NPC window to close it with)
local closeBtn = CreateFrame("Button", nil, G, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", -6, -6)
closeBtn:SetScript("OnClick", function() DismissTarget() end)
closeBtn:Hide()

-- A button's text wraps onto a second line when it doesn't fit (the gossip list's option
-- text is longer than the button), and the button grows to hold it
local BUTTON_W, BUTTON_H = 150, 24
local function FitButton(b)
    local fs = b:GetFontString()
    if not fs then return end
    fs:SetWidth(BUTTON_W - 16)
    fs:SetWordWrap(true)
    fs:SetText(b:GetText())   -- re-measure at the new width
    b:SetHeight(math.max(BUTTON_H, fs:GetStringHeight() + 12))
end

-- fromTarget: for a duel NPC the player has targeted, with no window of theirs open (just
-- the duel button, and a close button)
local function ShowPanel(npcId, fromTarget)
    targetNpc = fromTarget and npcId or nil
    closeBtn:SetShown(fromTarget and true or false)
    title:SetPoint("RIGHT", G, "RIGHT", fromTarget and -36 or -20, 0)   -- clear of the close button
    local gossip = GossipFrame and GossipFrame:IsShown() and GossipFrame
    -- A trainer with nothing else to say opens its training window instead, like a vendor
    -- and a quest giver with nothing else to say its quest window
    local merchant = not gossip and ((MerchantFrame and MerchantFrame:IsShown() and MerchantFrame)
        or (ClassTrainerFrame and ClassTrainerFrame:IsShown() and ClassTrainerFrame)
        or (QuestFrame and QuestFrame:IsShown() and QuestFrame))
    -- DialogueUI's window (a single quest, or gossip we couldn't add to)
    local dui = not gossip and not merchant and not fromTarget and DialogueUIFrame()
    G:ClearAllPoints()
    if dui then
        -- Beside it, on whichever side of it has room
        G:SetWidth(300)
        if (dui:GetLeft() or 0) * dui:GetEffectiveScale() > 300 * G:GetEffectiveScale() then
            G:SetPoint("TOPRIGHT", dui, "TOPLEFT", -4, 0)
        else
            G:SetPoint("TOPLEFT", dui, "TOPRIGHT", 4, 0)
        end
        G:SetFrameStrata(dui:GetFrameStrata())
    elseif gossip then
        G:SetPoint("TOPLEFT", gossip, "BOTTOMLEFT", 0, 2)
        G:SetPoint("TOPRIGHT", gossip, "BOTTOMRIGHT", 0, 2)
        G:SetFrameStrata(gossip:GetFrameStrata())
    elseif merchant then
        -- Beside the merchant window (its Merchant / Buyback tabs hang off the bottom)
        G:SetPoint("TOPLEFT", merchant, "TOPRIGHT", 0, 0)
        G:SetWidth(300)
        G:SetFrameStrata(merchant:GetFrameStrata())
    else
        G:SetPoint("TOP", UIParent, "TOP", 0, -140)
        G:SetWidth(340)
        G:SetFrameStrata("DIALOG")
    end
    -- Away from the gossip window the panel is the NPC's own: its name, then its greeting
    -- (npc.<npcId>.greet, the weapon merchants') until it has answered
    local name = not gossip and UnitName(fromTarget and "target" or "npc")
    if name and (IsSecret(name) or name == "") then name = nil end
    title:SetText(name or "")
    title:SetShown(name ~= nil)
    local top = name and (18 + title:GetStringHeight() + 8) or 18
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", 18, -top)

    local said = Said(npcId)
    if not said and not gossip then said = Loc:Get("npc." .. tostring(npcId) .. ".greet") end
    text:SetText(said or "")
    ask:ClearAllPoints()
    if said then
        ask:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -10)
    else
        ask:SetPoint("LEFT", icon, "RIGHT", 10, 0)
    end
    FitButton(ask)
    FitButton(duelBtn)
    ask:SetShown(not fromTarget and GiftCardOf(npcId) and CanAsk(npcId))
    -- The duel button: under the ask button, or where it would be
    local hasDuel = DuelOf(npcId) ~= nil
    duelBtn:ClearAllPoints()
    if ask:IsShown() then
        duelBtn:SetPoint("TOPLEFT", ask, "BOTTOMLEFT", 0, -6)
    else
        duelBtn:SetPoint(ask:GetPoint(1))
    end
    duelBtn:SetShown(hasDuel)
    local buttons = (ask:IsShown() and ask:GetHeight() or 0) + (hasDuel and duelBtn:GetHeight() or 0)
        + ((ask:IsShown() and hasDuel) and 6 or 0)
    local body = (said and text:GetStringHeight() or 0) + (buttons > 0 and (said and 10 or 0) + buttons or 0)
    G:SetHeight(top + math.max(icon:GetHeight(), body) + 18)
    G:Show()
end

-- =========================================================================
-- IN THE GOSSIP WINDOW
-- =========================================================================
local function GreetingBox()
    local panel = GossipFrame and GossipFrame.GreetingPanel
    local box = panel and panel.ScrollBox
    if box and box.GetDataProvider and box.SetDataProvider and box.ForEachFrame then return box end
end

local AddToQuestGreeting   -- (IN THE QUEST WINDOW, below)
local RefreshDialogueUI    -- (DIALOGUEUI, below)
local duiNpc               -- the NPC whose lines and options are in DialogueUI's window (DIALOGUEUI, below)

-- Whether DialogueUI is showing our lines and options for this NPC (its gossip or quest
-- greeting is up, not a single quest)
local function InDialogueUI(npcId)
    local f = DialogueUIFrame()
    return npcId ~= nil and duiNpc == npcId and f ~= nil
        and (f.handler == "HandleGossip" or f.handler == "HandleQuestGreeting")
end

-- Asks for a card, then shows the NPC's answer where its line was
local function Ask()
    local npcId = GossipNpcId()
    if not GiftCardOf(npcId) then return end
    reply, waitHint = TTS:AskNpcForCard(npcId)
    replyNpc = npcId
    if GossipFrame and GossipFrame:IsShown() and type(GossipFrame.Update) == "function" and GreetingBox() then
        GossipFrame:Update()
    elseif RefreshDialogueUI(npcId) then
        -- (the answer is in DialogueUI's window)
    elseif not AddToQuestGreeting(npcId) then
        ShowPanel(npcId)
    end
end
ask:SetScript("OnClick", Ask)

-- Our options are drawn by Blizzard's option button, but a click asks for a card (or starts
-- a duel) instead of choosing a gossip option. Buttons are reused, so others get theirs back.
local function FixClicks(box)
    box:ForEachFrame(function(frame, data)
        if data and data.foreverCCG then
            if frame.foreverOrigClick == nil then
                frame.foreverOrigClick = frame:GetScript("OnClick") or false
            end
            frame:SetScript("OnClick", data.foreverCCG == "duel" and StartDuel or Ask)
        elseif frame.foreverOrigClick ~= nil then
            frame:SetScript("OnClick", frame.foreverOrigClick or nil)
            frame.foreverOrigClick = nil
        end
    end)
end

-- Returns true once the answer (if any) and option are in the window
local function AddToGossip(npcId)
    local box = GreetingBox()
    local old = box and box:GetDataProvider()
    if not (old and old.ForEach and CreateDataProvider and GOSSIP_BUTTON_TYPE_TITLE and GOSSIP_BUTTON_TYPE_OPTION) then
        return false
    end

    -- A copy in the same order (no sorting), so our option can go last. Once the player
    -- has asked, the NPC's answer goes under its greeting.
    local said = Said(npcId)
    -- A duel NPC's own line (npc.<npcId>.greet) goes under their gossip text too, before any answer
    local greet = DuelOf(npcId) and Loc:Get("npc." .. tostring(npcId) .. ".greet") or nil
    local added = (greet and said) and (greet .. "\n\n" .. said) or greet or said
    local new, greeted = CreateDataProvider(), false
    old:ForEach(function(e)
        if added and not greeted and e.buttonType == GOSSIP_BUTTON_TYPE_TITLE then
            greeted = true
            local copy = {}
            for k, v in pairs(e) do copy[k] = v end
            copy.text = (e.text and e.text ~= "") and (e.text .. "\n\n" .. added) or added
            new:Insert(copy)
        else
            new:Insert(e)
        end
    end)
    if said and not greeted then return false end

    if GiftCardOf(npcId) and CanAsk(npcId) then
        new:Insert({
            buttonType = GOSSIP_BUTTON_TYPE_OPTION,
            foreverCCG = "ask",
            orderIndex = 9999,
            info = { name = L("npc.ask"), icon = CARD_BACK_ICON, orderIndex = 9999, gossipOptionID = 0, flags = 0 },
        })
    end
    if DuelOf(npcId) then
        new:Insert({
            buttonType = GOSSIP_BUTTON_TYPE_OPTION,
            foreverCCG = "duel",
            orderIndex = 10000,
            info = { name = L("npc.duel"), icon = CARD_BACK_ICON, orderIndex = 10000, gossipOptionID = 0, flags = 0 },
        })
    end
    box:SetDataProvider(new, ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition)
    FixClicks(box)
    return true
end

local function OnGossipUpdate()
    local npcId = GossipNpcId()
    if not HasOptions(npcId) then
        local box = GreetingBox()
        if box then FixClicks(box) end   -- give reused buttons their clicks back
        G:Hide()
        return
    end
    local ok, added = pcall(AddToGossip, npcId)
    if ok and added then
        G:Hide()
    else
        ShowPanel(npcId)
    end
end

if GossipFrame then
    -- Next time the NPC greets the player again
    GossipFrame:HookScript("OnHide", function() G:Hide(); reply = nil end)
    local followsUpdate = type(GossipFrame.Update) == "function"
    if followsUpdate then hooksecurefunc(GossipFrame, "Update", OnGossipUpdate) end

    G:RegisterEvent("GOSSIP_SHOW")
    G:RegisterEvent("GOSSIP_CLOSED")
    G:SetScript("OnEvent", function(_, event)
        if event == "GOSSIP_CLOSED" then
            G:Hide()
            reply = nil
            return
        end
        -- Once Blizzard (or another addon) has drawn the gossip: no Update method to
        -- follow, or Blizzard's window was kept hidden because another addon shows gossip
        -- its own way, so our option goes in the panel instead
        C_Timer.After(0, function()
            if not followsUpdate then
                OnGossipUpdate()
            elseif not GossipFrame:IsShown() then
                local npcId = GossipNpcId()
                if InDialogueUI(npcId) then
                    if not targetNpc then G:Hide() end
                elseif HasOptions(npcId) then
                    ShowPanel(npcId)
                end
            end
        end)
    end)
end

-- A vendor with no gossip opens its merchant window straight away: the panel goes under it
local M = CreateFrame("Frame")
M:RegisterEvent("MERCHANT_SHOW")
M:RegisterEvent("MERCHANT_CLOSED")
pcall(M.RegisterEvent, M, "TRAINER_SHOW")
pcall(M.RegisterEvent, M, "TRAINER_CLOSED")
M:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_CLOSED" or event == "TRAINER_CLOSED" then
        if not (GossipFrame and GossipFrame:IsShown()) then
            G:Hide()
            reply = nil
        end
        return
    end
    if event ~= "MERCHANT_SHOW" and event ~= "TRAINER_SHOW" then return end
    C_Timer.After(0, function()
        local npcId = GossipNpcId()
        if HasOptions(npcId) and not (GossipFrame and GossipFrame:IsShown()) then ShowPanel(npcId) end
    end)
end)

-- =========================================================================
-- IN THE QUEST WINDOW
-- A quest giver with no gossip (many of the duel NPCs) opens the quest window instead.
-- On its greeting (the quest list), the NPC's line (npc.<npcId>.greet, then any answer)
-- goes under its greeting text and our options under the quests, as lines like theirs.
-- A single quest opened straight away has no greeting: the panel goes beside the window.
-- Either goes when the window closes.
-- =========================================================================
local questButtons = {}

local function HideQuestButtons()
    for _, b in ipairs(questButtons) do b:Hide() end
end

local function QuestGreetingShown()
    return QuestFrame and QuestFrame:IsShown() and QuestFrameGreetingPanel and QuestFrameGreetingPanel:IsShown()
        and GreetingText and QuestGreetingScrollChildFrame and true or false
end

-- An option line under the quests: our icon and the option's text, highlighted on mouseover
local function QuestButton(i)
    local b = questButtons[i]
    if b then return b end
    local parent = QuestGreetingScrollChildFrame
    b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 0, 0)
    b.icon:SetTexture(CARD_BACK_ICON)
    b.text = b:CreateFontString(nil, "OVERLAY", _G.QuestFontNormalSmall and "QuestFontNormalSmall" or "GameFontBlack")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
    b.text:SetPoint("RIGHT", 0, 0)
    b.text:SetJustifyH("LEFT")
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    questButtons[i] = b
    return b
end

local OPTION_H = 20   -- each option line, top to top

-- The NPC whose quest greeting has our lines in it, while it's up (nil otherwise), and
-- whether we're the ones setting GreetingText's text right now
local questGreetNpc, settingGreeting

-- Fills the greeting: base (the NPC's own text), our lines under it, then blank lines with
-- our options over them. The quest list hangs under the text, so it moves down to make room.
local function ApplyQuestGreeting(npcId, base)
    local text = base or ""
    local lines = {}
    local greet = DuelOf(npcId) and Loc:Get("npc." .. tostring(npcId) .. ".greet")
    if greet then lines[#lines + 1] = greet end
    local said = Said(npcId)
    if said then lines[#lines + 1] = said end
    if #lines > 0 then
        local extra = table.concat(lines, "\n\n")
        text = (text ~= "") and (text .. "\n\n" .. extra) or extra
    end

    local options = {}
    if GiftCardOf(npcId) and CanAsk(npcId) then options[#options + 1] = { "npc.ask", Ask } end
    if DuelOf(npcId) then options[#options + 1] = { "npc.duel", StartDuel } end

    -- Blank lines (" " so they count) until there's room for the options under the text
    settingGreeting = true
    GreetingText:SetText(text)
    local textH = GreetingText:GetStringHeight() or 0
    local need = #options * OPTION_H + 6
    local reserved, room = text, 0
    for _ = 1, 20 do
        if #options == 0 or room >= need then break end
        reserved = reserved .. "\n "
        GreetingText:SetText(reserved)
        room = (GreetingText:GetStringHeight() or 0) - textH
    end
    settingGreeting = false

    -- The option lines, in that room: the first just under the text, measured down from its
    -- top (so they can't land on the text whatever its height turns out to be)
    local child = QuestGreetingScrollChildFrame
    for i, opt in ipairs(options) do
        local b = QuestButton(i)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", GreetingText, "TOPLEFT", 0, -(textH + 6 + (i - 1) * OPTION_H))
        b:SetPoint("RIGHT", child, "RIGHT", -5, 0)
        b.text:SetText(L(opt[1]))
        b:SetScript("OnClick", opt[2])
        b:Show()
    end
    for i = #options + 1, #questButtons do questButtons[i]:Hide() end
end

-- Puts the NPC's line and our options into the quest window's greeting; returns true once
-- they're in (false: no greeting showing)
AddToQuestGreeting = function(npcId)
    if not (QuestGreetingShown() and HasOptions(npcId)) then return false end
    questGreetNpc = npcId
    ApplyQuestGreeting(npcId, (GetGreetingText and GetGreetingText()) or "")
    G:Hide()
    return true
end

-- The game sets the greeting text again after we've filled it (the panel shows or lays
-- itself out again a frame later), which wiped our lines and left the options over the
-- text. Whenever it does, ours go straight back in, before the quest list is laid out
-- under it.
if GreetingText then
    hooksecurefunc(GreetingText, "SetText", function(_, base)
        if settingGreeting or not questGreetNpc then return end
        if GossipNpcId() ~= questGreetNpc or not HasOptions(questGreetNpc) then
            questGreetNpc = nil
            HideQuestButtons()
            return
        end
        ApplyQuestGreeting(questGreetNpc, base)
    end)
end

local Q = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED" }) do
    pcall(Q.RegisterEvent, Q, event)
end
Q:SetScript("OnEvent", function(_, event)
    if event == "QUEST_FINISHED" then
        -- Blizzard's quest window going takes the panel with it (below); DialogueUI's
        -- doesn't tell us, so the panel goes when the quest does. (The next quest
        -- event brings it back.)
        if _G.DUIQuestFrame and not targetNpc and not (GossipFrame and GossipFrame:IsShown()) then
            G:Hide()
            reply = nil
        end
        return
    end
    C_Timer.After(0, function()
        if GossipFrame and GossipFrame:IsShown() then return end   -- a quest picked from gossip
        local npcId = GossipNpcId()
        if not HasOptions(npcId) then return end
        if DialogueUIFrame() and not (QuestFrame and QuestFrame:IsShown()) then
            -- DialogueUI shows the quest: a greeting has ours in it already, else the panel
            if InDialogueUI(npcId) then
                if not targetNpc then G:Hide() end
            else
                ShowPanel(npcId)
            end
            return
        end
        if not (QuestFrame and QuestFrame:IsShown()) then return end
        if event == "QUEST_GREETING" and AddToQuestGreeting(npcId) then return end
        HideQuestButtons()
        ShowPanel(npcId)
    end)
end)
if QuestFrameGreetingPanel then
    QuestFrameGreetingPanel:HookScript("OnHide", HideQuestButtons)
end
if QuestFrame then
    QuestFrame:HookScript("OnHide", function()
        questGreetNpc = nil
        HideQuestButtons()
        if not (GossipFrame and GossipFrame:IsShown()) then
            G:Hide()
            reply = nil
        end
    end)
end

-- =========================================================================
-- DIALOGUEUI
-- The DialogueUI addon hides Blizzard's gossip and quest windows and shows its own
-- (DUIQuestFrame). Once it has drawn an NPC's gossip or quest greeting, the NPC's line
-- (npc.<npcId>.greet for a duel NPC, then any answer) and our options go at the bottom
-- of it, as lines and buttons like its own. A single quest has no room for them: the
-- panel goes beside the window instead (IN THE QUEST WINDOW, above).
-- =========================================================================
local DUI_GAP = 16   -- between its last line or button and ours (its paragraph spacing)

-- Our option button, from DialogueUI's own pool (released with the rest when it redraws)
local function DialogueUIButton(f, label, onClick)
    local b = f:AcquireOptionButton()
    b.gossipOptionID = nil
    b.questID = nil
    b.type = "foreverCCG"   -- (not "gossip": greyed out with the rest once an option is picked)
    b.id = 0
    b.showIcon = true
    b.Icon:SetTexture(CARD_BACK_ICON)
    b.onClickFunc = function() onClick() end
    b.shouldShowUIOnClick = false
    if b.SetHotkey then b:SetHotkey(false) end
    if b.RemoveQuestTypeText then b:RemoveQuestTypeText() end
    b:SetButtonText(label, false)
    if b.SetButtonArt then b:SetButtonArt(0) end
    b:Enable()
    return b
end

-- Adds the NPC's line and our options under what DialogueUI has drawn
local function AddToDialogueUI(f)
    duiNpc = nil
    local npcId = GossipNpcId()
    if not HasOptions(npcId) then return end
    if not (f.optionButtonPool and f.fontStringPool and f.AcquireOptionButton and f.AcquireLeftFontString) then return end

    -- The lowest line or button in the window (with gossip history, the newest)
    local last, bottom
    local function Consider(obj)
        if obj:IsShown() then
            local b = obj:GetBottom()
            if b and (not bottom or b < bottom) then last, bottom = obj, b end
        end
    end
    f.fontStringPool:ProcessActiveObjects(Consider)
    f.optionButtonPool:ProcessActiveObjects(Consider)
    if not last then return end

    local lines = {}
    local greet = DuelOf(npcId) and Loc:Get("npc." .. tostring(npcId) .. ".greet")
    if greet then lines[#lines + 1] = greet end
    local said = Said(npcId)
    if said then lines[#lines + 1] = said end

    local options = {}
    if GiftCardOf(npcId) and CanAsk(npcId) then options[#options + 1] = { "npc.ask", Ask } end
    if DuelOf(npcId) then options[#options + 1] = { "npc.duel", StartDuel } end

    local anchor = last
    for _, line in ipairs(lines) do
        local fs = f:AcquireLeftFontString()
        fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -DUI_GAP)
        fs:SetPoint("RIGHT", last, "RIGHT", 0, 0)
        fs:SetText(line)
        anchor = fs
    end
    for i, opt in ipairs(options) do
        local b = DialogueUIButton(f, L(opt[1]), opt[2])
        b:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, (i == 1) and -DUI_GAP or 0)
        anchor = b
        if f.IndexGamePadObject then pcall(f.IndexGamePadObject, f, b) end
    end
    if anchor == last then return end

    -- Room to scroll down to them
    local added = bottom - (anchor:GetBottom() or bottom)
    if added > 0 and f.SetScrollRange then f:SetScrollRange((f.contentHeight or 0) + added) end
    duiNpc = npcId
    if not targetNpc then G:Hide() end
end

-- Draws DialogueUI's gossip or quest greeting again (after the NPC has answered), with
-- the answer in it. Returns true if it did.
RefreshDialogueUI = function(npcId)
    local f = DialogueUIFrame()
    if not (f and duiNpc == npcId) then return false end
    if f.handler == "HandleGossip" then
        -- Drawn fresh, not added under itself as the next page of the conversation
        local keep = f.keepGossipHistory
        f.keepGossipHistory = false
        local ok = pcall(f.HandleGossip, f)
        f.keepGossipHistory = keep
        return ok and duiNpc == npcId
    elseif f.handler == "HandleQuestGreeting" then
        local ok = pcall(f.HandleQuestGreeting, f)
        return ok and duiNpc == npcId
    end
    return false
end

-- Follows DialogueUI's drawing of gossip and quest greetings (each returns true when it shows them)
local function HookDialogueUI()
    local f = _G.DUIQuestFrame
    if not f or f.foreverCCGHooked or type(f.HandleGossip) ~= "function" then return end
    f.foreverCCGHooked = true
    for _, method in ipairs({ "HandleGossip", "HandleQuestGreeting" }) do
        local orig = f[method]
        if type(orig) == "function" then
            f[method] = function(self, ...)
                local shown = orig(self, ...)
                if shown then
                    local ok, err = pcall(AddToDialogueUI, self)
                    if not ok then duiNpc = nil; geterrorhandler()(err) end
                end
                return shown
            end
        end
    end
end

HookDialogueUI()
if not (_G.DUIQuestFrame and _G.DUIQuestFrame.foreverCCGHooked) then
    local D = CreateFrame("Frame")
    D:RegisterEvent("ADDON_LOADED")
    D:SetScript("OnEvent", function(self, _, name)
        if name ~= "DialogueUI" then return end
        HookDialogueUI()
        self:UnregisterAllEvents()
    end)
end

-- =========================================================================
-- TARGETED DUEL NPCS
-- A quest giver with no gossip of its own opens no window at all once its quests are done
-- (several duel NPCs), leaving nowhere to offer the duel. So while a duel NPC is targeted and
-- close enough to talk to, with none of their windows open, the panel shows their greeting and
-- the duel button on its own. Once the player closes it, starts the duel or opens one of the
-- NPC's windows (which offer the duel themselves), it stays away until they target someone else.
-- =========================================================================
local dismissedGuid   -- the targeted NPC the panel stays away from
local targetTicker

local function TargetGuid()
    local guid = UnitGUID("target")
    if not guid or IsSecret(guid) or type(guid) ~= "string" then return nil end
    return guid
end

local function TargetNpcId()
    local guid = TargetGuid()
    local id = guid and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    return id and tonumber(id)
end

DismissTarget = function()
    dismissedGuid = TargetGuid()
    if targetNpc then
        targetNpc = nil
        G:Hide()
    end
end

-- Whether a window an NPC opens is up (gossip, quests, a vendor, a trainer; DialogueUI's
-- in place of the first two)
local function NpcWindowOpen()
    for _, name in ipairs({ "GossipFrame", "QuestFrame", "MerchantFrame", "ClassTrainerFrame", "DUIQuestFrame" }) do
        local f = _G[name]
        if f and f:IsShown() then return true end
    end
    return false
end

-- Close enough to talk to (CheckInteractDistance can be off limits in combat: not then)
local function InTalkRange()
    if InCombatLockdown and InCombatLockdown() then return false end
    local ok, near = pcall(CheckInteractDistance, "target", 3)
    return ok and near and true or false
end

-- The panel waits until all that has held for TARGET_DELAY seconds, so it doesn't pop up the
-- moment a duel NPC is targeted (talking to them first offers the duel anyway)
local TARGET_DELAY = 1
local readySince   -- when the panel's conditions last started holding (GetTime)

local function UpdateTargetPanel()
    local npcId, guid = TargetNpcId(), TargetGuid()
    local show = npcId and DuelOf(npcId) and guid ~= dismissedGuid and not UnitIsDead("target")
        and not NpcWindowOpen() and not (TTS.Engine and TTS.Engine.inMatch) and InTalkRange()
    if show then
        if targetNpc == npcId and G:IsShown() then return end
        readySince = readySince or GetTime()
        if GetTime() - readySince >= TARGET_DELAY then ShowPanel(npcId, true) end
    else
        readySince = nil
        if targetNpc then
            targetNpc = nil
            G:Hide()
        end
    end
end

local T = CreateFrame("Frame")
T:RegisterEvent("PLAYER_TARGET_CHANGED")
for _, event in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
        "QUEST_COMPLETE", "MERCHANT_SHOW", "TRAINER_SHOW" }) do
    pcall(T.RegisterEvent, T, event)
end
T:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_TARGET_CHANGED" then
        dismissedGuid = nil
        readySince = nil
        if targetTicker then targetTicker:Cancel(); targetTicker = nil end
        -- Checked twice a second while a duel NPC is targeted, for walking in and out of range
        if DuelOf(TargetNpcId()) then targetTicker = C_Timer.NewTicker(0.5, UpdateTargetPanel) end
        UpdateTargetPanel()
        return
    end
    -- One of the targeted NPC's own windows opened: the duel is offered there
    local guid, npcGuid = TargetGuid(), UnitGUID("npc")
    if guid and npcGuid and not IsSecret(npcGuid) and npcGuid == guid then
        dismissedGuid = guid
        targetNpc = nil
    end
end)

-- =========================================================================
-- TOOLTIP ICON
-- Hovering an NPC that hands out gift cards adds a card-back icon line to its tooltip:
-- green while it has a card ready for the player, grey while they wait or have them all
-- (mobtip.gift.ready / .wait / .done).
-- =========================================================================
-- Whether an NPC has nothing for the player right now: a duel on its cooldown (or its
-- Settlement all collected), cards on their wait (or all given), and nothing else ready.
-- An NPC with neither (a trainer before it hands out cards) isn't waiting. For the card
-- NPC tracker's greyed-out icons (UI\NpcTracker.lua).
function TTS:NpcWaiting(npcId)
    local waiting = false
    local duel = DuelOf(npcId)
    if duel then
        local card = duel.reward and TTS.Cards[duel.reward]
        local done = card and (TTS:GetOwnedCopies(card) or 0) >= TTS:CardMaxCopies(card)
        if not done and TTS:EncounterCooldownLeft(duel) <= 0 then return false end
        waiting = true
    end
    if GiftCardOf(npcId) then
        if HasMoreToGive(npcId, true) then return false end
        waiting = true
    end
    return waiting
end

-- Whether an NPC has given the player everything it ever will: its duel's reward at full copies
-- and no gift card left to hand out, ever (not just a cooldown). False for an NPC that's
-- neither (a trainer: UI\NpcTracker.lua decides those). The tracker hides these NPCs' pins.
function TTS:NpcDone(npcId)
    local duel, gift = DuelOf(npcId), GiftCardOf(npcId)
    if not (duel or gift) then return false end
    if duel then
        local card = duel.reward and TTS.Cards[duel.reward]
        if not (card and (TTS:GetOwnedCopies(card) or 0) >= TTS:CardMaxCopies(card)) then return false end
    end
    if gift and HasMoreToGive(npcId) then return false end
    return true
end

local function AddGiftLine(tooltip)
    if tooltip ~= GameTooltip then return end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    if not ok or not unit or IsSecret(unit) then return end
    local okGuid, guid = pcall(UnitGUID, unit)
    if not okGuid or not guid or IsSecret(guid) or type(guid) ~= "string" then return end
    local id = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    local npcId = id and tonumber(id)

    -- A duel NPC: ready to play, waiting out the hour, or their Settlement all collected
    local duel = DuelOf(npcId)
    if duel then
        local card = duel.reward and TTS.Cards[duel.reward]
        local done = card and (TTS:GetOwnedCopies(card) or 0) >= TTS:CardMaxCopies(card)
        local dState = done and "done" or (TTS:EncounterCooldownLeft(duel) > 0 and "wait" or "ready")
        local ready = dState == "ready"
        tooltip:AddLine(string.format("|T%s:16:16|t %s", CARD_BACK_ICON, L("mobtip.duel." .. dState)),
            ready and 0.1 or 0.6, ready and 1 or 0.6, ready and 0.1 or 0.6)
        tooltip:Show()
    end
    if not GiftCardOf(npcId) then return end

    local state, r, g, b
    if HasMoreToGive(npcId, true) then
        state, r, g, b = "ready", 0.1, 1, 0.1
    elseif HasMoreToGive(npcId) then
        state, r, g, b = "wait", 0.6, 0.6, 0.6
    else
        state, r, g, b = "done", 0.6, 0.6, 0.6
    end
    tooltip:AddLine(string.format("|T%s:16:16|t %s", CARD_BACK_ICON, L("mobtip.gift." .. state)), r, g, b)
    tooltip:Show()
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, AddGiftLine)
else
    GameTooltip:HookScript("OnTooltipSetUnit", AddGiftLine)
end
