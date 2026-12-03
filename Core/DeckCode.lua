--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
]]
TTS = TTS or {}
TTS.DeckCode = TTS.DeckCode or {}
local DC = TTS.DeckCode

-- =========================================================================
-- DECK CODES
-- A deck as a short line of text that anyone can read (unlike a collection code, which is
-- bound to its account): UI\DeckViewer.lua links it in chat and imports it.
--   tag  = "[Forever CCG deck: <name> #<code>]"
--   code = version (1 character) .. each card (4 characters) .. checksum (3 characters)
-- A chat message holds 255 bytes, so 4 characters a card lets any deck fit in one. The
-- alphabet is digits and consonants: with no vowels, the chat language filter finds no words
-- to blank out, and nothing in a code is special to chat or to Discord.
--
-- A card and its copies are one number, from ranges laid end to end:
--   ids of 3 letters and 2 digits (ELW03)     x 4 copies
--   Settlements (STL_ELW)                     x 4
--   the basic Prayers                         x 50
--   LONG_PREFIX and 2 digits (CRIT01)         x 4, with room for LONG_ROOM prefixes
--   SINGLE, ids of their own (HERO)           x 4
-- Codes must mean the same in every version: never change PRAYERS, and only add to the END of
-- LONG_PREFIX and SINGLE. A new card with any other kind of id needs its prefix (or itself)
-- added there, or it's left out of codes.
-- =========================================================================
local VERSION = "1"
local ALPHABET = "0123456789BCDFGHJKLMNPQRSTVWXYZbcdfghjklmnpqrstvwxyz"
local BASE = #ALPHABET   -- 52
local CARD_LEN, SUM_LEN = 4, 3
local SUM_MOD = BASE ^ SUM_LEN

local PRAYERS = { "W01", "U01", "B01", "R01", "G01" }
local LONG_PREFIX = { "CRIT", "BOSS", "GEAR", "ARMR" }
local SINGLE = { "HERO", "LEEROY", "BIGGLES", "BUGREPORTER" }
local LONG_ROOM = 100

local LETTERS3 = 26 ^ 3
local COPIES, PRAYER_COPIES = 4, 50
local MAX_CARDS = 100   -- more than this isn't a deck

local SETTLEMENTS_AT = LETTERS3 * 100 * COPIES
local PRAYERS_AT     = SETTLEMENTS_AT + LETTERS3 * COPIES
local LONG_AT        = PRAYERS_AT + #PRAYERS * PRAYER_COPIES
local SINGLE_AT      = LONG_AT + LONG_ROOM * 100 * COPIES

local VALUE = {}
for i = 1, BASE do VALUE[ALPHABET:byte(i)] = i - 1 end

local function IndexOf(list)
    local t = {}
    for i, v in ipairs(list) do t[v] = i - 1 end
    return t
end
local PRAYER_INDEX, LONG_INDEX, SINGLE_INDEX = IndexOf(PRAYERS), IndexOf(LONG_PREFIX), IndexOf(SINGLE)

local function ToText(n, len)
    local out = {}
    for i = len, 1, -1 do
        local v = n % BASE
        out[i] = ALPHABET:sub(v + 1, v + 1)
        n = (n - v) / BASE
    end
    return table.concat(out)
end

-- nil if a character isn't in the alphabet
local function FromText(s)
    local n = 0
    for i = 1, #s do
        local v = VALUE[s:byte(i)]
        if not v then return nil end
        n = n * BASE + v
    end
    return n
end

local function Letters(s)
    local a, b, c = s:byte(1, 3)
    return ((a - 65) * 26 + (b - 65)) * 26 + (c - 65)
end

local function FromLetters(n)
    return string.char(65 + math.floor(n / 676), 65 + math.floor(n / 26) % 26, 65 + n % 26)
end

