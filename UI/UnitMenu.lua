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
-- UNIT MENU
-- Right-clicking a player (target, party/raid frames, chat names, friends, guild) adds
-- "Challenge to Forever: CCG" when they're known to have the addon: a saved contact
-- (TTS_Contacts, filled by TTS.Net:AddContact from anything heard) or anyone whose addon
-- message reached us this session. The entry sends an ordinary TTS.Net:InvitePlayer.
-- =========================================================================
if not (Menu and Menu.ModifyMenu) then return end

local MENU_TAGS = {
    "PLAYER", "PARTY", "RAID", "RAID_PLAYER", "FRIEND", "GUILD", "CHAT_ROSTER",
    "COMMUNITIES_WOW_MEMBER", "COMMUNITIES_GUILD_MEMBER",
}

-- Lower-case names (as Network.lua normalises them) heard this session
local heard = {}
if TTS.Net and TTS.Net.OnChannelMessage then
    hooksecurefunc(TTS.Net, "OnChannelMessage", function(_, _, sender)
        if type(sender) == "string" and sender ~= "" then heard[sender:lower()] = true end
    end)
end

local function StripRealm(name)
    if issecretvalue and issecretvalue(name) then return "" end   -- hidden from addons by the client
    return ((name or ""):match("^([^%-]+)") or ""):trim()
end

-- "Firstname Surname" where Forever gives one, else the name alone
local function MenuName(ctx)
    local name = StripRealm(ctx.name)
    if name == "" and ctx.unit then name = StripRealm(UnitName(ctx.unit)) end
    if name == "" then return nil end
    if not name:find(" ") and not (issecretvalue and issecretvalue(ctx.surname)) and ctx.surname and ctx.surname ~= "" then
        name = name .. " " .. ctx.surname
    end
    return name
end

-- Known addon user: their key matches, or (a bare first name) a known "Firstname Surname"
local function KnownUser(name)
    local key = name:lower()
    local db = type(TTS_Contacts) == "table" and TTS_Contacts or {}
    if heard[key] or db[key] then return true end
    if key:find(" ") then return false end
    local prefix = key .. " "
    for k in pairs(heard) do if k:sub(1, #prefix) == prefix then return true end end
    for k in pairs(db) do
        if type(k) == "string" and k:sub(1, #prefix) == prefix then return true end
    end
    return false
end

local function OnMenuOpen(owner, root, ctx)
    if not ctx or (owner and owner.IsForbidden and owner:IsForbidden()) then return end
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then return end
    local unit = ctx.unit
    if unit and (not UnitIsPlayer(unit) or UnitIsUnit(unit, "player")) then return end
    -- The other faction can't be whispered, so can't be challenged
    if unit and UnitFactionGroup(unit) ~= UnitFactionGroup("player") then return end

    local name = MenuName(ctx)
    if not name or (TTS.GetPlayerFullName and name:lower() == TTS.GetPlayerFullName():lower()) then return end
    if not KnownUser(name) then return end

    root:CreateDivider()
    root:CreateButton(L("unitMenu.challenge"), function()
        if TTS.Net and TTS.Net.InvitePlayer then TTS.Net:InvitePlayer(name) end
    end)
end

for _, tag in ipairs(MENU_TAGS) do
    -- A new closure per tag: ModifyMenu keys its callbacks by the function
    Menu.ModifyMenu("MENU_UNIT_" .. tag, function(...) OnMenuOpen(...) end)
end
