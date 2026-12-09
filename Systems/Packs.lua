--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
local L = TTS.L

-- =========================================================================
-- BOOSTER PACKS
-- Packs drop from final dungeon bosses (the Dungeons pack) and raid bosses (that raid's
-- pack). A pack holds PACK_SIZE denizens: the first RANDOM_SLOTS a zone denizen
-- (RANDOM_ZONE_CHANCE) or else a dungeon denizen (a raid pack: a dungeon or raid
-- denizen), the last GUARANTEED_SLOTS
-- always dungeon denizens (a raid pack: that raid's denizens). No card twice in a pack.
-- A raid with fewer denizens than its guaranteed slots fills the rest with dungeon ones.
-- Onyxia's Lair has one boss, so its guaranteed slots hold Dragonkin from anywhere, and its
-- last card has a small, growing chance of being Onyxia herself (CHASE CARDS, below).
-- Owned packs: TTS_Packs.owned[packKey] = count (account-wide, like the collection).
-- The opening itself is UI\PackOpener.lua, reached from the main window's Open Packs button.
-- Packs come from kills of boss cards flagged packDrop (AwardFromKill, below; plus the daily
-- dungeon pack, GiveDailyPack), from playing in
-- a prize tournament (AdminGrants.lua TTS:AwardTournamentPack), or from the developer's admin
-- addon (AdminGrants.lua PACK).
-- GRANTS_CARDS: opening a pack adds its cards to the collection (false: only shows them).
-- =========================================================================
local P = {}
TTS.Packs = P

P.PACK_SIZE = 5
P.GUARANTEED_SLOTS = 2
P.RANDOM_SLOTS = P.PACK_SIZE - P.GUARANTEED_SLOTS
P.GRANTS_CARDS = true
-- Chance of each random card being a zone denizen; otherwise it's a dungeon (or raid) one
P.RANDOM_ZONE_CHANCE = 0.75
-- Foil chance of each guaranteed card, in order (the pack's 4th card, then its 5th)
P.FOIL_CHANCE = { 0.05, 0.20 }
-- Foil chance of each random card (the pack's first three)
P.RANDOM_FOIL_CHANCE = 0.02
-- A rare spawn (card.rareSpawn) is this likely to be drawn as any other card of its pool
P.RARE_SPAWN_WEIGHT = 0.25

local TEX = "Interface\\AddOns\\ForeverCCG\\Textures\\Packs\\pack_%s_%s.png"

-- In the order the opener lists them. raid = the card.zone of that raid's denizens.
-- guaranteedType: the guaranteed slots hold denizens of this creature type, from any zone,
-- dungeon or raid, instead of that raid's.
-- chase = { cards, base, step }: packOnly cards, one of which can take the last slot (CHASE CARDS).
-- egg = { card, chance, per }: any card of the pack can be an egg instead (`chance` each; never
-- the chase card); every `per` eggs give another pack of the kind (EGGS, below).
-- disabled = true: listed as "Coming soon": not dropped (P:RollRaidBonus) or opened (the raid
-- packs, until their raids have cards). Remove it to switch a pack on.
P.TYPES = {
    { key = "dungeon" },
    -- 0.5% + 0.1% for each pack without an Onyxia: 36 packs on average for each one, half of
    -- players by the 33rd, nine in ten by the 63rd. Five colours of her (Cards\Bosses.lua).
    { key = "onyxia", raid = "Onyxia's Lair", guaranteedType = "Dragonkin",
        chase = { cards = { "BOSS36", "BOSS37", "BOSS38", "BOSS39", "BOSS40" }, base = 0.5, step = 0.1 },
        -- 10% a card: half an egg a pack, so a free pack about every 20
        egg = { card = "TOK20", chance = 0.10, per = 10 } },
    { key = "barrow", raid = "Barrow Deeps",  disabled = true },
    { key = "hyjal",  raid = "Hyjal Summit",  disabled = true },
}
P.BY_KEY = {}
local RAID_ZONES = {}
for _, t in ipairs(P.TYPES) do
    t.closed = TEX:format(t.key, "closed")
    t.ripped = TEX:format(t.key, "ripped")
    P.BY_KEY[t.key] = t
    if t.raid then RAID_ZONES[t.raid:lower()] = t.raid end
end

function P:Name(key)
    return L("packs.name." .. key)
end

-- A pack kind that can't be opened yet (P.TYPES disabled); it still drops and is collected
function P:IsDisabled(key)
    local t = self.BY_KEY[key]
    return t ~= nil and t.disabled == true
end

-- =========================================================================
-- CARD POOLS
-- A denizen that can come from a pack: the creatures that drop from kills
-- (BossTracker:BuildMobCardCache's rule) and the Collection Guide lists.
-- =========================================================================
local function IsRaidZone(zone)
    return zone ~= nil and RAID_ZONES[zone:lower()] ~= nil
end

local function IsDungeonZone(zone)
    return TTS.BossTracker and TTS.BossTracker.IsDungeonZone and TTS.BossTracker:IsDungeonZone(zone) or false
end

-- Never the cards earned some other way: solo encounter rewards (isReward), NPC gifts,
-- professions, prizes, the beta card, heroes, Settlements, tokens, death unlocks
local function Packable(card)
    if not (card.isMob and card.zone) or card.packOnly then return false end
    if card.isReward or card.isGift or card.isProfession or card.isPrize or card.isBeta or card.campaignPrize
        or card.isHero or card.isToken or card.unlockOnDeath or card.type == "Settlement" then
        return false
    end
    return TTS:GetOwnedCopies(card) ~= nil
end

-- "zone", "dungeon" or "raid" for a packable card
function P:KindOf(card)
    if IsRaidZone(card.zone) then return "raid" end
    if IsDungeonZone(card.zone) then return "dungeon" end
    return "zone"
end

-- The pools, built on first use (every card file has loaded by then):
-- zone, dungeon, instance (dungeon + every raid), raid[raid zone lowercase],
-- type[creature type] (from anywhere)
local pools
local function Pools()
    if pools then return pools end
    pools = { zone = {}, dungeon = {}, instance = {}, raid = {}, type = {} }
    local ids = {}
    for id in pairs(TTS.Cards or {}) do ids[#ids + 1] = id end
    table.sort(ids)   -- a fixed order, so the same random numbers give the same pack
    for _, id in ipairs(ids) do
        local card = TTS.Cards[id]
        if Packable(card) then
            local kind = P:KindOf(card)
            if kind == "raid" then
                local key = card.zone:lower()
                pools.raid[key] = pools.raid[key] or {}
                table.insert(pools.raid[key], card)
            else
                table.insert(pools[kind], card)
            end
            if kind ~= "zone" then table.insert(pools.instance, card) end
            if card.creatureType then
                pools.type[card.creatureType] = pools.type[card.creatureType] or {}
                table.insert(pools.type[card.creatureType], card)
            end
        end
    end
    return pools
end

-- A copy of one pool's cards ("zone" or "dungeon"), in a fixed order (the Endless draft,
-- Systems\Endless.lua)
function P:PoolCards(kind)
    local out = {}
    for _, card in ipairs(Pools()[kind] or {}) do out[#out + 1] = card end
    return out
end

-- Whether a card belongs to a raid (its zone is one of P.TYPES' raids)
function P:IsRaidCard(card)
    return card ~= nil and IsRaidZone(card.zone)
end

-- How likely a card is to be drawn against an ordinary one of its pool (rare spawns:
-- card.rareSpawn, in zones and dungeons alike, come up less often)
local function DrawWeight(card)
    return card.rareSpawn and P.RARE_SPAWN_WEIGHT or 1
end

-- A random card of `pool` not already in `taken` (nil when the pool has none left)
local function Draw(pool, taken)
    local left, total = {}, 0
    for _, card in ipairs(pool or {}) do
        if not taken[card.id] then
            left[#left + 1] = card
            total = total + DrawWeight(card)
        end
    end
    if #left == 0 then return nil end
    local roll = math.random() * total
    local card = left[#left]
    for _, c in ipairs(left) do
        roll = roll - DrawWeight(c)
        if roll < 0 then card = c; break end
    end
    taken[card.id] = true
    return card
end

-- =========================================================================
-- CHASE CARDS
-- A pack kind's chase cards (P.TYPES chase) come only from that pack's last slot: `base`%,
-- plus `step`% for every pack of the kind opened without one since one last turned up
-- (TTS_Packs.misses[packKey]). The card is one of those not yet owned in full, at random;
-- once every copy of every one is owned, one without its foil comes as its foil. With all
-- the foils owned too it stops, and the slot is an ordinary guaranteed one.
-- =========================================================================
local function ChaseMisses(key)
    local misses = type(TTS_Packs) == "table" and TTS_Packs.misses
    return math.max(0, tonumber(type(misses) == "table" and misses[key]) or 0)
end

-- The chase cards still to find for `key`, and whether they'd come as foils
local function ChaseNeeded(chase)
    local missing, noFoil = {}, {}
    for _, id in ipairs(chase.cards) do
        local card = TTS.Cards[id]
        if card then
            if (TTS:GetOwnedCopies(card) or 0) < TTS:CardMaxCopies(card) then
                missing[#missing + 1] = card
            elseif not TTS:HasFoil(id) then
                noFoil[#noFoil + 1] = card
            end
        end
    end
    if #missing > 0 then return missing, false end
    return noFoil, true
end

-- The chance (in %) of a chase card in the next pack of `key`, the cards it could be, and
-- whether it would come as its foil; nil when the pack has none, or there's nothing left
-- to chase
function P:ChaseChance(key)
    local t = self.BY_KEY[key]
    local chase = t and t.chase
    if not chase then return nil end
    local cards, asFoil = ChaseNeeded(chase)
    if #cards == 0 then return nil end
    return math.min(100, chase.base + chase.step * ChaseMisses(key)), cards, asFoil
end

-- Whether `card` is one of the chase cards of `key`
function P:IsChaseCard(key, card)
    local t = self.BY_KEY[key]
    for _, id in ipairs(t and t.chase and t.chase.cards or {}) do
        if card and card.id == id then return true end
    end
    return false
end

-- The card that owning all of `key`'s chase cards gives (a collectSet card: the rainbow
-- Onyxia), or nil; the pack window shows it as a preview (UI\PackOpener.lua)
function P:SetCard(key)
    local t = self.BY_KEY[key]
    if not (t and t.chase) then return nil end
    for _, card in pairs(TTS.Cards or {}) do
        if type(card) == "table" and type(card.collectSet) == "table"
            and self:IsChaseCard(key, TTS.Cards[card.collectSet[1]]) then
            return card
        end
    end
    return nil
end

-- The cards in a pack of `key`, in the order they come out:
-- { { card = card, kind = "zone"|"dungeon"|"raid", guaranteed = bool }, ... }
function P:Roll(key)
    local t = self.BY_KEY[key]
    if not t then return nil end
    local pp = Pools()
    local taken, out = {}, {}
    local rarePool = t.raid and pp.instance or pp.dungeon
    for _ = 1, self.RANDOM_SLOTS do
        -- Zone or rarer, then a card of that kind (the other kind if that ran out)
        local first, second = pp.zone, rarePool
        if math.random() >= self.RANDOM_ZONE_CHANCE then first, second = rarePool, pp.zone end
        local card = Draw(first, taken) or Draw(second, taken)
        if card then
            local foil = math.random() < self.RANDOM_FOIL_CHANCE
            out[#out + 1] = { card = card, kind = self:KindOf(card), foil = foil }
        end
    end
    local sure = t.guaranteedType and pp.type[t.guaranteedType] or (t.raid and pp.raid[t.raid:lower()])
    for g = 1, self.GUARANTEED_SLOTS do
        local card, sureFoil
        if g == self.GUARANTEED_SLOTS then
            local chance, chaseCards, asFoil = self:ChaseChance(key)
            if chance and math.random() * 100 < chance then
                card, sureFoil = chaseCards[math.random(#chaseCards)], asFoil
            end
        end
        card = card or (sure and Draw(sure, taken)) or Draw(pp.dungeon, taken)
        if card then
            local foil = sureFoil or math.random() < (self.FOIL_CHANCE[g] or 0)
            out[#out + 1] = { card = card, kind = self:KindOf(card), guaranteed = true, foil = foil }
        end
    end
    -- Eggs: any card but the chase card can be one instead
    local egg = t.egg and TTS.Cards[t.egg.card]
    if egg then
        for i, entry in ipairs(out) do
            if not self:IsChaseCard(key, entry.card) and math.random() < t.egg.chance then
                out[i] = { card = egg, kind = "egg", egg = true, guaranteed = entry.guaranteed }
            end
        end
    end
    return out
end

-- =========================================================================
-- EGGS (P.TYPES egg)
-- TTS_Packs.eggs[packKey] = eggs found towards the next pack (account-wide, like the packs)
-- =========================================================================
function P:EggCount(key)
    local eggs = type(TTS_Packs) == "table" and TTS_Packs.eggs
    return math.max(0, tonumber(type(eggs) == "table" and eggs[key]) or 0)
end

-- Puts a pack's eggs towards the next pack: entry.eggCount is the count after that egg
-- (0 when it completed a set), entry.eggPack true when it gave a pack
function P:AddEggs(key, contents)
    local t = self.BY_KEY[key]
    if not (t and t.egg) then return end
    local n = self:EggCount(key)
    local packs = 0
    for _, entry in ipairs(contents or {}) do
        if entry.egg then
            n = n + 1
            if n >= t.egg.per then
                n, packs = 0, packs + 1
                entry.eggPack = true
            end
            entry.eggCount = n
        end
    end
    if type(TTS_Packs) ~= "table" then TTS_Packs = {} end
    if type(TTS_Packs.eggs) ~= "table" then TTS_Packs.eggs = {} end
    TTS_Packs.eggs[key] = n
    if packs > 0 then self:Add(key, packs) end
end

-- =========================================================================
-- OWNED PACKS
-- =========================================================================
local function Store()
    if type(TTS_Packs) ~= "table" then TTS_Packs = {} end
    if type(TTS_Packs.owned) ~= "table" then TTS_Packs.owned = {} end
    return TTS_Packs
end

-- The pack count changed: the opener (its onChange) and the main window's button follow
local function Changed()
    if P.onChange then P.onChange() end
    if TTS.MainFrame and TTS.MainFrame.RefreshPacksButton then
        TTS.MainFrame:RefreshPacksButton()
    end
end

function P:Count(key)
    return math.max(0, tonumber(Store().owned[key]) or 0)
end

-- (disabled kinds left out: they can't be opened)
function P:Total()
    local n = 0
    for _, t in ipairs(self.TYPES) do if not t.disabled then n = n + self:Count(t.key) end end
    return n
end

function P:Add(key, n)
    if not self.BY_KEY[key] then return false end
    local owned = Store().owned
    owned[key] = math.max(0, self:Count(key) + (n or 1))
    Changed()
    return true
end

-- Takes one pack of `key` and returns its rolled contents, or nil when there's none to open
function P:Open(key)
    if not self.BY_KEY[key] or self:IsDisabled(key) then return nil end
    if self:Count(key) < 1 then return nil end
    local chasing = self:ChaseChance(key)
    local contents = self:Roll(key)
    if chasing then
        local misses = ChaseMisses(key) + 1
        for _, entry in ipairs(contents) do
            if self:IsChaseCard(key, entry.card) then misses = 0 end
        end
        local store = Store()
        if type(store.misses) ~= "table" then store.misses = {} end
        store.misses[key] = misses
    end
    self:Add(key, -1)
    self:AddEggs(key, contents)
    -- What the player had before (the opener's "New!"), then the cards go in at once, so
    -- closing the window before turning them all over loses nothing
    for _, entry in ipairs(contents) do
        if not entry.egg then entry.ownedBefore = TTS:GetOwnedCopies(entry.card) or 0 end
    end
    if self.GRANTS_CARDS then self:Grant(contents) end
    return contents
end

-- Adds a pack's cards to the collection: each is a sure copy, up to the card's most
-- (TTS:CardMaxCopies), kept where kills keep theirs (TTS_KilledBosses); one more than that
-- gives nothing. A foil pull gives the card's foil too (TTS_FoilCards, as
-- BossTracker:RollFoil keeps it). entry.gained / entry.foilGained say what was new.
function P:Grant(contents)
    TTS_KilledBosses = TTS_KilledBosses or {}
    for _, entry in ipairs(contents or {}) do
        if not entry.egg then   -- (an egg counts towards a pack instead: P:AddEggs)
            local card = entry.card
            local id = card.id
            local max = TTS.CardMaxCopies and TTS:CardMaxCopies(card) or 4
            local have = tonumber(TTS_KilledBosses[id]) or 0
            if have < max then
                TTS_KilledBosses[id] = have + 1
                entry.gained = true
                TTS:MarkCardNew(id)
            end
            if entry.foil then
                TTS_FoilCards = TTS_FoilCards or {}
                entry.foilGained = not TTS_FoilCards[id]
                TTS_FoilCards[id] = true
            end
        end
    end
    -- (the pack window holds it back until the pack's cards are all turned over, so the set's
    -- pop-up doesn't give away the card that completed it: P.holdSets, UI\PackOpener.lua)
    if not P.holdSets then P:CheckSets() end
    local DB = TTS.DeckBuilderFrame
    if DB and DB:IsShown() and DB.RefreshAll then DB:RefreshAll() end
end

local function Say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFFD200[TTSE]|r " .. msg)
end

-- =========================================================================
-- COMPLETED SETS
-- A card with collectSet = { ids } (the rainbow Onyxia, Cards\Bosses.lua) is given, every
-- copy of it at once, as soon as the collection owns a copy of each card in its set: with
-- its pop-up (UI\CardToast.lua) and a line in chat. Checked after a pack's cards go in
-- (P:Grant) and at login (a set completed some other way, or before the card existed).
-- =========================================================================
function P:CheckSets()
    TTS_KilledBosses = TTS_KilledBosses or {}
    for _, card in pairs(TTS.Cards or {}) do
        if type(card) == "table" and type(card.collectSet) == "table" then
            local max = TTS.CardMaxCopies and TTS:CardMaxCopies(card) or 1
            local complete = (tonumber(TTS_KilledBosses[card.id]) or 0) < max
            for _, id in ipairs(card.collectSet) do
                local c = TTS.Cards[id]
                if not (c and (TTS:GetOwnedCopies(c) or 0) > 0) then complete = false; break end
            end
            if complete then
                TTS_KilledBosses[card.id] = max
                if TTS.MarkCardNew then TTS:MarkCardNew(card.id) end
                local link = TTS.CardLink and TTS:CardLink(card.id, card.alwaysFoil) or TTS:CardName(card)
                Say(L("packs.setComplete", link))
                if TTS.CardToast then TTS.CardToast:OnCopy(card, max) end
            end
        end
    end
end

-- =========================================================================
-- PACKS FROM KILLS
-- A boss card flagged packDrop = "<pack key>" (Cards\Bosses.lua) gives one pack of that
-- kind each time the collection credits its kill (BossTracker:RecordMobKill), as long as
-- the boss would give XP: not grey to you. Its level is read from the dead unit (target,
-- mouseover, a nameplate or a boss frame), or remembered from the last time one of those
-- showed it (levelByNpc). Instances often hide it from add-ons, so failing both, the boss's
-- known level (BOSS_LEVEL) is used. Only a boss missing from all three gives the pack.
-- =========================================================================
local levelByNpc = {}      -- npc id -> level, for the packDrop bosses seen this session
local dropNpcs             -- npc ids of the packDrop bosses (built on first use)

-- npc id -> level of each packDrop boss, for when the game won't show it. Wowhead Forever's
-- levels (2026-11-23); Wowhead gives none for Balnazzar (classic's 62) or the Forever-only
-- bosses, which get the top of their instance's level range (OpenMap's Places.lua).
-- A new packDrop boss needs adding here, or its kills always give a pack.
local BOSS_LEVEL = {
    [11519] = 16,  -- Bazzalan (Ragefire Chasm)
    [639]   = 21,  -- Edwin VanCleef
    [3654]  = 22,  -- Mutanus the Devourer
    [4275]  = 26,  -- Archmage Arugal
    [4829]  = 28,  -- Aku'mai
    [1716]  = 29,  -- Bazil Thredd
    [7800]  = 34,  -- Mekgineer Thermaplugg
    [4421]  = 33,  -- Charlga Razorflank
    [4543]  = 34,  -- Bloodmage Thalnos
    [6487]  = 37,  -- Arcanist Doan
    [3975]  = 40,  -- Herod
    [3977]  = 42,  -- High Inquisitor Whitemane
    [7358]  = 41,  -- Amnennar the Coldbringer
    [2748]  = 47,  -- Archaedas
    [7267]  = 48,  -- Chief Ukorz Sandscalp
    [12201] = 51,  -- Princess Theradras
    [5709]  = 55,  -- Shade of Eranikus
    [9019]  = 59,  -- Emperor Dagran Thaurissan
    [9568]  = 60,  -- Overlord Wyrmthalak
    [10363] = 63,  -- General Drakkisath ("??")
    [11492] = 58,  -- Alzzin the Wildshaper
    [11486] = 61,  -- Prince Tortheldrin
    [11501] = 62,  -- King Gordok
    [1853]  = 61,  -- Darkmaster Gandling
    [10440] = 62,  -- Baron Rivendare
    [10813] = 62,  -- Balnazzar
    [261319] = 20, -- Durgen Dirgehammer (The Hall of Thanes 13-20)
    [250657] = 22, -- Rath'mael (Ruins of Lordaeron 15-22)
    [260326] = 33, -- Relic Guardian (Excavation Site 26-33)
    [246020] = 35, -- Shade of the Archmage (City of Dalaran 28-35)
    [260243] = 42, -- Min'loth the Serpent (The Drowned City 35-42)
    [258968] = 47, -- Overlord Mugg (Krol'dok Stronghold 40-47)
    [255702] = 55, -- Blazeroar (Alcaz Prison 48-55)
    [247234] = 60, -- Varrox Bleakhoof (Blackmaw Hold 55-60)
    [261809] = 60, -- Nanaya (Shaper's Terrace 58-60)
    [10184] = 63,  -- Onyxia ("??")
}

local function Secret(v) return issecretvalue and issecretvalue(v) or false end

local function NpcIdOf(guid)
    if type(guid) ~= "string" or Secret(guid) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end

local function DropNpcs()
    if dropNpcs then return dropNpcs end
    dropNpcs = {}
    for _, card in pairs(TTS.Cards or {}) do
        if card.packDrop then
            local id = card.dropsFrom and card.dropsFrom.npcId or card.npcId
            if id then dropNpcs[id] = true end
        end
    end
    return dropNpcs
end

-- The level a unit shows (-1 = "??", a boss far above you), remembered for packDrop bosses
local function NoteUnit(unit)
    local okG, guid = pcall(UnitGUID, unit)
    if not okG or not guid or Secret(guid) then return nil, nil end
    local okL, level = pcall(UnitLevel, unit)
    if not okL or Secret(level) or type(level) ~= "number" or level == 0 then return guid, nil end
    local id = NpcIdOf(guid)
    if id and DropNpcs()[id] then levelByNpc[id] = level end
    return guid, level
end

local LOOK_UNITS = { "target", "focus", "mouseover", "boss1", "boss2", "boss3", "boss4", "boss5" }

-- The killed boss's level: as shown, as last seen, or as known (BOSS_LEVEL); nil if none
local function BossLevel(card, guid)
    if guid and not Secret(guid) then
        local units = {}
        if UnitTokenFromGUID then
            local ok, unit = pcall(UnitTokenFromGUID, guid)
            if ok and unit then units[1] = unit end
        end
        for _, u in ipairs(LOOK_UNITS) do units[#units + 1] = u end
        for _, unit in ipairs(units) do
            local seen, level = NoteUnit(unit)
            if seen == guid and level then return level end
        end
    end
    local id = NpcIdOf(guid) or (card.dropsFrom and card.dropsFrom.npcId) or card.npcId
    if not id then return nil end
    return levelByNpc[id] or BOSS_LEVEL[id]
end

-- The highest level that's grey to a player of `pl` (the classic XP rule)
local function GreyLevel(pl)
    if pl <= 5 then return 0 end
    if pl <= 39 then return pl - math.floor(pl / 10) - 5 end
    if pl <= 59 then return pl - math.floor(pl / 5) - 1 end
    return pl - 9
end

local function PlayerLevel()
    local ok, pl = pcall(UnitLevel, "player")
    return (ok and type(pl) == "number" and not Secret(pl)) and pl or nil
end

local function IsGrey(level)
    if level < 0 then return false end   -- "??": far above you
    local pl = PlayerLevel()
    return pl ~= nil and level <= GreyLevel(pl)
end

-- `n` packs (default 1) of `key`, told in chat as coming from `from` (a boss's name, a
-- tournament's name). Every Dungeons pack given this way, whatever gives it (a final boss,
-- the daily kill bonus, the Daily Challenge, the Eternity Draft, a tournament), rolls for a
-- bonus raid pack too (P:RollRaidBonus). (Admin grants and the one-off gifts use P:Add.)
function P:Give(key, from, n)
    n = n or 1
    if not self:Add(key, n) then return false end
    local name = "|cFFFFD200" .. self:Name(key) .. "|r"
    Say(n > 1 and L("packs.gainedN", n, name, from or "") or L("packs.gained", name, from or ""))
    if TTS.Sound and TTS.Sound.PlayUI then TTS.Sound:PlayUI("packOpen") end
    self:RollRaidBonus(key, from, n)
    return true
end

-- RAID_PACK_CHANCE for each Dungeons pack gained: a raid pack as well, picked from the raid
-- packs that can be opened. Any other kind of pack comes alone.
P.RAID_PACK_CHANCE = 0.05

function P:RollRaidBonus(key, from, n)
    if key ~= "dungeon" then return end
    local raids = {}
    for _, t in ipairs(self.TYPES) do
        if t.raid and not t.disabled then raids[#raids + 1] = t.key end
    end
    if #raids == 0 then return end
    local won = {}   -- raid key -> packs won
    for _ = 1, n or 1 do
        if math.random() < self.RAID_PACK_CHANCE then
            local k = raids[math.random(#raids)]
            won[k] = (won[k] or 0) + 1
        end
    end
    for k, count in pairs(won) do self:Give(k, from, count) end
end

-- (card.packCount: packs a kill gives, default 1; Onyxia gives 2)
local function GivePack(key, card)
    P:Give(key, TTS:CardName(card) or card.name or "", tonumber(card.packCount) or 1)
end

-- =========================================================================
-- WELCOME PACK (1.3): a free Dungeons pack for every account that had collected at least
-- one card before booster packs came in. Decided once, on the first load with packs
-- (TTS_Packs.welcomePack: true = given, false = not due); DataStamp.lua's ADDON_LOADED
-- runs first, so a cleared collection doesn't count. The What's New pages say so
-- (QuickStart.lua, wn13.1.textGift) when this account got one.
-- =========================================================================
local WELCOME_PACK = "dungeon"

local function HadCollection()
    for _, v in pairs(TTS_KilledBosses or {}) do
        if v == true or (tonumber(v) or 0) > 0 then return true end
    end
    return false
end

function P:GotWelcomePack()
    return type(TTS_Packs) == "table" and TTS_Packs.welcomePack == true
end

-- =========================================================================
-- ONYXIA GIFT (1.5): a free Onyxia's Lair pack for every account that had the add-on before
-- 1.5. Decided once, on the first load of 1.5 (TTS_Packs.onyxiaGift: true = given, false =
-- not due). Had it before: saved data signed at a logout (DataStamp.lua's TTS_DataStamp.sig),
-- a welcome pack decided (1.3 on), or a collection. Read before the welcome pack is decided
-- below, which would otherwise make a new 1.5 player look like an old one.
-- =========================================================================
local ONYXIA_GIFT = "onyxia"

local function HadAddonBefore(store)
    return store.welcomePack ~= nil or HadCollection()
        or (type(TTS_DataStamp) == "table" and TTS_DataStamp.sig ~= nil)
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self, event, name)
        if name ~= "ForeverCCG" then return end
        self:UnregisterEvent("ADDON_LOADED")
        local store = Store()
        local gifts = {}   -- the pack keys given now, told in chat
        if store.onyxiaGift == nil then
            store.onyxiaGift = HadAddonBefore(store)
            if store.onyxiaGift then
                store.owned[ONYXIA_GIFT] = P:Count(ONYXIA_GIFT) + 1
                gifts[#gifts + 1] = { key = ONYXIA_GIFT, msg = "packs.onyxiaGift" }
            end
        end
        if store.welcomePack == nil then
            store.welcomePack = HadCollection()
            if store.welcomePack then
                store.owned[WELCOME_PACK] = P:Count(WELCOME_PACK) + 1
                gifts[#gifts + 1] = { key = WELCOME_PACK, msg = "packs.welcome" }
            end
        end
        if #gifts == 0 then return end
        -- (told in chat once the world is up: lines printed at load can be lost)
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:SetScript("OnEvent", function(s)
            s:UnregisterEvent("PLAYER_ENTERING_WORLD")
            TTS:SafeAfter(5, function()
                for _, g in ipairs(gifts) do
                    Say(L(g.msg, "|cFFFFD200" .. P:Name(g.key) .. "|r"))
                end
                Changed()
            end)
        end)
    end)
end

-- Sets completed while away (COMPLETED SETS), once the world is up so the chat line shows
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        TTS:SafeAfter(6, function() P:CheckSets() end)
    end)
end

local function NoPack(card)
    Say("|cFF8A8A8A" .. L("packs.tooLow", TTS:CardName(card) or card.name or "") .. "|r")
end

-- =========================================================================
-- DAILY DUNGEON PACK: the first final dungeon boss (packDrop = DAILY_PACK) killed each day
-- gives one more Dungeons pack, grey or not, on top of its usual one. Once a day per account
-- (TTS_Packs.dailyDay), resetting at local midnight as the campfire does (Campfire.lua).
-- =========================================================================
local DAILY_PACK = "dungeon"

local function Today()
    return date("%Y-%m-%d", (GetServerTime and GetServerTime()) or time())
end

-- Seconds until the daily pack can be had again (local midnight) once today's is had; nil
-- while it's still to be had (the minimap tooltip, MinimapButton.lua)
function P:DailyCooldownLeft()
    if Store().dailyDay ~= Today() then return nil end
    local now = (GetServerTime and GetServerTime()) or time()
    local t = date("*t", now)
    t.day, t.hour, t.min, t.sec = t.day + 1, 0, 0, 0
    return math.max(0, time(t) - now)
end

local function GiveDailyPack(key, card)
    if key ~= DAILY_PACK then return end
    local store, today = Store(), Today()
    if store.dailyDay == today then return end
    if not P:Add(key, 1) then return end
    store.dailyDay = today
    local from = TTS:CardName(card) or card.name or ""
    Say(L("packs.daily", "|cFFFFD200" .. P:Name(key) .. "|r", from))
    if TTS.Sound and TTS.Sound.PlayUI then TTS.Sound:PlayUI("packOpen") end
    P:RollRaidBonus(key, from, 1)
end

function P:AwardFromKill(card, guid)
    local key = card and card.packDrop
    if not (key and self.BY_KEY[key]) then return end
    -- A grey level refuses the pack. Inside instances the client often hides unit levels from
    -- add-ons, so BossLevel falls back to the boss's known level
    local level = BossLevel(card, guid)
    if level and IsGrey(level) then NoPack(card) else GivePack(key, card) end
    GiveDailyPack(key, card)
end

-- =========================================================================
-- DRAGONKIN PACKS: any Dragonkin killed (a card's creature or not) has DRAGONKIN_PACK_CHANCE
-- to give an Onyxia's Lair pack. A kill only gives its GUID (or, in instances, sometimes just a
-- name), so a creature's type is known from its card (creatureType) or from having seen it as
-- a unit (target, focus, mouseover, nameplate, boss frame) this session: by npc id, as every
-- creature of an npc id is the same type. BossTracker calls RollDragonkin once per credited kill.
-- =========================================================================
P.DRAGONKIN_PACK_CHANCE = 0.001   -- 0.1%
local DRAGONKIN_PACK = "onyxia"
local DRAGONKIN_TYPE_ID = 2       -- CreatureType.db2: Dragonkin

local dragonkinNpcs = {}          -- npc id -> its name, for Dragonkin seen this session
local dragonkinName
local function DragonkinTypeName()
    if dragonkinName then return dragonkinName end
    local ok, info = pcall(function()
        return C_CreatureInfo and C_CreatureInfo.GetCreatureTypeInfo and C_CreatureInfo.GetCreatureTypeInfo(DRAGONKIN_TYPE_ID)
    end)
    dragonkinName = (ok and type(info) == "table" and type(info.name) == "string" and info.name) or "Dragonkin"
    return dragonkinName
end

local function NoteDragonkin(unit, guid)
    if not UnitCreatureType then return end
    local okT, kind = pcall(UnitCreatureType, unit)
    if not okT or Secret(kind) or type(kind) ~= "string" then return end
    if kind ~= DragonkinTypeName() and kind ~= "Dragonkin" then return end
    local id = NpcIdOf(guid)
    if not id then return end
    local okN, name = pcall(UnitName, unit)
    dragonkinNpcs[id] = (okN and type(name) == "string" and not Secret(name)) and name or true
end

-- card: the card credited for the kill, if any; guid: the creature killed, when readable
function P:RollDragonkin(card, guid)
    local id = NpcIdOf(guid)
    local seen = id and dragonkinNpcs[id]
    local isCard = card and card.creatureType == "Dragonkin"
    if not (seen or isCard) then return end
    if not self.BY_KEY[DRAGONKIN_PACK] or self:IsDisabled(DRAGONKIN_PACK) then return end
    if math.random() >= self.DRAGONKIN_PACK_CHANCE then return end
    local from = (isCard and (TTS:CardName(card) or card.name)) or (type(seen) == "string" and seen) or DragonkinTypeName()
    self:Give(DRAGONKIN_PACK, from)
end

-- Bosses' levels as they show up (and Dragonkin, for RollDragonkin)
local watcher = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "NAME_PLATE_UNIT_ADDED", "INSTANCE_ENCOUNTER_ENGAGE_UNIT" }) do
    pcall(watcher.RegisterEvent, watcher, event)
end
local function Note(unit)
    local guid = NoteUnit(unit)
    if guid then NoteDragonkin(unit, guid) end
end
watcher:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_TARGET_CHANGED" then
        Note("target")
    elseif event == "PLAYER_FOCUS_CHANGED" then
        Note("focus")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        Note("mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if type(arg1) == "string" and not Secret(arg1) then Note(arg1) end
    elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        for i = 1, 5 do Note("boss" .. i) end
    end
end)

-- =========================================================================
-- /tragic pack: the window; list (packs owned); roll <type> (a pack's contents printed to
-- chat, nothing given). Packs are only given by kills and by the developer's admin addon
-- (ForeverCCG_Admin, AdminGrants.lua PACK).
-- =========================================================================

local function KeyFrom(word)
    if not word then return nil end
    word = word:lower()
    if P.BY_KEY[word] then return word end
    for _, t in ipairs(P.TYPES) do
        if t.key:sub(1, #word) == word then return t.key end
    end
    return nil
end

function P:SlashCommand(args)
    local sub, a = (args or ""):lower():match("^(%S*)%s*(%S*)")
    if sub == "" then
        if TTS.PackOpener then TTS.PackOpener:Toggle() end
        return
    end
    if sub == "list" then
        local parts = {}
        for _, t in ipairs(self.TYPES) do parts[#parts + 1] = t.key .. " x" .. self:Count(t.key) end
        Say(L("packs.cmd.owned") .. " " .. table.concat(parts, ", "))
        return
    end
    if sub == "roll" then
        -- Prints a pack's contents to chat, no window
        local key = KeyFrom(a) or "dungeon"
        Say(self:Name(key) .. ":")
        for i, entry in ipairs(self:Roll(key) or {}) do
            Say(("  %d. %s (%s%s)"):format(i, TTS:CardName(entry.card) or entry.card.name,
                L("packs.kind." .. entry.kind), entry.guaranteed and ", " .. L("packs.guaranteed") or "")
                .. (entry.foil and " |cFFFF80FF" .. L("packs.foil") .. "|r" or ""))
        end
    else
        Say(L("packs.cmd.help"))
    end
end