local function Checksum(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
    return h % SUM_MOD
end

-- The number a card's first copy has, and how many copies one number can say
local function CardBase(id)
    if PRAYER_INDEX[id] then return PRAYERS_AT + PRAYER_INDEX[id] * PRAYER_COPIES, PRAYER_COPIES end
    if SINGLE_INDEX[id] then return SINGLE_AT + SINGLE_INDEX[id] * COPIES, COPIES end
    local letters, digits = id:match("^(%u%u%u)(%d%d)$")
    if letters then return (Letters(letters) * 100 + tonumber(digits)) * COPIES, COPIES end
    letters = id:match("^STL_(%u%u%u)$")
    if letters then return SETTLEMENTS_AT + Letters(letters) * COPIES, COPIES end
    letters, digits = id:match("^(%u+)(%d%d)$")
    if letters and LONG_INDEX[letters] then
        return LONG_AT + (LONG_INDEX[letters] * 100 + tonumber(digits)) * COPIES, COPIES
    end
    return nil
end

-- The card id (nil: one only a newer version knows) and copies a number stands for
local function ReadCard(n)
    if n >= PRAYERS_AT and n < LONG_AT then
        n = n - PRAYERS_AT
        return PRAYERS[math.floor(n / PRAYER_COPIES) + 1], n % PRAYER_COPIES + 1
    end
    local start = (n >= SINGLE_AT and SINGLE_AT) or (n >= LONG_AT and LONG_AT)
        or (n >= SETTLEMENTS_AT and SETTLEMENTS_AT) or 0
    n = n - start
    local copies, index, id = n % COPIES + 1, math.floor(n / COPIES), nil
    if start == SINGLE_AT then
        id = SINGLE[index + 1]
    elseif start == LONG_AT then
        local prefix = LONG_PREFIX[math.floor(index / 100) + 1]
        id = prefix and string.format("%s%02d", prefix, index % 100)
    elseif start == SETTLEMENTS_AT then
        id = "STL_" .. FromLetters(index)
    else
        id = string.format("%s%02d", FromLetters(math.floor(index / 100)), index % 100)
    end
    return id, copies
end

-- A card a deck can hold: not a token, nor an opponent's hero
local function DeckCard(id)
    local card = id and TTS.Cards and TTS.Cards[id]
    return card and not card.isToken and not card.notCollectible and card or nil
end

-- cards = { [card id] = copies } as a code, or nil if it holds none. The same cards always
-- give the same code.
function DC:Encode(cards)
    local numbers = {}
    for id, count in pairs(cards or {}) do
        local base, most
        if DeckCard(id) then base, most = CardBase(id) end
        while base and count > 0 do
            local n = math.min(count, most)
            numbers[#numbers + 1] = base + n - 1
            count = count - n
        end
    end
    if #numbers == 0 then return nil end
    table.sort(numbers)
    local out = { VERSION }
    for _, n in ipairs(numbers) do out[#out + 1] = ToText(n, CARD_LEN) end
    local body = table.concat(out)
    return body .. ToText(Checksum(body), SUM_LEN)
end

-- A code's cards, and how many of its copies are of cards this version doesn't have.
-- nil if it isn't a deck code (or lost a piece on the way).
function DC:Decode(code)
    if type(code) ~= "string" or code:sub(1, #VERSION) ~= VERSION then return nil end
    local size = #code - #VERSION - SUM_LEN
    if size < CARD_LEN or size % CARD_LEN ~= 0 or size > MAX_CARDS * CARD_LEN then return nil end
    local body = code:sub(1, -SUM_LEN - 1)
    if FromText(code:sub(-SUM_LEN)) ~= Checksum(body) then return nil end
    local cards, unknown, total = {}, 0, 0
    for pos = #VERSION + 1, #body, CARD_LEN do
        local n = FromText(body:sub(pos, pos + CARD_LEN - 1))
        if not n then return nil end
        local id, copies = ReadCard(n)
        total = total + copies
        if DeckCard(id) then
            cards[id] = (cards[id] or 0) + copies
        else
            unknown = unknown + copies
        end
    end
    if total > MAX_CARDS then return nil end
    return cards, unknown
end

-- =========================================================================
-- TAGS
-- =========================================================================
DC.TAG_START = "[Forever CCG deck: "   -- (plain, for a quick look)
DC.TAG_PATTERN = "%[Forever CCG deck: ([^%]]-) ?#(%w+)%]"

-- A deck name with nothing in it that would break a tag or a link
function DC:CleanName(name)
    return (tostring(name or ""):gsub("[%[%]|%c]", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The first bytes of a text, never ending partway through a character
local function CutBytes(s, bytes)
    if #s <= bytes then return s end
    while bytes > 0 do
        local nextByte = s:byte(bytes + 1)
        if nextByte < 128 or nextByte >= 192 then break end
        bytes = bytes - 1
    end
    return s:sub(1, bytes)
end

-- A deck's tag. room: the most bytes it may take; the name is cut to fit. nil if the deck
-- is empty or there isn't room even without its name.
function DC:Tag(name, cards, room)
    local code = self:Encode(cards)
    if not code then return nil end
    name = self:CleanName(name)
    if room then
        local bare = #self.TAG_START + #code + 2   -- "#" and "]"
        if bare > room then return nil end
        name = self:CleanName(CutBytes(name, math.max(0, room - bare - 1)))
    end
    return self.TAG_START .. (name ~= "" and (name .. " ") or "") .. "#" .. code .. "]"
end

-- Pasted text (a tag, anywhere in it, or a bare code): the deck's name ("" without one), its
-- cards and how many copies are unknown. nil if there's no deck in it.
function DC:Read(text)
    text = tostring(text or "")
    local name, code = text:match(self.TAG_PATTERN)
    if not code then
        name, code = "", text:gsub("%s", ""):match("^#?(%w+)$")
    end
    local cards, unknown = self:Decode(code)
    if not cards then return nil end
    return self:CleanName(name), cards, unknown
end
