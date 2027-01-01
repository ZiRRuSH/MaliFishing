local addon, ns = ...
local action = 'CLICK MaliFishingButton:LeftButton'
BINDING_CATEGORY_MALIFISHING = 'MaliFishing'
BINDING_HEADER_MALIFISHING = 'MaliFishing'
_G['BINDING_NAME_' .. action] = 'Cast / Reel'

local function boundKey()
    return GetBindingKey(action)
end

local db, pending, cast, active, oldSoft
local areas = {}
local journal = { containers = {}, status = "No container opening tested yet." }
local line, deferred, browse = false, false, false

-- Account-wide data
ns.account = {}

-- Merge cache, cleared by ns.account.touch() whenever tracked data changes
local revision, cache = 0, {}

function ns.account.touch()
    revision = revision + 1
end

local function cached(name, build)
    local hit = cache[name]
    if hit and hit.rev == revision then return hit.value end
    local value = build()
    cache[name] = { rev = revision, value = value }
    return value
end

function ns.account.key()
    return (UnitName('player') or 'Unknown') .. '-' .. (GetRealmName() or '')
end

function ns.account.link()
    MaliFishingAccountDB = MaliFishingAccountDB or {}
    local store = MaliFishingAccountDB
    store.characters = store.characters or {}
    store.epoch = store.epoch or 0
    if (db.accountEpoch or 0) < store.epoch then
        db.history, db.containers, db.records = {}, {}, {}
    end
    db.accountEpoch = store.epoch
    store.characters[ns.account.key()] = { history = db.history, containers = db.containers, records = db.records }
    ns.account.touch()
end

function ns.account.wipeAll()
    local store = MaliFishingAccountDB
    store.epoch = (store.epoch or 0) + 1
    store.characters = {}
    db.accountEpoch = store.epoch
    ns.account.touch()
end

function ns.account.sources()
    local store = MaliFishingAccountDB
    if db.activeOnly or not (store and store.characters) then
        return { { key = ns.account.key(), history = db.history, containers = db.containers, records = db.records } }
    end
    local list = {}
    for key, entry in pairs(store.characters) do
        list[#list + 1] = { key = key, history = entry.history or {}, containers = entry.containers or {}, records = entry.records or {} }
    end
    return list
end

function ns.account.history()
    if db.activeOnly then return db.history end
    return cached('history', function()
        local result = {}
        for _, source in ipairs(ns.account.sources()) do
            for key, entry in pairs(source.history) do
                local merged = result[key]
                if not merged then
                    merged = { zone = entry.zone, label = entry.label, items = {} }
                    result[key] = merged
                end
                for id, count in pairs(entry.items or {}) do
                    merged.items[id] = (merged.items[id] or 0) + count
                end
            end
        end
        return result
    end)
end

function ns.account.containers()
    if db.activeOnly then return db.containers end
    return cached('containers', function()
        local result = {}
        for _, source in ipairs(ns.account.sources()) do
            for id, entry in pairs(source.containers) do
                local merged = result[id]
                if not merged then
                    merged = { openings = 0, items = {}, hits = {} }
                    result[id] = merged
                end
                merged.openings = merged.openings + (entry.openings or 0)
                for item, count in pairs(entry.items or {}) do merged.items[item] = (merged.items[item] or 0) + count end
                for item, count in pairs(entry.hits or {}) do merged.hits[item] = (merged.hits[item] or 0) + count end
            end
        end
        return result
    end)
end

function ns.account.records()
    if db.activeOnly then return db.records end
    return cached('records', function()
        local result, sources = {}, ns.account.sources()
        for _, source in ipairs(sources) do
            for key, record in pairs(source.records) do
                if not result[key] or record.value > result[key].value then
                    local copy = {}
                    for field, value in pairs(record) do copy[field] = value end
                    if #sources > 1 then copy.character = source.key:match('^[^-]+') end
                    result[key] = copy
                end
            end
        end
        return result
    end)
end

-- Fishing input
local owner = CreateFrame('Frame', nil, UIParent)
local castButton = CreateFrame('Button', 'MaliFishingButton', UIParent, 'SecureActionButtonTemplate')
castButton:SetSize(1, 1)
castButton:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', -10, -10)
local function spell()
    return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(7620)
        or (GetSpellInfo and GetSpellInfo(7620)) or 'Fishing'
end

function ns.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

function ns.InCombat()
    local combat = UnitAffectingCombat('player')
    if ns.IsSecret(combat) then return true end
    return combat and true or false
end

local function fishing()
    local name, _, _, _, _, _, _, id = UnitChannelInfo('player')
    if ns.IsSecret(name) or ns.IsSecret(id) then return false end
    return name == spell() or id == 7620
end

local function keyDownMode()
    return GetCVarBool('ActionButtonUseKeyDown')
end

local function clickMode()
    castButton:RegisterForClicks(keyDownMode() and 'AnyDown' or 'AnyUp')
end

local function sync()
    if not db or InCombatLockdown() then
        return
    end
    for _, key in ipairs({ GetBindingKey(action) }) do
        local base = key and key:match('[^-]+$')
        local mouse = base and tonumber(base:match('^BUTTON(%d+)$'))
        local held
        if mouse then
            held = IsMouseButtonDown and IsMouseButtonDown(mouse)
        elseif base and IsKeyDown then
            held = IsKeyDown(base)
        end
        if held then
            if not deferred then
                deferred = true
                C_Timer.After(0.08, function()
                    deferred = false
                    sync()
                end)
            end
            return
        end
    end
    ClearOverrideBindings(owner)
    if line then
        for _, key in ipairs({ GetBindingKey(action) }) do
            SetOverrideBinding(owner, true, key, 'INTERACTTARGET')
        end
    end
end

local function soft(enabled)
    if InCombatLockdown() then return end
    local value = GetCVar('SoftTargetInteract')
    if enabled and (boundKey() or db.doubleClick) then
        if not oldSoft and value and value ~= '3' then
            oldSoft = value
            SetCVar('SoftTargetInteract', '3')
        end
    elseif oldSoft then
        if value == '3' then
            SetCVar('SoftTargetInteract', oldSoft)
        end
        oldSoft = nil
    end
end

local audio = { saved = {}, writing = {} }
function audio.set(key, value)
    audio.writing[key] = true
    SetCVar(key, value)
    audio.writing[key] = nil
end
function audio.update(enabled)
    if enabled and db and db.splashBoost then
        if audio.active then return end
        audio.active = true
        for key, value in pairs({ Sound_SFXVolume = 1, Sound_AmbienceVolume = 0.10 }) do
            local old = GetCVar(key)
            local n = tonumber(old)
            if n and ((key == 'Sound_SFXVolume' and n < value) or
                     (key == 'Sound_AmbienceVolume' and n > value)) then
                audio.set(key, tostring(value))
                local applied = tonumber(GetCVar(key))
                if applied and applied ~= n then audio.saved[key] = { old = old, applied = applied } end
            end
        end
    else
        audio.active = false
        for key, entry in pairs(audio.saved) do
            audio.saved[key] = nil
            if tonumber(GetCVar(key)) == entry.applied then audio.set(key, entry.old) end
        end
    end
end

-- Weapon swapping
local equipItem = (C_Item and C_Item.EquipItemByName) or EquipItemByName
local restoreGeneration = 0
local weapons, restoring
ns.swap = {}
local function equipped(slot)
    return GetInventoryItemLink('player', slot)
end

function ns.swap.keep(snapshot)
    weapons = snapshot
    if db then
        db.weapons = snapshot and { main = snapshot.main, off = snapshot.off } or nil
    end
end

local function rod(link)
    local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not info or not link then
        return false
    end
    local _, _, _, _, _, class, subclass = info(link)
    return class == 2 and subclass == 20
end

local function bestRod()
    local bags = C_Container
    if not bags then return end
    local best, score
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, bags.GetContainerNumSlots(bag) do
            local link = bags.GetContainerItemLink(bag, slot)
            if rod(link) then
                local tooltip = C_TooltipInfo and C_TooltipInfo.GetBagItem and C_TooltipInfo.GetBagItem(bag, slot)
                local bonus, usable = 0, true
                local info = C_Item and C_Item.GetItemInfo or GetItemInfo
                local requiredLevel
                if info then
                    local _, _, _, _, level = info(link)
                    requiredLevel = level
                end
                if requiredLevel and requiredLevel > UnitLevel('player') then usable = false end
                for _, row in ipairs(tooltip and tooltip.lines or {}) do
                    local text = row.leftText or ''
                    local color = row.leftColor
                    if color and color.r > 0.8 and color.g < 0.3 and color.b < 0.3 then
                        usable = false
                    end
                    local value = text:match('[Ff]ishing[^%d]*(%d+)') or text:match('%+(%d+)%s+[Ff]ishing')
                    if value and not text:find('[Rr]equires') then
                        bonus = math.max(bonus, tonumber(value))
                    end
                end
                if usable and (not score or bonus > score) then
                    best, score = link, bonus
                end
            end
        end
    end
    return best
end

function ns.swap.pending()
    if not weapons then return false end
    if rod(equipped(16)) then return true end
    return weapons.mainBack and weapons.off ~= nil and equipped(16) == weapons.main and not equipped(17)
end

function ns.swap.busy()
    local cast = UnitCastingInfo and UnitCastingInfo('player')
    if cast and not ns.IsSecret(cast) then return true end
    local channel = UnitChannelInfo('player')
    return channel ~= nil and not ns.IsSecret(channel) and not fishing()
end

local function restoreWeapons(combatOnly, attempt, forced)
    attempt = attempt or 1
    local generation = restoreGeneration
    if not weapons or restoring or (weapons.waiting and not combatOnly) or not equipItem then return end
    if not ns.swap.pending() and not weapons.restoring then return end
    local snapshot = weapons
    if not combatOnly and not forced and ns.swap.busy() then
        snapshot.waiting = true
        local checks = 0
        local function wait()
            if weapons ~= snapshot or generation ~= restoreGeneration then
                snapshot.waiting = nil
                if not restoring then snapshot.restoring = nil end
                return
            end
            checks = checks + 1
            if checks < 30 and ns.swap.busy() then
                C_Timer.After(0.5, wait)
                return
            end
            snapshot.waiting = nil
            restoreWeapons(false, attempt, true)
        end
        C_Timer.After(0.5, wait)
        return
    end
    weapons.restoring, restoring = true, true
    if snapshot.main and equipped(16) ~= snapshot.main then
        snapshot.mainBack = true
        pcall(equipItem, snapshot.main, 16)
    end
    C_Timer.After(0.25, function()
        if weapons ~= snapshot or generation ~= restoreGeneration or (combatOnly and not ns.InCombat()) then
            restoring = false
            snapshot.restoring = nil
            return
        end
        if equipped(16) == snapshot.main and snapshot.off and equipped(17) ~= snapshot.off then
            pcall(equipItem, snapshot.off, 17)
        end
        C_Timer.After(0.25, function()
            restoring = false
            if weapons == snapshot and equipped(16) == snapshot.main and equipped(17) == snapshot.off then
                ns.swap.keep(nil)
            elseif weapons == snapshot and generation == restoreGeneration and not combatOnly and not InCombatLockdown() and attempt < 4 then
                snapshot.waiting = true
                C_Timer.After(2, function()
                    snapshot.waiting = nil
                    if weapons ~= snapshot or generation ~= restoreGeneration then
                        if not restoring then snapshot.restoring = nil end
                        return
                    end
                    if not ns.swap.pending() then
                        ns.swap.keep(nil)
                        return
                    end
                    restoreWeapons(false, attempt + 1)
                end)
            else
                if weapons == snapshot then snapshot.restoring = nil end
                if weapons == snapshot and generation == restoreGeneration and not combatOnly and not InCombatLockdown() then
                    local hand = equipped(16) == snapshot.main and 'off hand' or 'main hand'
                    ns.Print('Could not put your ' .. hand .. ' back. Check your weapon slots.')
                    if not ns.swap.pending() then ns.swap.keep(nil) end
                end
            end
        end)
    end)
end

local function scheduleRestore()
    restoreGeneration = restoreGeneration + 1
    local generation, snapshot = restoreGeneration, weapons
    if snapshot then
        C_Timer.After(15, function()
            if generation == restoreGeneration and weapons == snapshot and not line and not InCombatLockdown() then
                restoreWeapons()
            end
        end)
    end
end

function ns.swap.afterCombat()
    C_Timer.After(0.5, function()
        if InCombatLockdown() or ns.InCombat() or fishing() or not ns.swap.pending() then return end
        restoreWeapons()
    end)
end

function ns.swap.resume(attempt)
    local saved = db and db.weapons
    if not saved or weapons then return end
    local waiting = (saved.main and not equipped(16)) or InCombatLockdown() or fishing()
    if waiting and attempt < 6 then
        C_Timer.After(3, function() ns.swap.resume(attempt + 1) end)
        return
    end
    weapons = { main = saved.main, off = saved.off, mainBack = equipped(16) == saved.main or nil }
    if not ns.swap.pending() then
        ns.swap.keep(nil)
        return
    end
    if InCombatLockdown() or fishing() then return end
    ns.Print('Your fishing rod was still equipped. Putting your weapons back.')
    restoreWeapons()
end

local function prepareRod()
    if not db.autoRod or rod(equipped(16)) or not equipItem then return false end
    local stale = weapons
    if stale then
        if restoring or (stale.busyUntil and GetTime() < stale.busyUntil) then return true end
        ns.swap.keep(nil)
    end
    local main, off = equipped(16), equipped(17)
    if not main then return false end
    local best = bestRod()
    if not best then return false end
    if not off and stale and stale.main == main then off = stale.off end
    local snapshot = { main = main, off = off, busyUntil = GetTime() + 1.5 }
    ns.swap.keep(snapshot)
    pcall(equipItem, best, 16)
    C_Timer.After(1, function()
        if weapons == snapshot and not snapshot.restoring and not rod(equipped(16)) then
            ns.swap.keep(nil)
            ns.Print('Could not equip a fishing rod.')
        end
    end)
    scheduleRestore()
    return true
end

local lureNames = {
    [6529] = 'Shiny Bauble', [6530] = 'Nightcrawlers', [6532] = 'Bright Baubles',
    [6533] = 'Aquadynamic Fish Attractor', [6811] = 'Aquadynamic Fish Lens',
    [7307] = 'Flesh Eating Worm',
}
local fresh = { slots = {}, queue = {} }
local lootOpen = false
local function bagItems()
    local items = {}
    local bags = C_Container
    if not bags then return items end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, bags.GetContainerNumSlots(bag) do
            local info = bags.GetContainerItemInfo(bag, slot)
            if info and (lureNames[info.itemID]) then
                local item = items[info.itemID] or { count = 0 }
                items[info.itemID] = item
                item.count = item.count + (info.stackCount or 1)
                if not item.bag and not info.isLocked then item.bag, item.slot = bag, slot end
            end
        end
    end
    return items
end
function fresh.snapshot()
    local result, bags = {}, C_Container
    if not bags then return result end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, bags.GetContainerNumSlots(bag) do
            local info = bags.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local guid
                if C_Item and C_Item.GetItemGUID and ItemLocation and ItemLocation.CreateFromBagAndSlot then
                    guid = C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot))
                end
                result[bag .. ':' .. slot] = { bag = bag, slot = slot, id = info.itemID, guid = guid,
                    link = info.hyperlink, count = info.stackCount or 1, loot = info.hasLoot, locked = info.isLocked }
            end
        end
    end
    return result
end
function fresh.same(a, b)
    return a and b and a.id == b.id and a.guid == b.guid and a.link == b.link
end
function fresh.openable(entry)
    if not entry or not entry.loot or entry.locked then return false end
    local tooltip = C_TooltipInfo and C_TooltipInfo.GetBagItem
    local data = tooltip and tooltip(entry.bag, entry.slot)
    if not data or not data.lines or not data.lines[1] then return false end
    for _, row in ipairs(data.lines) do
        local text = (row.leftText or ''):lower()
        if text == (LOCKED or 'Locked'):lower() or text:find('lockpick', 1, true)
            or text:find('lockbox', 1, true) or text:find('junkbox', 1, true)
            or (LOCKPICKING and text:find(LOCKPICKING:lower(), 1, true)) then return false end
    end
    return true
end
function fresh.settle()
    local now = fresh.snapshot()
    for key, credit in pairs(fresh.slots) do
        local entry = now[key]
        if not fresh.same(credit.entry, entry) or entry.count < credit.expected then fresh.slots[key] = nil end
    end
    local attempt = fresh.attempt
    if attempt then
        local entry = now[attempt.key]
        if not fresh.same(attempt.entry, entry) or entry.count < attempt.entry.count then
            fresh.attempt = nil
        elseif GetTime() > attempt.deadline then
            fresh.attempt = nil
            local credit = fresh.slots[attempt.key]
            if credit then
                credit.count, credit.expected = credit.count + 1, entry.count
            else
                fresh.slots[attempt.key] = { entry = entry, expected = entry.count, count = 1 }
            end
        end
    end
    local waiting, nowTime = {}, GetTime()
    for _, batch in ipairs(fresh.queue) do
        if nowTime <= batch.deadline then
            batch.matched = batch.matched or {}
            local oldGUIDs = {}
            for _, old in pairs(batch.before) do
                if old.guid then oldGUIDs[old.guid] = true end
            end
            for key, entry in pairs(now) do
                local old, remaining = batch.before[key], batch.items[entry.id] or 0
                local added = fresh.same(old, entry) and math.max(0, entry.count - old.count)
                    or (not old and not (entry.guid and oldGUIDs[entry.guid]) and entry.count or 0)
                local matched = batch.matched[key] or 0
                added = added - matched
                if added > 0 and remaining > 0 and entry.loot then
                    local count = math.min(added, remaining)
                    local previous = fresh.slots[key]
                    batch.items[entry.id] = remaining > count and remaining - count or nil
                    batch.matched[key] = matched + count
                    fresh.slots[key] = { entry = entry, expected = entry.count,
                        count = math.min(entry.count, count + (previous and previous.count or 0)) }
                end
            end
            if next(batch.items) then waiting[#waiting + 1] = batch end
        end
    end
    fresh.queue = waiting
    return now
end
local function prepareCatch(self)
    if not db.autoLure and not db.openCaught then return false end
    if (CursorHasItem and CursorHasItem()) or (SpellIsTargeting and SpellIsTargeting()) then return false end
    local items = bagItems()
    local lure = db.autoLure and items[db.lureID]
    if lure and lure.bag and rod(equipped(16)) and GetWeaponEnchantInfo and not GetWeaponEnchantInfo() then
        self:SetAttribute('item', ('%d %d'):format(lure.bag, lure.slot))
        self:SetAttribute('target-slot', 16)
        self:SetAttribute('type', 'item')
        return true
    end
    if db.openCaught then
        local now = fresh.settle()
        for key, credit in pairs(fresh.slots) do
            local entry = now[key]
            if fresh.openable(entry) then
                journal.armed = { id = entry.id, guid = entry.guid, deadline = GetTime() + 3 }
                journal.status = 'Container input armed; waiting for matching loot source.'
                credit.count = credit.count - 1
                credit.expected = entry.count - 1
                if credit.count == 0 then fresh.slots[key] = nil end
                fresh.attempt = { key = key, entry = entry, deadline = GetTime() + 3 }
                self:SetAttribute('item', ('%d %d'):format(entry.bag, entry.slot))
                self:SetAttribute('type', 'item')
                return true
            end
        end
    end
    return false
end

castButton:SetScript('PreClick', function(self)
    if not InCombatLockdown() then
        self:SetAttribute('type', nil)
        self:SetAttribute('target-slot', nil)
        if lootOpen or line or pending or fishing() or (LootFrame and LootFrame:IsShown()) then return end
        if (MerchantFrame and MerchantFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown())
            or (MailFrame and MailFrame:IsShown()) or (BankFrame and BankFrame:IsShown())
            or (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return end
        if prepareRod() then return end
        if not prepareCatch(self) then
            self:SetAttribute('spell', spell())
            self:SetAttribute('type', 'spell')
        end
    end
end)
castButton:SetScript('PostClick', function(self)
    if not InCombatLockdown() then
        self:SetAttribute('type', nil)
    end
end)

-- Double right-click
local mouseOwner = CreateFrame('Frame', nil, UIParent)
local mouseDown, lastTap, mouseOverride
local function clearMouse()
    if not InCombatLockdown() then
        ClearOverrideBindings(mouseOwner)
        mouseOverride = nil
    end
end

local function overWorld()
    if WorldFrame and WorldFrame.IsMouseMotionFocus and WorldFrame:IsMouseMotionFocus() then
        return true
    end
    if GetMouseFoci then
        local focus = GetMouseFoci()
        return type(focus) == 'table' and focus[1] == WorldFrame
    end
    return false
end

local function rightDown()
    if not db or not db.doubleClick or InCombatLockdown() or not overWorld() then
        lastTap, mouseDown = nil, nil
        return
    end
    local now = GetTime()
    mouseDown = now
    if lastTap and now - lastTap <= 0.35 then
        lastTap = nil
        mouseOverride = true
        if line then
            SetOverrideBinding(mouseOwner, true, 'BUTTON2', 'INTERACTTARGET')
        else
            SetOverrideBindingClick(mouseOwner, true, 'BUTTON2', 'MaliFishingButton', 'LeftButton')
        end
    end
end

local function rightUp()
    if mouseOverride then
        C_Timer.After(0, clearMouse)
    elseif mouseDown and GetTime() - mouseDown <= 0.22 and overWorld() then
        lastTap = GetTime()
    else
        lastTap = nil
    end
    mouseDown = nil
end

-- Catch records and clock
local function current()
    local zone = GetZoneText() or 'Unknown area'
    local subzone = GetSubZoneText()
    local label = subzone and subzone ~= '' and subzone ~= zone and zone .. ' / ' .. subzone or zone
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit('player')
    local key = (map or zone) .. ':' .. label
    if not areas[key] then
        areas[key] = { key = key, zone = zone, label = label, items = {}, seconds = 0 }
    end
    return areas[key]
end

local function elapsed(spot, now)
    if active and active.spot == spot then
        return spot.seconds + math.max(0, math.min(now, active.deadline or now) - active.started)
    end
    return spot.seconds
end

local function pause(now)
    if active then
        active.spot.seconds = elapsed(active.spot, now)
        active = nil
    end
end

-- HUD controls
local function backdrop(frame, alpha)
    frame:SetBackdrop({ bgFile = 'Interface\\Buttons\\WHITE8X8', edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 1 })
    frame:SetBackdropColor(0.04, 0.07, 0.10, alpha)
    frame:SetBackdropBorderColor(0.24, 0.42, 0.49, 1)
end

local function label(parent, font)
    local text = parent:CreateFontString(nil, 'OVERLAY', font or 'GameFontHighlightSmall')
    ns.style.Text(text, font or 'GameFontHighlightSmall')
    text:SetJustifyH('LEFT')
    text:SetWordWrap(false)
    return text
end

local function place(frame, parent, x, y)
    frame:ClearAllPoints()
    frame:SetPoint('TOPLEFT', parent, 'TOPLEFT', x, y)
end

local function control(parent, text, width, fn)
    local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    button:SetSize(width, 18)
    button:SetText(text)
    button:SetScript('OnClick', fn)
    return button
end

local hud = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
ns.style.ScaleWindow(hud, function() return db and db.scale and db.scale / 100 or 1 end)
hud:SetFrameStrata('MEDIUM')
hud:SetSize(320, 110)
hud:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 26, -180)
backdrop(hud, 0.93)
hud:SetMovable(true)
hud:SetClampedToScreen(true)
hud:EnableMouse(true)
hud:RegisterForDrag('LeftButton')
hud:SetScript('OnDragStart', hud.StartMoving)
local function applyHUDPosition()
    local x, y = db.x, db.y
    if db.minimalHUD then x, y = db.minimalX, db.minimalY end
    local ratio = UIParent:GetEffectiveScale() / hud:GetEffectiveScale()
    hud:ClearAllPoints()
    hud:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', (x or 26) * ratio, (y or -180) * ratio)
end

local function savePosition()
    local ratio = hud:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, top = hud:GetLeft(), hud:GetTop()
    if not left or not top then return end
    local x, y = left * ratio, top * ratio - UIParent:GetHeight()
    if db.minimalHUD then
        db.minimalX, db.minimalY = x, y
    else
        db.x, db.y = x, y
    end
end
hud:SetScript('OnDragStop', function(self)
    self:StopMovingOrSizing()
    savePosition()
end)
hud:Hide()

local title = label(hud, 'GameFontNormal')
local skill, stats, prices = label(hud), label(hud), label(hud)
local ahLine, cphLine = label(hud), label(hud)
local page, pageCount, pageSize = 1, 1, 8
local redraw, visibility, refreshOptions
local function clearTrackedCatch()
    db.targetItem = nil
    redraw()
end

local function clickHint(frame, text)
    GameTooltip:SetOwner(frame, 'ANCHOR_RIGHT')
    GameTooltip:AddLine(text, 1, 1, 1)
    GameTooltip:Show()
end

local function hideHint(frame)
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

local targetClick = CreateFrame('Button', nil, hud)
targetClick:RegisterForClicks('RightButtonUp')
local targetIcon = targetClick:CreateTexture(nil, 'ARTWORK')
targetIcon:SetPoint('LEFT')
local targetLine = label(targetClick)
targetLine:SetPoint('LEFT', targetIcon, 'RIGHT', 4, 0)

local function targetSize()
    return db.minimalHUD and db.minimalTargetIconSize or db.targetIconSize
end
targetClick:Hide()
targetClick:SetScript('OnClick', function(self)
    hideHint(self)
    clearTrackedCatch()
end)
targetClick:SetScript('OnEnter', function(self) clickHint(self, 'Right-click to clear target') end)
targetClick:SetScript('OnLeave', hideHint)
targetClick:SetScript('OnHide', hideHint)

local function auctionVisible()
    if db.minimalHUD and db.minimalAH ~= nil then return db.minimalAH end
    return db.showAH == true
end
local expand = control(hud, 'Catches', 68, function()
    db.expanded = not db.expanded
    redraw()
end)
local mode = control(hud, 'Session', 62, function()
    db.lifetime, page = not db.lifetime, 1
    redraw()
end)
local scope = control(hud, 'Area', 48, function()
    db.zoneScope, page = not db.zoneScope, 1
    redraw()
end)
local back = control(hud, '<', 22, function()
    page = math.max(1, page - 1)
    redraw()
end)
local nextPage = control(hud, '>', 22, function()
    page = math.min(pageCount, page + 1)
    redraw()
end)
ns.hudButtons = { expand, mode, scope, back, nextPage }
local grip = CreateFrame('Button', nil, hud)
grip:SetSize(15, 15)
grip:SetPoint('BOTTOMRIGHT', -1, 1)
grip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
grip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
local rows = {}
for i = 1, pageSize do
    local frame = CreateFrame('Button', nil, hud)
    frame:RegisterForClicks('RightButtonUp')
    local icon = frame:CreateTexture(nil, 'ARTWORK')
    icon:SetPoint('LEFT')
    local name, detail = label(frame), label(frame)
    name:SetPoint('LEFT', icon, 'RIGHT', 5, 0)
    detail:SetPoint('RIGHT')
    local mark = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
    mark:SetPoint('TOPLEFT', -3, 2)
    mark:SetPoint('BOTTOMRIGHT', 3, -2)
    mark:SetBackdrop({ edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 1 })
    mark:Hide()
    local row = { frame = frame, icon = icon, name = name, detail = detail, mark = mark }
    rows[i] = row
    local iconClick = CreateFrame('Button', nil, frame)
    iconClick:SetAllPoints(icon)
    iconClick:RegisterForClicks('RightButtonUp')
    local function hint(self)
        if row.id then
            clickHint(self, db.targetItem == row.id and 'Right-click to clear target' or 'Right-click to target')
        end
    end
    local function toggleTarget()
        if not row.id then return end
        db.targetItem = db.targetItem ~= row.id and row.id or nil
        redraw()
        if GameTooltip:IsOwned(iconClick) then hint(iconClick) end
    end
    frame:SetScript('OnClick', toggleTarget)
    iconClick:SetScript('OnClick', toggleTarget)
    iconClick:SetScript('OnEnter', hint)
    iconClick:SetScript('OnLeave', hideHint)
    iconClick:SetScript('OnHide', hideHint)
end

local spot, totals
local itemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local function rate(value, known, seconds)
    if not known or seconds < 1 then
        return '—'
    end
    if db.minimalHUD then
        local copper = math.floor(value * 3600 / seconds + 0.5)
        return ('%d|TInterface\\MoneyFrame\\UI-GoldIcon:10|t %02d|TInterface\\MoneyFrame\\UI-SilverIcon:10|t'):format(
            math.floor(copper / 10000), math.floor(copper / 100) % 100)
    end
    local silver = math.floor(value * 36 / seconds + 0.5)
    return ('%dg %02ds/hr'):format(math.floor(silver / 100), silver % 100)
end

local function updateRates()
    if not spot or not totals or not hud:IsShown() then
        return
    end
    local seconds = elapsed(spot, GetTime())
    local caught = seconds >= 1 and math.floor(totals.units * 3600 / seconds + 0.5) or 0
    stats:SetText(('%d catches | %d cph | %d:%02d'):format(
        totals.units, caught, math.floor(seconds / 60), math.floor(seconds) % 60))
    prices:SetText((db.minimalHUD and 'V: ' or 'Vendor ') .. rate(totals.vendor, totals.vendorKnown, seconds))
    if auctionVisible() then
        local partial = totals.ahKnown and seconds >= 1 and totals.ahUnits < totals.units
        ahLine:SetText((db.minimalHUD and 'AH: ' or 'AH est. ') .. rate(totals.ah, totals.ahKnown, seconds)
            .. (partial and (db.minimalHUD and '*' or ' (partial)') or '')
            .. (not totals.ahKnown and totals.units > 0 and ' (no prices)' or ''))
    end
    if db.minimalHUD and db.minimalCatches then
        cphLine:SetText(seconds >= 1 and ('%d cph'):format(math.floor(totals.units * 3600 / seconds + 0.5)) or '— cph')
    end
    if db.targetItem then
        local count = spot.items[db.targetItem] or 0
        local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(db.targetItem)) or 134400
        local hourly = seconds >= 1 and ('%d/h'):format(math.floor(count * 3600 / seconds + 0.5)) or '—'
        local name = not db.minimalHUD and itemInfo and itemInfo(db.targetItem)
        local size = targetSize()
        targetIcon:SetTexture(icon)
        targetIcon:SetSize(size, size)
        targetLine:SetText(hourly .. (name and ('  ' .. name) or ''))
        local textWidth = math.ceil(targetLine:GetStringWidth())
        targetClick:SetSize(size + 4 + textWidth, size + 3)
    end
    if db.minimalHUD then
        local width, y = 0, -5
        for _, text in ipairs({ prices, ahLine, cphLine }) do
            if text:IsShown() then
                text:SetWidth(0)
                place(text, hud, 6, y)
                width = math.max(width, text:GetStringWidth())
                y = y - 13
            end
        end
        if targetClick:IsShown() then
            place(targetClick, hud, 6, y)
            width = math.max(width, targetClick:GetWidth())
            y = y - targetClick:GetHeight()
        end
        hud:SetSize(math.ceil(width) + 12, 5 - y)
    end
end

local function breakdown()
    local source = db.lifetime and ns.account.history() or areas
    if not db.zoneScope then
        return source[spot.key] and source[spot.key].items or {}
    end
    local counts = {}
    for _, entry in pairs(source) do
        if entry.zone == spot.zone then
            for id, count in pairs(entry.items) do
                counts[id] = (counts[id] or 0) + count
            end
        end
    end
    return counts
end

local badgeBorder = { 0.85, 0.65, 0.20 }
local badgeBackdrop, backdropThickness
local function hudEffective(field)
    if db.hudMatchTheme then
        return ns.style.Color(field == 'background' and 'background' or 'accent')
    end
    return db[field] or badgeBorder
end

local function setHudMatch(on)
    if not on and db.hudMatchTheme then
        for _, field in ipairs({ 'background', 'borderColor', 'minimalBorderColor' }) do
            local color = hudEffective(field)
            db[field] = { color[1], color[2], color[3] }
        end
    end
    db.hudMatchTheme = on and true or false
end

local function hudColors(compact)
    return hudEffective('background'), hudEffective(compact and 'minimalBorderColor' or 'borderColor')
end

local function layout()
    local compact = db.minimalHUD == true
    local thickness = compact and db.minimalBorderThickness or db.borderThickness
    if badgeBackdrop ~= compact or backdropThickness ~= thickness then
        badgeBackdrop, backdropThickness = compact, thickness
        hud:SetBackdrop({
            bgFile = 'Interface\\Buttons\\WHITE8X8',
            edgeFile = 'Interface\\Buttons\\WHITE8X8',
            edgeSize = thickness,
        })
    end
    local bg, border = hudColors(compact)
    hud:SetBackdropColor(bg[1], bg[2], bg[3], db.opacity / 100)
    local showBorder = (compact and db.minimalBorder ~= false) or (not compact and db.border)
    hud:SetBackdropBorderColor(border[1], border[2], border[3], showBorder and 1 or 0)
    title:SetShown(not compact)
    stats:SetShown(not compact)
    expand:SetShown(not compact)
    grip:SetShown(not compact)
    prices:SetShown(not compact or db.minimalVendor ~= false)
    ahLine:SetShown(auctionVisible())
    cphLine:SetShown(compact and db.minimalCatches == true)
    local showTarget = db.targetItem ~= nil and (not compact or db.minimalTarget ~= false)
    targetClick:SetShown(showTarget)
    if compact then
        updateRates()
        return
    end
    local width = math.max(db.expanded and 265 or 220, db.width)
    local offset = skill:IsShown() and 0 or 17
    local height = math.max(db.iconSize + 4, 19)
    hud:SetWidth(width)
    place(title, hud, 10, -9)
    place(skill, hud, 10, -26)
    place(stats, hud, 10, -43 + offset)
    place(prices, hud, 10, -59 + offset)
    for _, text in ipairs({ title, skill, stats, prices }) do
        text:SetWidth(width - 20)
    end
    ahLine:SetWidth(width - 20)
    if db.showAH then
        place(ahLine, hud, 10, -73 + offset)
        offset = offset - 14
    end
    if db.targetItem then
        place(targetClick, hud, 10, -73 + offset)
        offset = offset - math.max(16, db.targetIconSize + 4)
    end
    place(expand, hud, 8, -77 + offset)
    place(mode, hud, 79, -77 + offset)
    place(scope, hud, 144, -77 + offset)
    place(back, hud, width - 58, -77 + offset)
    place(nextPage, hud, width - 33, -77 + offset)
    local shown = 0
    for i, row in ipairs(rows) do
        row.frame:SetSize(width - 24, height)
        row.icon:SetSize(db.iconSize, db.iconSize)
        row.name:SetWidth(width - db.iconSize - 122)
        place(row.frame, hud, 10, -99 + offset - (i - 1) * height)
        if row.frame:IsShown() then
            shown = shown + 1
        end
    end
    hud:SetHeight(105 - offset + shown * height)
    updateRates()
end

redraw = function()
    if not db or not hud:IsShown() then
        return
    end
    local area = current()
    if spot ~= area then
        page = 1
    end
    spot = area
    title:SetText(spot.label)
    local requirements = ns.requirements or {}
    local levels = requirements[spot.label] or requirements[spot.zone]
    skill:SetShown(not db.minimalHUD and levels ~= nil)
    if levels then
        skill:SetText(('Skill Level: |cffffa040%d|r / |cff72df79%d|r'):format(levels[1], levels[2]))
    end
    totals = { units = 0, vendor = 0, ah = 0, ahUnits = 0 }
    local api = auctionVisible() and Auctionator and Auctionator.API and Auctionator.API.v1
    for id, count in pairs(spot.items) do
        totals.units = totals.units + count
        if itemInfo then
            local _, _, _, _, _, _, _, _, _, _, sell = itemInfo(id)
            if type(sell) == 'number' then
                totals.vendor, totals.vendorKnown = totals.vendor + sell * count, true
            end
        end
        if api and api.GetAuctionPriceByItemID then
            local ok, price = pcall(api.GetAuctionPriceByItemID, addon, id)
            if ok and type(price) == 'number' and price > 0 then
                totals.ah, totals.ahKnown = totals.ah + price * count, true
                totals.ahUnits = totals.ahUnits + count
            end
        end
    end
    local expanded = not db.minimalHUD and db.expanded == true
    expand:SetText('Catches')
    ns.style.SetButtonActive(expand, expanded)
    mode:SetShown(expanded)
    scope:SetShown(expanded)
    mode:SetText(db.lifetime and 'All-time' or 'Session')
    scope:SetText(db.zoneScope and 'Zone' or 'Area')
    local list, sample = {}, 0
    if expanded then
        for id, count in pairs(breakdown()) do
            local name, icon
            if itemInfo then
                local nameValue, _, _, _, _, _, _, _, _, iconValue = itemInfo(id)
                name, icon = nameValue, iconValue
            end
            sample = sample + count
            list[#list + 1] = { id = id, count = count, name = name or ('Item ' .. id), icon = icon or 134400 }
        end
        table.sort(list, function(a, b)
            if a.count ~= b.count then
                return a.count > b.count
            end
            return a.name < b.name
        end)
    end
    pageCount = math.max(1, math.ceil(#list / pageSize))
    page = math.min(page, pageCount)
    back:SetShown(expanded and pageCount > 1)
    nextPage:SetShown(expanded and pageCount > 1)
    for i, row in ipairs(rows) do
        local item = list[(page - 1) * pageSize + i]
        local empty = expanded and i == 1 and #list == 0
        row.id = item and item.id
        row.frame:SetShown(item ~= nil or empty)
        if item then
            row.icon:Show()
            row.icon:SetTexture(item.icon)
            row.name:SetText(item.name)
            local tracked = db.targetItem == item.id
            local color = ns.style.Color('secondary')
            row.mark:SetBackdropBorderColor(color[1], color[2], color[3], 1)
            row.mark:SetShown(tracked)
            row.detail:SetText(('%d  %.1f%%'):format(item.count, item.count * 100 / sample))
        elseif empty then
            row.icon:Hide()
            row.mark:Hide()
            row.name:SetText('No catches recorded here yet.')
            row.detail:SetText('')
        end
    end
    layout()
end

local previewGeneration = 0

local function refreshHUDPreview()
    if browse and db.onlyFishing and not active
        and not db.alwaysHide and hud:IsShown() then
        browse = GetTime() + 10
    end
end

visibility = function()
    if browse and db.onlyFishing and not active and hud:IsMouseOver() then
        refreshHUDPreview()
    end
    if browse and (not db.onlyFishing or active or GetTime() >= browse) then
        browse = false
    end
    local shown = not db.alwaysHide and (db.onlyFishing or not db.hidden)
        and (not db.onlyFishing or active ~= nil or browse ~= false)
    local changed = shown ~= hud:IsShown()
    hud:SetShown(shown)
    if changed and shown then
        redraw()
    end
    return changed
end

local function applyHUDMode()
    hud:StopMovingOrSizing()
    if not visibility() then redraw() end
    applyHUDPosition()
end

local function showHUD()
    if db.alwaysHide then return end
    db.hidden = false
    previewGeneration = previewGeneration + 1
    browse = db.onlyFishing and not active and (GetTime() + 10) or false
    if browse then
        local generation = previewGeneration
        local function expirePreview()
            if generation ~= previewGeneration or not browse then return end
            if db.alwaysHide or not db.onlyFishing or active then
                browse = false
                visibility()
                return
            end
            if hud:IsShown() and hud:IsMouseOver() then refreshHUDPreview() end
            local remaining = browse - GetTime()
            if remaining > 0 then
                C_Timer.After(remaining, expirePreview)
            else
                browse = false
                visibility()
            end
        end
        C_Timer.After(10, expirePreview)
    end
    applyHUDMode()
    hud:Raise()
end

local function updateAppearance()
    hud:SetScale(db.scale / 100 * ns.style.WindowScale())
    ns.style.Resnap()
    layout()
end

-- Options and key capture
local panel = CreateFrame('Frame', nil, UIParent)
ns.style.ScaleWindow(panel)
panel:SetSize(740, 564)
panel:SetPoint('CENTER')
panel:SetFrameStrata('HIGH')
panel:SetFrameLevel(100)
panel:SetClampedToScreen(true)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag('LeftButton')
panel:SetScript('OnDragStart', panel.StartMoving)
panel:SetScript('OnDragStop', panel.StopMovingOrSizing)
ns.ui.Skin(panel)
ns.style.Divider(panel, -40)
panel:Hide()
local heading = label(panel, 'GameFontNormalLarge')
heading:SetText('MaliFishing Options')
place(heading, panel, 16, -14)
ns.ui.Label(panel, 'Fishing setup', 16, -95, 'GameFontNormal')
ns.ui.Label(panel, 'HUD appearance', 384, -95, 'GameFontNormal')
ns.ui.Label(panel, 'Visibility and layout', 16, -314, 'GameFontNormal')
ns.ui.Label(panel, 'Character data', 16, -496, 'GameFontNormal')
ns.style.Divider(panel, -113, 16, 344)
ns.style.Divider(panel, -113, 384, 340)
ns.style.Divider(panel, -332, 16, 344)
ns.style.Divider(panel, -514, 16, 708)
ns.optionsPanel = panel
ns.optionsRecipeButton = control(panel, 'Find Recipes', 171, function()
    ns.ui.CloseMenus()
    if ns.catalog then ns.catalog.Toggle() end
end)
ns.optionsRecipeButton:SetHeight(25)
ns.optionsRecipeButton:SetPoint('TOPLEFT', panel, 'TOPLEFT', 16, -48)
panel:HookScript('OnHide', ns.ui.CloseMenus)
panel:HookScript('OnShow', function(self) self:Raise() end)
ns.style.Prime(panel)

ns.style.CloseButton(panel)
local keyText, hint = label(panel), label(panel)
place(keyText, panel, 180, -447)
keyText:SetWidth(530)
keyText:SetWordWrap(false)
place(hint, panel, 16, -472)
hint:SetWidth(700)
hint:SetWordWrap(false)
panel:HookScript('OnHide', function() hint:SetText('') end)
local function keyLabel(key)
    return key and ((GetBindingText and GetBindingText(key, 'KEY_')) or key) or 'Not set'
end

local openBindings = control(panel, 'Set keybind', 126, function()
    ns.ui.CloseMenus()
    if journal.startBinding then journal.startBinding() end
end)
place(openBindings, panel, 16, -440)
openBindings:SetHeight(25)
local function optionCheck(text, y, field, changed)
    local check = CreateFrame('CheckButton', nil, panel, 'UICheckButtonTemplate')
    place(check, panel, 9, y)
    local title = label(panel)
    title:SetPoint('LEFT', check, 'RIGHT', 2, 0)
    title:SetText(text)
    check:SetScript('OnClick', function(self)
        db[field] = not not self:GetChecked()
        if changed then changed() end
    end)
    return check
end

local doubleCheck = optionCheck('Double right-click to cast / reel', -115, 'doubleClick', function()
    lastTap, mouseDown = nil, nil
    clearMouse()
    soft(line)
end)
local gearCheck = optionCheck('Auto-swap fishing rod', -146, 'autoRod', function()
    if not db.autoRod then restoreWeapons() end
end)

local lureCheck = optionCheck('Auto apply lure', -177, 'autoLure')
local function lureName(id)
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    return (info and info(id)) or lureNames[id]
end
local lurePicker = ns.ui.Dropdown(panel, 180, function()
    local items, entries, ids = bagItems(), {}, {}
    for id in pairs(lureNames) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local held = items[id]
        entries[#entries + 1] = {
            value = id,
            label = held and ('%s (%d)'):format(lureName(id), held.count) or ('%s (not in bags)'):format(lureName(id)),
            fullLabel = lureName(id),
        }
    end
    return entries
end, function() return db and db.lureID end, function(value)
    db.lureID = value
    refreshOptions()
end)
place(lurePicker, panel, 160, -179)
local caughtCheck = optionCheck('Open caught containers', -208, 'openCaught', function()
    fresh.slots, fresh.queue, fresh.attempt = {}, {}, nil
    if pending then pending.before, pending.received = nil, nil end
end)
local ahCheck = optionCheck('Show Auctionator price estimate', -270, 'showAH', function()
    redraw()
end)

local minimalCheck = optionCheck('Minimal HUD', -396, 'minimalHUD', function()
    applyHUDMode()
    refreshOptions()
end)
local compactOptions = CreateFrame('Frame', nil, panel)
compactOptions:SetSize(224, 320)
compactOptions:SetPoint('LEFT', panel, 'RIGHT', 6, 0)
compactOptions:SetClampedToScreen(true)
compactOptions:EnableMouse(true)
compactOptions:SetFrameLevel(panel:GetFrameLevel() + 4)
ns.ui.Skin(compactOptions)
compactOptions:Hide()
panel:HookScript('OnHide', function() compactOptions:Hide() end)
local compactTitle = label(compactOptions, 'GameFontNormal')
compactTitle:SetText('Minimal HUD Settings')
place(compactTitle, compactOptions, 14, -14)
ns.style.CloseButton(compactOptions)
local compactChecks = {}
for i, choice in ipairs({
    { 'Vendor value (V:)', 'minimalVendor' },
    { 'Auctionator estimate (AH:)', 'minimalAH' },
    { 'Catches per hour', 'minimalCatches' },
    { 'Target Catch', 'minimalTarget' },
    { 'Show border', 'minimalBorder' },
}) do
    local text, field = choice[1], choice[2]
    local check = CreateFrame('CheckButton', nil, compactOptions, 'UICheckButtonTemplate')
    place(check, compactOptions, 7, -32 - (i - 1) * 29)
    local caption = label(compactOptions)
    caption:SetPoint('LEFT', check, 'RIGHT', 2, 0)
    caption:SetText(text)
    check:SetScript('OnClick', function(self)
        db[field] = not not self:GetChecked()
        redraw()
    end)
    compactChecks[field] = check
end
local configure = control(panel, 'Configure...', 96, function()
    compactOptions:SetShown(not compactOptions:IsShown())
    refreshOptions()
end)
place(configure, panel, 180, -400)
configure:SetHeight(24)
local resetHUD = control(panel, 'Reset HUD', 100, function()
    db.x, db.y = nil, nil
    db.minimalX, db.minimalY = nil, nil
    applyHUDPosition()
end)
place(resetHUD, panel, 16, -522)
resetHUD:SetHeight(25)

local activeCheck = optionCheck('Only show history and data for active character', -406, 'activeOnly', function()
    ns.account.touch()
    redraw()
    if journal.refresh then journal.refresh() end
end)
place(activeCheck, panel, 278, -518)
local splashCheck = optionCheck('Boost bobber splash while fishing', -239, 'splashBoost', function()
    audio.update(line)
end)
local flavorButton = control(panel, 'Flavor', 171, function()
    ns.ui.CloseMenus()
    ns.flavor.Toggle()
end)
flavorButton:SetHeight(25)
place(flavorButton, panel, 553, -48)

local sliders = {}
local updating = false
local function slider(field, name, low, high, step, y, suffix, parent)
    parent = parent or panel
    local main = parent == panel
    local text = label(parent)
    text:SetText(name)
    place(text, parent, main and 384 or 16, y)
    local value = label(parent)
    value:SetJustifyH('RIGHT')
    value:SetTextColor(0.62, 0.62, 0.68)
    value:SetPoint('TOPRIGHT', parent, 'TOPLEFT', main and 699 or 200, y)
    local bar = CreateFrame('Slider', nil, parent, 'OptionsSliderTemplate')
    bar:SetSize(main and 307 or 176, 15)
    place(bar, parent, main and 392 or 24, y - 16)
    bar:SetMinMaxValues(low, high)
    bar:SetValueStep(step)
    bar:SetObeyStepOnDrag(true)
    for _, fieldName in ipairs({ 'Low', 'High', 'Text' }) do
        if bar[fieldName] then
            bar[fieldName]:SetText('')
        end
    end
    local function display(amount)
        value:SetText(('%d%s'):format(amount, suffix))
    end
    bar:SetScript('OnValueChanged', function(_, amount)
        if not updating then
            db[field] = math.floor(amount + 0.5)
            display(db[field])
            updateAppearance()
        end
    end)
    sliders[#sliders + 1] = function()
        bar:SetValue(db[field])
        display(db[field])
    end
end
slider('scale', 'HUD scale', 75, 150, 5, -122, '%')
slider('iconSize', 'Catch icon size', 12, 28, 1, -169, ' px')
slider('targetIconSize', 'Target icon size', 12, 36, 1, -216, ' px')
slider('opacity', 'Background opacity', 0, 100, 1, -263, '%')
slider('borderThickness', 'Border thickness', 1, 4, 1, -310, ' px')
slider('minimalTargetIconSize', 'Target icon size', 12, 36, 1, -194, ' px', compactOptions)
slider('minimalBorderThickness', 'Border thickness', 1, 4, 1, -234, ' px', compactOptions)
local only = CreateFrame('CheckButton', nil, panel, 'UICheckButtonTemplate')
place(only, panel, 9, -334)
local onlyText = label(panel)
onlyText:SetPoint('LEFT', only, 'RIGHT', 2, 0)
onlyText:SetText('Only show while fishing')
only:SetScript('OnClick', function(self)
    db.onlyFishing, browse = self:GetChecked() == true, false
    if db.onlyFishing then db.hidden = false end
    visibility()
end)
local hideCheck = optionCheck('Always hide HUD', -365, 'alwaysHide', function()
    browse = false
    visibility()
    refreshOptions()
end)
local borderToggle = CreateFrame('CheckButton', nil, panel, 'UICheckButtonTemplate')
place(borderToggle, panel, 377, -377)
local borderLabel = label(panel)
borderLabel:SetPoint('LEFT', borderToggle, 'RIGHT', 2, 0)
borderLabel:SetText('Enable Border')
borderToggle:SetScript('OnClick', function(self)
    db.border = not not self:GetChecked()
    updateAppearance()
end)

local function pickColor(field)
    local picker = ColorPickerFrame
    if not picker or not picker.SetupColorPickerAndShow then
        return hint:SetText('Color picker is unavailable on this client.')
    end
    local old = hudEffective(field)
    local saved = { match = db.hudMatchTheme, background = db.background, borderColor = db.borderColor,
        minimalBorderColor = db.minimalBorderColor }
    picker:SetupColorPickerAndShow({
        r = old[1], g = old[2], b = old[3], hasOpacity = false,
        swatchFunc = function()
            setHudMatch(false)
            db[field] = { picker:GetColorRGB() }
            updateAppearance()
            refreshOptions()
            if ns.flavor then ns.flavor.Refresh() end
        end,
        cancelFunc = function()
            db.hudMatchTheme, db.background = saved.match, saved.background
            db.borderColor, db.minimalBorderColor = saved.borderColor, saved.minimalBorderColor
            updateAppearance()
            refreshOptions()
            if ns.flavor then ns.flavor.Refresh() end
        end,
    })
end

local function swatch(field, x, y, parent)
    parent = parent or panel
    local button = ns.style.Swatch(parent, 18)
    place(button, parent, x, y)
    button:SetScript('OnClick', function() pickColor(field) end)
    return button
end
local borderSwatch = swatch('borderColor', 560, -384)
local borderLabel2 = label(panel)
borderLabel2:SetText('Border color')
place(borderLabel2, panel, 586, -387)
local backgroundSwatch = swatch('background', 560, -353)
local backgroundLabel = label(panel)
backgroundLabel:SetText('Background color')
place(backgroundLabel, panel, 586, -356)
local badgeSwatch = swatch('minimalBorderColor', 16, -276, compactOptions)
local badgeLabel = label(compactOptions)
badgeLabel:SetText('Border color')
place(badgeLabel, compactOptions, 40, -279)
local matchCheck = CreateFrame('CheckButton', nil, panel, 'UICheckButtonTemplate')
place(matchCheck, panel, 377, -346)
local matchLabel = label(panel)
matchLabel:SetPoint('LEFT', matchCheck, 'RIGHT', 2, 0)
matchLabel:SetText('HUD follows Flavor')
matchCheck:SetScript('OnClick', function(self)
    ns.hud.setMatch(self:GetChecked() and true or false)
    if ns.flavor then ns.flavor.Refresh() end
end)

refreshOptions = function()
    keyText:SetText('Fishing key: ' .. keyLabel(boundKey()))
    doubleCheck:SetChecked(db.doubleClick)
    gearCheck:SetChecked(db.autoRod)
    lureCheck:SetChecked(db.autoLure)
    caughtCheck:SetChecked(db.openCaught)
    ahCheck:SetChecked(db.showAH)
    splashCheck:SetChecked(db.splashBoost)
    minimalCheck:SetChecked(db.minimalHUD)
    compactChecks.minimalVendor:SetChecked(db.minimalVendor ~= false)
    local minimalAH = db.minimalAH
    if minimalAH == nil then minimalAH = db.showAH end
    compactChecks.minimalAH:SetChecked(minimalAH)
    compactChecks.minimalCatches:SetChecked(db.minimalCatches)
    compactChecks.minimalTarget:SetChecked(db.minimalTarget ~= false)
    compactChecks.minimalBorder:SetChecked(db.minimalBorder ~= false)
    local tint = hudEffective('minimalBorderColor')
    badgeSwatch:SetColor(tint[1], tint[2], tint[3])
    hideCheck:SetChecked(db.alwaysHide)
    activeCheck:SetChecked(db.activeOnly)
    only:SetEnabled(not db.alwaysHide)
    onlyText:SetAlpha(db.alwaysHide and 0.5 or 1)
    lurePicker:Update()
    only:SetChecked(db.onlyFishing)
    borderToggle:SetChecked(db.border)
    local edge, fill = hudEffective('borderColor'), hudEffective('background')
    borderSwatch:SetColor(edge[1], edge[2], edge[3])
    backgroundSwatch:SetColor(fill[1], fill[2], fill[3])
    matchCheck:SetChecked(db.hudMatchTheme and true or false)
    updating = true
    for _, refresh in ipairs(sliders) do
        refresh()
    end
    updating = false
end

grip:SetScript('OnMouseDown', function(self, key)
    if key ~= 'LeftButton' then return end
    local start = GetCursorPosition()
    local minWidth = db.expanded and 265 or 220
    local width = math.max(minWidth, db.width)
    self:SetScript('OnUpdate', function()
        local x = GetCursorPosition()
        db.width = math.max(minWidth, math.min(520, math.floor(width + (x - start) / hud:GetEffectiveScale() + 0.5)))
        layout()
        if panel:IsShown() then
            refreshOptions()
        end
        if not IsMouseButtonDown(1) then
            self:SetScript('OnUpdate', nil)
        end
    end)
end)
grip:SetScript('OnMouseUp', function(self) self:SetScript('OnUpdate', nil) end)
grip:SetScript('OnHide', function(self) self:SetScript('OnUpdate', nil) end)

ns.hud = {
    matchesTheme = function() return db and db.hudMatchTheme end,
    setMatch = function(on)
        setHudMatch(on)
        updateAppearance()
        refreshOptions()
    end,
}
ns.style.OnApply(function()
    if db then
        updateAppearance()
        redraw()
    end
end)

-- Minimap and commands
local mini = CreateFrame('Button', 'MaliFishingMinimapButton', Minimap)
mini:SetSize(31, 31)
mini:SetFrameLevel(Minimap:GetFrameLevel() + 8)
mini:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
mini:RegisterForDrag('LeftButton')
local fishIcon = mini:CreateTexture(nil, 'ARTWORK')
fishIcon:SetTexture('Interface\\AddOns\\MaliFishing\\media\\icon')
fishIcon:SetSize(20, 20)
fishIcon:SetPoint('CENTER')
local ring = mini:CreateTexture(nil, 'OVERLAY')
ring:SetTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
ring:SetSize(53, 53)
ring:SetPoint('TOPLEFT')
local function placeMini()
    local angle = db.angle or 0.8
    mini:ClearAllPoints()
    mini:SetPoint('CENTER', Minimap, 'CENTER', math.cos(angle) * (Minimap:GetWidth() / 2 + 5),
        math.sin(angle) * (Minimap:GetHeight() / 2 + 5))
end
mini:SetScript('OnDragStart', function(self)
    self:SetScript('OnUpdate', function()
        local x, y = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        local cx, cy = Minimap:GetCenter()
        db.angle = math.atan2(y / scale - cy, x / scale - cx)
        placeMini()
    end)
end)
mini:SetScript('OnDragStop', function(self) self:SetScript('OnUpdate', nil) end)
mini:SetScript('OnEnter', function(self)
    local function tip(click, does)
        GameTooltip:AddLine('|cff8787ed' .. click .. '|r|cffd6cdf2: ' .. does .. '|r', 1, 1, 1)
    end
    GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
    GameTooltip:AddLine('MaliFishing')
    tip('Left-click', 'toggle HUD')
    tip('Right-click', 'options')
    tip('Shift + Left-click', 'switch HUD mode')
    tip('Shift + Right-click', 'data browser')
    tip('Drag', 'move')
    GameTooltip:Show()
end)
mini:SetScript('OnLeave', function() GameTooltip:Hide() end)
local function options()
    if panel:IsShown() then
        panel:Hide()
    else
        panel:Show()
        refreshOptions()
    end
end
local function toggleHUD()
    if db.alwaysHide then return end
    if hud:IsShown() then
        browse = false
        db.hidden = not db.onlyFishing
        visibility()
    else
        showHUD()
    end
end
mini:SetScript('OnClick', function(_, button)
    if button == 'RightButton' and IsShiftKeyDown() then
        journal.open()
    elseif button == 'RightButton' then
        options()
    elseif button == 'LeftButton' and IsShiftKeyDown() then
        db.minimalHUD = not db.minimalHUD
        if db.alwaysHide then applyHUDMode() else showHUD() end
        if panel:IsShown() then refreshOptions() end
    elseif button == 'LeftButton' then
        toggleHUD()
    end
end)
SLASH_MALIFISH1 = '/malifish'
SLASH_MALIFISH2 = '/malifishing'
SlashCmdList.MALIFISH = function(input)
    local cmd = input:match('^%s*(%S*)%s*(.-)%s*$')
    if cmd == 'bind' or cmd == 'unbind' then
        ns.Print('Options > Keybindings > MaliFishing > Cast / Reel')
    elseif cmd == 'reset' then
        if line or fishing() or pending or lootOpen or journal.opening then
            ns.Print('Finish fishing and close loot before resetting. Nothing deleted.')
            return
        end
        pause(GetTime())
        areas, pending, cast = {}, nil, nil
        journal.containers, journal.records = {}, {}
        if line then
            cast = current()
            active = { spot = cast, started = GetTime() }
        end
        visibility()
        redraw()
        ns.Print('Session reset. All-time catches kept.')
    elseif cmd == 'guide' then
        ns.guide.Toggle()
    elseif cmd == 'recipes' then
        ns.catalog.Toggle()
    elseif cmd == 'browser' then
        journal.toggle()
    elseif cmd == 'options' then
        options()
    elseif cmd == 'flavor' or cmd == 'look' or cmd == 'appearance' then
        ns.flavor.Toggle()
    elseif cmd == 'fonts' then
        ns.style.Diagnose(ns.Print)
    elseif cmd == '' then
        toggleHUD()
    else
        ns.Print('/malifish options | /malifish flavor | /malifish browser | /malifish recipes | /malifish guide | /malifish reset | /malifish')
    end
end

-- Loot and events
local function captureLoot()
    if pending or not IsFishingLoot or not IsFishingLoot() then
        return
    end
    local slots = {}
    for i = 1, GetNumLootItems() do
        local link = GetLootSlotLink(i)
        local id = link and tonumber(link:match('item:(%d+)'))
        if id then
            local _, _, count = GetLootSlotInfo(i)
            slots[i] = { id = id, count = count or 1 }
        end
    end
    if next(slots) then
        if db.openCaught then fresh.settle() end
        pending = { spot = cast or current(), slots = slots }
        if db.openCaught then pending.before, pending.received = fresh.snapshot(), {} end
    end
end

local events = CreateFrame('Frame')
for _, event in ipairs({
    'GLOBAL_MOUSE_DOWN', 'GLOBAL_MOUSE_UP', 'PLAYER_REGEN_DISABLED',
    'PLAYER_LOGIN', 'UPDATE_BINDINGS', 'PLAYER_LOGOUT', 'PLAYER_REGEN_ENABLED', 'CVAR_UPDATE',
    'PLAYER_EQUIPMENT_CHANGED', 'ZONE_CHANGED', 'ZONE_CHANGED_NEW_AREA', 'ZONE_CHANGED_INDOORS',
    'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_CHANNEL_STOP', 'GET_ITEM_INFO_RECEIVED',
    'LOOT_READY', 'LOOT_OPENED', 'LOOT_SLOT_CLEARED', 'LOOT_CLOSED', 'BAG_UPDATE_DELAYED',
}) do
    events:RegisterEvent(event)
end

local settingDefaults = {
    doubleClick = false,
    activeOnly = false,
    autoRod = true,
    autoLure = false,
    openCaught = true,
    splashBoost = true,
    showAH = false,
    onlyFishing = true,
    alwaysHide = false,
    minimalHUD = false,
    width = 320,
    scale = 100,
    iconSize = 24,
    targetIconSize = 22,
    opacity = 70,
    borderThickness = 1,
    border = false,
    minimalVendor = true,
    minimalAH = false,
    minimalCatches = true,
    minimalTarget = true,
    minimalBorder = true,
    minimalTargetIconSize = 18,
    minimalBorderThickness = 1,
}
local defaultBackground = { 0.055, 0.055, 0.07 }
local defaultBorder = { 242 / 255, 158 / 255, 59 / 255 }

local function copyColor(color)
    return { color[1], color[2], color[3] }
end

local function colorsDiffer(a, b)
    for index = 1, 3 do
        if math.abs(a[index] - b[index]) > 0.004 then return true end
    end
    return false
end

local function migrateTheme()
    local custom = colorsDiffer(db.background, defaultBackground) or colorsDiffer(db.borderColor, defaultBorder)
        or colorsDiffer(db.minimalBorderColor, defaultBorder)
    if db.hudMatchTheme == nil then db.hudMatchTheme = not custom end
    local store = MaliFishingAccountDB
    if not store.themeMigrated then
        store.themeMigrated = true
        if colorsDiffer(db.borderColor, defaultBorder) then
            store.maliColors.accent = { db.borderColor[1], db.borderColor[2], db.borderColor[3] }
        end
    end
end

local function applyDefaults()
    for field, value in pairs(settingDefaults) do
        if db[field] == nil then db[field] = value end
    end
    if not db.background then db.background = copyColor(defaultBackground) end
    if not db.borderColor then db.borderColor = copyColor(defaultBorder) end
    if not db.minimalBorderColor then db.minimalBorderColor = copyColor(defaultBorder) end
    if not db.presentationColorsV1 then
        db.background = copyColor(defaultBackground)
        db.borderColor = copyColor(defaultBorder)
        db.minimalBorderColor = copyColor(defaultBorder)
        db.presentationColorsV1 = true
    end
end

events:SetScript('OnEvent', function(_, event, arg, success)
    if event == 'PLAYER_LOGIN' then
        MaliFishingDB = MaliFishingDB or {}
        db = MaliFishingDB
        applyDefaults()
        MaliFishingAccountDB = MaliFishingAccountDB or {}
        ns.style.Init(MaliFishingAccountDB)
        migrateTheme()
        ns.style.Apply()
        ns.style.Settle()
        db.history = db.history or {}
        db.containers = db.containers or {}
        db.records = db.records or {}
        ns.account.link()
        db.targetIconSize = math.max(12, math.min(36, math.floor((tonumber(db.targetIconSize) or 18) + 0.5)))
        db.minimalTargetIconSize = math.max(12, math.min(36,
            math.floor((tonumber(db.minimalTargetIconSize) or db.targetIconSize) + 0.5)))
        db.borderThickness = math.max(1, math.min(4, math.floor((tonumber(db.borderThickness) or 1) + 0.5)))
        if not db.minimalBorderSolid then
            db.minimalBorderSolid = true
            db.minimalBorderThickness = 1
        end
        db.minimalBorderThickness = math.max(1, math.min(4,
            math.floor((tonumber(db.minimalBorderThickness) or 1) + 0.5)))
        if not db.nativeKeyMigrated and not InCombatLockdown() then
            db.nativeKeyMigrated = true
            local legacy = db.key
            if legacy and not boundKey() then
                local existing = GetBindingAction(legacy)
                if not existing or existing == '' then
                    if SetBinding(legacy, action) then
                        SaveBindings(GetCurrentBindingSet())
                    end
                else
                    ns.Print('Previous key is already assigned. Set Cast / Reel in WoW Keybindings.')
                end
            end
        end
        updateAppearance()
        applyHUDPosition()
        placeMini()
        clickMode()
        sync()
        visibility()
        if db.weapons then C_Timer.After(3, function() ns.swap.resume(1) end) end
        local ticks = 0
        C_Timer.NewTicker(1, function()
            if active then updateRates() end
            ticks = ticks + 1
            if ticks >= 15 then
                ticks = 0
                if hud:IsShown() and auctionVisible() then redraw() end
            end
        end)
    elseif event == 'UPDATE_BINDINGS' and db then
        soft(line)
        sync()
        if panel:IsShown() then refreshOptions() end
    elseif event == 'PLAYER_LOGOUT' then
        audio.update(false)
        soft(false)
    elseif event == 'GLOBAL_MOUSE_DOWN' and arg == 'RightButton' then
        rightDown()
    elseif event == 'GLOBAL_MOUSE_UP' and arg == 'RightButton' then
        rightUp()
    elseif event == 'PLAYER_REGEN_DISABLED' then
        lastTap, mouseDown = nil, nil
        restoreGeneration = restoreGeneration + 1
        if weapons then restoreWeapons(true) end
    elseif event == 'PLAYER_REGEN_ENABLED' then
        clearMouse()
        line = fishing()
        audio.update(line)
        soft(line)
        clickMode()
        sync()
        if weapons then ns.swap.afterCombat() end
    elseif event == 'CVAR_UPDATE' then
        for key, entry in pairs(audio.saved) do
            if tostring(arg):lower() == key:lower() and not audio.writing[key]
                and tonumber(GetCVar(key)) ~= entry.applied then audio.saved[key] = nil end
        end
        if tostring(arg):lower() == 'actionbuttonusekeydown' then
            if not InCombatLockdown() then clickMode() end
        end
    elseif event == 'PLAYER_EQUIPMENT_CHANGED' and arg == 16 and not rod(equipped(16)) then
        if weapons and not restoring and not weapons.restoring and not weapons.mainBack then ns.swap.keep(nil) end
        pause(GetTime())
        visibility()
        updateRates()
    elseif event == 'ZONE_CHANGED' or event == 'ZONE_CHANGED_NEW_AREA' or event == 'ZONE_CHANGED_INDOORS' then
        if active and active.spot ~= current() then
            pause(GetTime())
        end
        visibility()
        redraw()
    elseif event == 'UNIT_SPELLCAST_CHANNEL_START' and arg == 'player' and fishing() then
        line, browse = true, false
        if db.onlyFishing then db.hidden = false end
        journal.armed = nil
        pending, cast = nil, nil
        audio.update(true)
        restoreGeneration = restoreGeneration + 1
        local now = GetTime()
        cast = current()
        if not active or active.spot ~= cast or (active.deadline and now >= active.deadline) then
            pause(now)
            active = { spot = cast, started = now }
        end
        active.deadline = nil
        if not InCombatLockdown() then
            soft(true)
            sync()
        end
        visibility()
        updateRates()
    elseif event == 'UNIT_SPELLCAST_CHANNEL_STOP' and arg == 'player' and line then
        line = false
        audio.update(false)
        if not InCombatLockdown() then scheduleRestore() end
        if active then
            local period, deadline = active, GetTime() + 5
            period.deadline = deadline
            C_Timer.After(5, function()
                if active == period and period.deadline == deadline then
                    pause(deadline)
                    updateRates()
                    visibility()
                end
            end)
        end
        soft(false)
        sync()
    elseif event == 'LOOT_READY' or event == 'LOOT_OPENED' then
        if event == 'LOOT_OPENED' then lootOpen = true end
        if fresh.attempt and not (IsFishingLoot and IsFishingLoot()) then fresh.attempt = nil end
        captureLoot()
        if not pending then journal.capture() end
    elseif event == 'BAG_UPDATE_DELAYED' then
        if db.openCaught and not pending and not lootOpen then fresh.settle() end
        if panel:IsShown() then refreshOptions() end
    elseif event == 'LOOT_SLOT_CLEARED' and pending then
        local item = pending.slots[arg]
        if item then
            local area = pending.spot
            local history = db.history[area.key]
            if not history then
                history = { zone = area.zone, label = area.label, items = {} }
                db.history[area.key] = history
            end
            area.items[item.id] = (area.items[item.id] or 0) + item.count
            history.items[item.id] = (history.items[item.id] or 0) + item.count
            ns.account.touch()
            if pending.received then
                pending.received[item.id] = (pending.received[item.id] or 0) + item.count
            end
            pending.slots[arg] = nil
            redraw()
            if journal.refresh then journal.refresh() end
        end
    elseif event == 'LOOT_SLOT_CLEARED' then
        journal.cleared(arg)
    elseif event == 'LOOT_CLOSED' then
        journal.closed()
        if pending and pending.before and next(pending.received) then
            fresh.queue[#fresh.queue + 1] = { before = pending.before, items = pending.received, deadline = GetTime() + 2 }
        end
        pending, lootOpen = nil, false
    elseif event == 'GET_ITEM_INFO_RECEIVED' and success then
        if spot and hud:IsShown() and (spot.items[arg] or (db.expanded and breakdown()[arg])) then redraw() end
        if journal.refresh then journal.refresh() end
    end
end)


-- Browser and independently attributed container loot.
do
    local function itemName(id)
        db.itemNames = db.itemNames or {}
        local name = itemInfo and itemInfo(id)
        if name then
            db.itemNames[id] = name
            return name
        end
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        return db.itemNames[id] or ('Item ' .. tostring(id))
    end
    local function auctionPrice(id)
        local api = Auctionator and Auctionator.API and Auctionator.API.v1
        if api and api.GetAuctionPriceByItemID then
            local ok, value = pcall(api.GetAuctionPriceByItemID, addon, id)
            if ok and type(value) == 'number' and value > 0 then return value end
        end
    end
    local function valueOf(items)
        local vendor, ah, known, total = 0, 0, 0, 0
        for id, count in pairs(items) do
            total = total + count
            local sell
            if itemInfo then
                local _, _, _, _, _, _, _, _, _, _, price = itemInfo(id)
                sell = price
            end
            vendor = vendor + (sell or 0) * count
            local price = auctionPrice(id)
            if price then ah, known = ah + price * count, known + count end
        end
        return vendor, ah, known, total
    end
    local function money(copper)
        return ('%dg %02ds'):format(math.floor(copper / 10000), math.floor(copper / 100) % 100)
    end
    local function entryLabel(key, entry)
        return entry.label or (type(key) == 'string' and key:match('^[^:]*:(.*)$')) or entry.zone or tostring(key)
    end

    local browser = CreateFrame('Frame', 'MaliFishingBrowser', UIParent)
    ns.style.ScaleWindow(browser)
    browser:SetSize(660, 452)
    browser:SetPoint('CENTER')
    browser:SetFrameStrata('DIALOG')
    browser:SetFrameLevel(110)
    browser:SetClampedToScreen(true)
    browser:SetMovable(true)
    browser:EnableMouse(true)
    browser:RegisterForDrag('LeftButton')
    browser:SetScript('OnDragStart', browser.StartMoving)
    browser:SetScript('OnDragStop', browser.StopMovingOrSizing)
    ns.ui.Skin(browser)
    ns.style.Divider(browser, -40)
    browser:Hide()
    UISpecialFrames = UISpecialFrames or {}
    table.insert(UISpecialFrames, 'MaliFishingBrowser')
    local heading = label(browser, 'GameFontNormalLarge')
    place(heading, browser, 16, -14)
    heading:SetText('MaliFishing Data Browser')
    ns.style.CloseButton(browser)
    local view, selectedKey, page = 'Catches', nil, 1
    local tabs, choices, rows = {}, {}, {}
    local refresh, buildChoices
    browser.query = ''
    local caption = label(browser, 'GameFontNormal')
    place(caption, browser, 16, -80)
    caption:SetWidth(600)
    local summary = label(browser)
    place(summary, browser, 16, -114)
    summary:SetWidth(625)
    summary:SetWordWrap(true)
    local headers = {}
    for i, spec in ipairs({ { 0, 340 }, { 348, 88 }, { 446, 178 } }) do
        headers[i] = label(browser, 'GameFontNormal')
        place(headers[i], browser, 16 + spec[1], -145)
        headers[i]:SetWidth(spec[2])
        if i > 1 then headers[i]:SetJustifyH('RIGHT') end
    end
    local content = CreateFrame('Frame', nil, browser)
    content:SetSize(628, 246)
    place(content, browser, 16, -165)
    local rowHeight = 22
    local rowCount = math.floor(content:GetHeight() / rowHeight)
    for i = 1, rowCount do
        local row = CreateFrame('Button', nil, content)
        row:SetSize(628, rowHeight)
        place(row, content, 0, -(i - 1) * rowHeight)
        row:RegisterForClicks('RightButtonUp')
        row.icon = row:CreateTexture(nil, 'ARTWORK')
        row.icon:SetSize(18, 18)
        row.icon:SetPoint('LEFT')
        row.cells = {}
        for col, spec in ipairs({ { 24, 316 }, { 348, 88 }, { 446, 178 } }) do
            local cell = label(row)
            cell:SetPoint('LEFT', row, 'LEFT', spec[1], 0)
            cell:SetWidth(spec[2])
            if col > 1 then cell:SetJustifyH('RIGHT') end
            row.cells[col] = cell
        end
        row:SetScript('OnClick', function(self)
            if self.id then db.targetItem = self.id; redraw(); refresh() end
        end)
        row:SetScript('OnEnter', function(self)
            if not self.detail then return end
            GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
            GameTooltip:AddLine(self.detail, 1, 1, 1, true)
            if self.id then GameTooltip:AddLine('Right-click to pin this catch.', 1, 0.82, 0) end
            GameTooltip:Show()
        end)
        row:SetScript('OnLeave', hideHint)
        row:SetScript('OnHide', hideHint)
        rows[i] = row
    end
    local picker = ns.ui.Dropdown(browser, 300, function()
        choices = buildChoices()
        local entries = {}
        local needle = view == 'Compare' and browser.query ~= '' and browser.query:lower() or nil
        for _, choice in ipairs(choices) do
            if not needle or choice.name:lower():find(needle, 1, true) then
                entries[#entries + 1] = { value = choice.key, label = choice.name,
                    zone = choice.entry.zone, isZone = choice.entry.isZone }
            end
        end
        return entries
    end, function() return selectedKey end, function(value)
        selectedKey, page = value, 1
        if browser.search and browser.search:GetText() ~= '' then browser.search:SetText('') end
        refresh()
    end)
    place(picker, browser, 82, -71)
    browser.search = CreateFrame('EditBox', nil, browser, 'InputBoxTemplate')
    browser.search:SetSize(240, 24)
    place(browser.search, browser, 392, -72)
    browser.search:SetAutoFocus(false)
    browser.search:SetMaxLetters(60)
    browser.search:SetScript('OnTextChanged', function(self, userInput)
        browser.query = self:GetText() or ''
        if userInput and view == 'Compare' then picker:Open() end
    end)
    browser.search:SetScript('OnEscapePressed', function(self)
        self:SetText('')
        self:ClearFocus()
    end)
    browser.search:SetScript('OnEnterPressed', function(self)
        local matches = {}
        local needle = browser.query:lower()
        for _, choice in ipairs(buildChoices()) do
            if needle == '' or choice.name:lower():find(needle, 1, true) then matches[#matches + 1] = choice end
        end
        if #matches == 1 then
            selectedKey, page = matches[1].key, 1
            ns.ui.CloseMenus()
            self:SetText('')
            refresh()
        end
        self:ClearFocus()
    end)
    ns.style.EditBox(browser.search, 'Search catches...', true)
    browser.search:Hide()
    local previous = control(browser, '<', 28, function() page = page - 1; refresh() end)
    previous:ClearAllPoints()
    previous:SetPoint('TOP', browser, 'TOP', -50, -418)
    local nextPage = control(browser, '>', 28, function() page = page + 1; refresh() end)
    nextPage:ClearAllPoints()
    nextPage:SetPoint('TOP', browser, 'TOP', 50, -418)
    local pageLabel = label(browser)
    pageLabel:SetWidth(60)
    pageLabel:SetJustifyH('CENTER')
    pageLabel:SetPoint('TOP', browser, 'TOP', 0, -422)

    local function groups()
        local result = {}
        for key, entry in pairs(ns.account.history()) do
            local zone = type(entry.zone) == 'string' and entry.zone ~= '' and entry.zone or 'Unknown zone'
            local group = result[key]
            if not group then
                group = { key = key, name = entryLabel(key, entry) or 'Unknown area', zone = zone, items = {} }
                result[key] = group
            end
            local zoneKey = 'zone:' .. zone
            local zoneGroup = result[zoneKey]
            if not zoneGroup then
                zoneGroup = { key = zoneKey, name = zone .. ' (entire zone)', zone = zone, isZone = true, items = {} }
                result[zoneKey] = zoneGroup
            end
            for id, count in pairs(entry.items or {}) do
                group.items[id] = (group.items[id] or 0) + count
                zoneGroup.items[id] = (zoneGroup.items[id] or 0) + count
            end
        end
        return result
    end
    local function sorted(source)
        local result = {}
        for key, entry in pairs(source) do
            result[#result + 1] = { key = key, name = entry.name or itemName(key), entry = entry }
        end
        table.sort(result, function(a, b) return a.name < b.name end)
        return result
    end
    buildChoices = function()
        if view == 'Catches' then
            return sorted(groups())
        elseif view == 'Containers' then
            return sorted(ns.account.containers())
        elseif view == 'Compare' then
            local items = {}
            for _, entry in pairs(ns.account.history()) do
                for id in pairs(entry.items or {}) do items[id] = { name = itemName(id) } end
            end
            return sorted(items)
        end
        return {}
    end
    refresh = function()
        if not db or not browser:IsShown() then return end
        local list = {}
        for name, tab in pairs(tabs) do
            ns.style.SetButtonActive(tab, name == view)
        end
        picker:SetShown(view ~= 'Records')
        browser.search:SetShown(view == 'Compare')
        caption:SetText(view == 'Compare' and 'Catch:' or view == 'Containers' and 'Type:' or view == 'Records' and 'Personal bests' or 'Place:')
        headers[1]:SetText(view == 'Compare' and 'Location' or 'Item')
        headers[2]:SetText('Count')
        headers[3]:SetText('Percentage')
        choices = buildChoices()
        if view == 'Compare' and not selectedKey and db.targetItem then
            for _, candidate in ipairs(choices) do
                if candidate.key == db.targetItem then selectedKey = db.targetItem; break end
            end
        end
        local selected = view == 'Catches' and selectedKey and ns.account.history()[selectedKey]
        if selected and entryLabel(selectedKey, selected) == selected.zone then
            selectedKey = 'zone:' .. selected.zone
        end
        local choice
        for _, candidate in ipairs(choices) do
            if candidate.key == selectedKey then choice = candidate; break end
        end
        if not choice then
            for _, candidate in ipairs(choices) do
                local entry = candidate.entry
                if not (entry and (entry.isZone or (view == 'Catches' and candidate.name == entry.zone))) then
                    choice = candidate
                    break
                end
            end
        end
        choice = choice or choices[1]
        selectedKey = choice and choice.key
        picker:Update()
        if view == 'Catches' then
            local items = choice and choice.entry.items or {}
            local vendor, ah, known, total = valueOf(items)
            summary:SetText(('%d catch units | Vendor %s | AH %s (%d/%d priced)'):format(
                total, money(vendor), money(ah), known, total))
            for id, count in pairs(items) do
                list[#list + 1] = { id = id, count = count, name = itemName(id), a = tostring(count),
                    b = ('%.1f%%'):format(total > 0 and count * 100 / total or 0) }
            end
            table.sort(list, function(a, b)
                if a.count ~= b.count then return a.count > b.count end
                return a.name < b.name
            end)
        elseif view == 'Compare' then
            headers[2]:SetText('Caught / total')
            headers[3]:SetText('Observed %')
            summary:SetText('Compare recorded locations for the selected catch. Sample sizes matter.')
            for _, group in pairs(groups()) do
                local total = 0
                for _, count in pairs(group.items) do total = total + count end
                local count = selectedKey and (group.items[selectedKey] or 0) or 0
                if count > 0 and selectedKey and not group.isZone then
                    list[#list + 1] = { name = group.name, odds = count / total,
                        a = ('%d / %d'):format(count, total), b = ('%.1f%%'):format(count * 100 / total) }
                end
            end
            table.sort(list, function(a, b)
                if a.odds ~= b.odds then return a.odds > b.odds end
                return a.name < b.name
            end)
        elseif view == 'Containers' then
            headers[2]:SetText('Item units')
            headers[3]:SetText('Openings with item')
            local entry = choice and choice.entry
            local caught = 0
            if choice then
                for _, area in pairs(ns.account.history()) do caught = caught + ((area.items or {})[choice.key] or 0) end
            end
            if entry then
                local vendor, ah, known, total = valueOf(entry.items)
                summary:SetText(('%d caught | %d verified openings | Contents: Vendor %s | AH %s (%d/%d priced)')
                    :format(caught, entry.openings, money(vendor), money(ah), known, total))
            else
                summary:SetText('No verified container openings recorded yet.')
            end
            if entry then
                for id, count in pairs(entry.items) do
                    local hits = entry.hits[id] or 0
                    list[#list + 1] = { id = id, name = itemName(id), a = tostring(count), rate = hits / entry.openings, units = count,
                        b = ('%d / %d (%.1f%%)'):format(hits, entry.openings, hits * 100 / entry.openings) }
                end
                table.sort(list, function(a, b)
                    if a.rate ~= b.rate then return a.rate > b.rate end
                    if a.units ~= b.units then return a.units > b.units end
                    return a.name < b.name
                end)
            end
        else
            headers[1]:SetText('Record / location')
            headers[2]:SetText('Rate')
            headers[3]:SetText('Sample')
            summary:SetText('Best area-session rates after 10+ minutes of fishing. AH requires complete price coverage.')
            for _, record in pairs(ns.account.records()) do
                list[#list + 1] = { name = record.name .. ' - ' .. record.area .. (record.character and (' (' .. record.character .. ')') or ''),
                    a = record.money and (money(record.value) .. '/hr') or ('%.1f/hr'):format(record.value),
                    b = ('%d catches / %.1f min'):format(record.units, record.seconds / 60) }
            end
            table.sort(list, function(a, b) return a.name < b.name end)
        end
        local pages = math.max(1, math.ceil(#list / rowCount))
        page = math.max(1, math.min(page, pages))
        for i, row in ipairs(rows) do
            local entry = list[(page - 1) * rowCount + i]
            row.id = entry and entry.id
            row.detail = entry and (entry.name .. '\n' .. entry.a .. ' | ' .. entry.b)
            row.cells[1]:SetText(entry and entry.name or (i == 1 and 'No data for this view yet.' or ''))
            row.cells[2]:SetText(entry and entry.a or '')
            row.cells[3]:SetText(entry and entry.b or '')
            row.icon:SetShown(row.id ~= nil)
            if row.id then
                local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(row.id)
                row.icon:SetTexture(icon or 134400)
            end
        end
        previous:SetEnabled(page > 1)
        nextPage:SetEnabled(page < pages)
        pageLabel:SetText(('%d / %d'):format(page, pages))
    end
    journal.refresh = refresh
    journal.toggle = function() browser:SetShown(not browser:IsShown()); refresh() end
    journal.open = function()
        browser:Show()
        ns.ui.Front(browser)
        refresh()
    end
    for i, name in ipairs({ 'Catches', 'Compare', 'Containers', 'Records' }) do
        local tab = name
        tabs[name] = control(browser, name, 102, function()
            view, selectedKey, page = tab, nil, 1
            browser.search:SetText('')
            CloseDropDownMenus(); ns.ui.CloseMenus()
            refresh()
        end)
        place(tabs[name], browser, 16 + (i - 1) * 108, -43)
        tabs[name]:SetHeight(24)
        ns.style.Tab(tabs[name])
    end
    browser:EnableMouseWheel(true)
    browser:SetScript('OnMouseWheel', function(_, delta) page = page - delta; refresh() end)
    browser:SetScript('OnShow', refresh)
    browser:HookScript('OnShow', function(self) ns.ui.Front(self) end)
    browser:SetScript('OnHide', function() CloseDropDownMenus(); ns.ui.CloseMenus() end)
    local openBrowser = control(panel, 'Data browser', 171, journal.toggle)
    place(openBrowser, panel, 195, -48)
    local openGuide = control(panel, 'Guide', 171, function()
        ns.ui.CloseMenus()
        if ns.guide then ns.guide.Toggle() end
    end)
    place(openGuide, panel, 374, -48)
    openGuide:SetHeight(25)
    openBrowser:SetHeight(25)

    function journal.capture()
        if journal.opening or not journal.armed then return end
        local armed = journal.armed
        if GetTime() > armed.deadline then
            journal.armed = nil
            journal.status = 'Container input expired; no opening recorded.'
            return
        end
        if not armed.guid or not GetLootSourceInfo then
            journal.status = 'No item GUID/source API: opening excluded rather than guessed.'
            return
        end
        local slots, matched = {}, false
        for slot = 1, GetNumLootItems() do
            local link = GetLootSlotLink(slot)
            local id = link and tonumber(link:match('item:(%d+)'))
            local sources = { pcall(GetLootSourceInfo, slot) }
            if not sources[1] then
                journal.status = 'Loot-source query failed; opening excluded.'
                return
            end
            table.remove(sources, 1)
            local slotMatched = false
            for i = 1, #sources, 2 do
                if sources[i] == armed.guid then
                    matched, slotMatched = true, true
                    if id then
                        local _, _, count = GetLootSlotInfo(slot)
                        slots[slot] = { id = id, count = count or 1 }
                    end
                    break
                end
            end
            if id and not slotMatched then
                journal.status = 'An item source was not verified; entire opening excluded.'
                return
            end
        end
        if matched then
            journal.opening = { id = armed.id, slots = slots, looted = {} }
            journal.armed = nil
            journal.status = 'Container source verified; waiting for loot to finish.'
        else
            journal.status = 'Loot source did not match the fresh container; opening excluded.'
        end
    end
    function journal.cleared(slot)
        local opening = journal.opening
        local item = opening and opening.slots[slot]
        if item then
            opening.looted[item.id] = (opening.looted[item.id] or 0) + item.count
            opening.slots[slot] = nil
        end
    end
    MaliFishingAPI = {
        version = 1,
        ArmContainer = function(id, guid)
            if not db or line or pending or type(id) ~= 'number' or type(guid) ~= 'string' then return false end
            journal.armed = { id = id, guid = guid, deadline = GetTime() + 3 }
            journal.status = 'Container armed by another addon; waiting for matching loot source.'
            return true
        end,
    }
    function journal.closed()
        local opening = journal.opening
        journal.opening, journal.armed = nil, nil
        if not opening then return end
        if next(opening.slots) then
            journal.status = 'Incomplete container loot excluded to avoid duplicate or partial openings.'
            return
        end
        for _, source in ipairs({ journal.containers, db.containers }) do
            local entry = source[opening.id]
            if not entry then
                entry = { openings = 0, items = {}, hits = {} }
                source[opening.id] = entry
            end
            entry.openings = entry.openings + 1
            for id, count in pairs(opening.looted) do
                entry.items[id] = (entry.items[id] or 0) + count
                entry.hits[id] = (entry.hits[id] or 0) + 1
            end
        end
        ns.account.touch()
        journal.status = 'Recorded verified opening: ' .. itemName(opening.id)
        refresh()
    end
    -- Personal bests
    local function saveBest(area, seconds, units, key, name, value, isMoney)
        for _, source in ipairs({ journal.records, db.records }) do
            if not source[key] or value > source[key].value then
                source[key] = { name = name, value = value, money = isMoney,
                    area = area.label, seconds = seconds, units = units }
                if source == db.records then ns.account.touch() end
            end
        end
    end

    local function recordBests()
        if not db then return end
        journal.records = journal.records or {}
        for _, area in pairs(areas) do
            local seconds = elapsed(area, GetTime())
            if seconds >= 600 then
                local _, ah, known, units = valueOf(area.items)
                saveBest(area, seconds, units, 'cph', 'Catches', units * 3600 / seconds)
                if units > 0 and known == units then
                    saveBest(area, seconds, units, 'ah', 'AH estimate', ah * 3600 / seconds, true)
                end
                if db.targetItem then
                    saveBest(area, seconds, units, 'item:' .. db.targetItem, itemName(db.targetItem),
                        (area.items[db.targetItem] or 0) * 3600 / seconds)
                end
            end
        end
    end
    local coverage = CreateFrame('Button', nil, hud)
    coverage:SetAllPoints(ahLine)
    coverage:SetFrameLevel(hud:GetFrameLevel() + 8)
    coverage:Hide()
    coverage:SetScript('OnEnter', function(self)
        local items = spot and spot.items or {}
        local _, _, known, total = valueOf(items)
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:AddLine(('Auctionator prices: %d/%d catch units'):format(known, total))
        local missing = {}
        for id, count in pairs(items) do
            if not auctionPrice(id) then missing[#missing + 1] = itemName(id) .. ' x' .. count end
        end
        table.sort(missing)
        for _, text in ipairs(missing) do GameTooltip:AddLine(text, 1, 1, 1) end
        GameTooltip:AddLine('Unpriced catches are excluded, not valued at zero.', 1, 0.82, 0)
        GameTooltip:Show()
    end)
    coverage:SetScript('OnLeave', hideHint)
    coverage:SetScript('OnHide', hideHint)
    C_Timer.NewTicker(5, function()
        if not db then return end
        coverage:SetShown(auctionVisible())
        if active then recordBests() end
        refresh()
    end)
    local function wipeData(accountWide)
        if line or fishing() or pending or lootOpen or journal.opening then
            ns.Print('Finish fishing and close loot before resetting. Nothing deleted.')
            return
        end
        pause(GetTime())
        areas, db.history, db.containers, db.records = {}, {}, {}, {}
        ns.account.touch()
        if accountWide then ns.account.wipeAll() end
        ns.account.link()
        journal.containers, journal.records = {}, {}
        journal.armed, cast, spot, totals = nil, nil, nil, nil
        journal.status = 'Fishing data reset.'
        selectedKey, page = nil, 1
        visibility()
        redraw()
        refresh()
        ns.Print(accountWide and 'Account-wide fishing data deleted. Other characters are cleared when they next log in. Settings and keybinds kept.'
            or 'Fishing data deleted for this character. Settings and keybinds kept.')
    end
    StaticPopupDialogs['MALIFISHING_DELETE_CHARACTER'] = {
        text = 'ARE YOU SURE? THIS IS IRREVERSIBLE!\n\nDelete all fishing history, container records, personal bests, and current session data for this character only? Your other characters keep their data.\n\nSettings and keybinds will be kept.',
        button1 = 'Delete character data', button2 = 'Cancel',
        OnAccept = function() wipeData(false) end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    StaticPopupDialogs['MALIFISHING_DELETE_ACCOUNT'] = {
        text = 'ARE YOU SURE? THIS IS IRREVERSIBLE!\n\nDelete all fishing history, container records and personal bests for EVERY character on this account? Your other characters are cleared the next time they log in.\n\nSettings and keybinds will be kept.',
        button1 = 'Delete account-wide data', button2 = 'Cancel',
        OnAccept = function() wipeData(true) end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    local chooser = CreateFrame('Frame', 'MaliFishingResetChooser', UIParent)
    ns.style.ScaleWindow(chooser)
    chooser:SetSize(340, 190)
    chooser:SetPoint('CENTER')
    chooser:SetFrameStrata('FULLSCREEN_DIALOG')
    chooser:EnableMouse(true)
    ns.ui.Skin(chooser)
    chooser:Hide()
    table.insert(UISpecialFrames, 'MaliFishingResetChooser')
    local chooserTitle = label(chooser, 'GameFontNormalLarge')
    place(chooserTitle, chooser, 16, -14)
    chooserTitle:SetText('Delete fishing data')
    local chooserText = label(chooser, 'GameFontHighlightSmall')
    place(chooserText, chooser, 16, -44)
    chooserText:SetWidth(308)
    chooserText:SetJustifyH('LEFT')
    chooserText:SetText('What do you want to delete? You will be asked to confirm.')
    local characterOnly = control(chooser, 'Character data only', 308, function()
        chooser:Hide()
        StaticPopup_Show('MALIFISHING_DELETE_CHARACTER')
    end)
    place(characterOnly, chooser, 16, -78)
    characterOnly:SetHeight(25)
    local accountWide = control(chooser, 'Account-wide data', 308, function()
        chooser:Hide()
        StaticPopup_Show('MALIFISHING_DELETE_ACCOUNT')
    end)
    place(accountWide, chooser, 16, -110)
    accountWide:SetHeight(25)
    local chooserCancel = control(chooser, 'Cancel', 308, function() chooser:Hide() end)
    place(chooserCancel, chooser, 16, -142)
    chooserCancel:SetHeight(25)
    local resetData = control(panel, 'Reset fishing data', 150, function()
        chooser:Show()
        ns.ui.StyleButtons(chooser)
    end)
    place(resetData, panel, 124, -522)
    resetData:SetHeight(25)
    ns.style.SetButtonDanger(resetData, true)
end


do
    local capture = CreateFrame('Frame', nil, UIParent)
    capture:SetAllPoints(UIParent)
    capture:SetFrameStrata('FULLSCREEN_DIALOG')
    capture:EnableMouse(true)
    capture:EnableMouseWheel(true)
    capture:Hide()
    local shade = capture:CreateTexture(nil, 'BACKGROUND')
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.45)
    local box = CreateFrame('Frame', nil, capture)
    ns.style.ScaleWindow(box)
    box:SetSize(380, 166)
    box:SetPoint('CENTER')
    ns.ui.Skin(box)
    local title = label(box, 'GameFontNormalLarge')
    place(title, box, 16, -16)
    title:SetText('Set fishing keybind')
    local instructions = label(box)
    place(instructions, box, 16, -48)
    instructions:SetWidth(348)
    instructions:SetWordWrap(true)
    instructions:SetText('Press a key or mouse button. Modifiers are supported.\nEscape cancels without changes.\nThis replaces your current fishing binding(s).')
    local currentKey = label(box)
    place(currentKey, box, 16, -99)
    local readyAt = 0
    local waiting = false
    local captureSerial = 0

    local function notify(text)
        hint:SetText(text)
        keyText:SetText('Fishing key: ' .. keyLabel(boundKey()))
    end
    local function restoreBindings(keys, key, previous)
        if InCombatLockdown() then return end
        if key then SetBinding(key, previous ~= '' and previous or nil) end
        for _, old in ipairs(keys) do SetBinding(old, action) end
        soft(line)
        sync()
    end
    local function applyBinding(key, expected)
        if InCombatLockdown() then
            notify('Keybind changes are unavailable during combat.')
            return
        end
        local previous = key and (GetBindingAction(key) or '') or ''
        if key and previous ~= expected then
            notify('That binding changed. Click Set keybind to try again.')
            return
        end
        local keys = { GetBindingKey(action) }
        if key and not SetBindingClick(key, 'MaliFishingButton', 'LeftButton') then
            notify('That input could not be bound. Existing bindings kept.')
            return
        end
        for _, old in ipairs(keys) do
            if old ~= key and not SetBinding(old) then
                restoreBindings(keys, key, previous)
                notify('Could not replace the binding. Previous bindings restored.')
                return
            end
        end
        local ok = pcall(SaveBindings, GetCurrentBindingSet())
        if not ok then
            restoreBindings(keys, key, previous)
            notify('Could not save the binding. Previous bindings restored in memory.')
            return
        end
        soft(line)
        sync()
        if panel:IsShown() then refreshOptions() end
        notify('')
    end
    StaticPopupDialogs['MALIFISHING_BIND_CONFLICT'] = {
        text = '%s is currently assigned to:\n%s\n\nReplace it with MaliFishing Cast / Reel?',
        button1 = 'Replace', button2 = 'Cancel',
        OnAccept = function(_, data)
            if data then applyBinding(data.key, data.previous) end
        end,
        OnCancel = function() notify('') end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    local function cancelCapture()
        capture:Hide()
        notify('')
    end
    local function acceptInput(key)
        if not capture:IsShown() or GetTime() < readyAt then return end
        if InCombatLockdown() then
            capture:Hide()
            notify('Keybind capture cancelled: entered combat.')
            return
        end
        if key == 'ESCAPE' then cancelCapture(); return end
        if waiting then return end
        if key == 'LSHIFT' or key == 'RSHIFT' or key == 'LCTRL' or key == 'RCTRL'
            or key == 'LALT' or key == 'RALT' or key == 'UNKNOWN' then return end
        local combo = (IsAltKeyDown() and 'ALT-' or '')
            .. (IsControlKeyDown() and 'CTRL-' or '')
            .. (IsShiftKeyDown() and 'SHIFT-' or '') .. key
        waiting = true
        local serial = captureSerial
        local deadline = GetTime() + 10
        local function finish()
            if serial ~= captureSerial or not capture:IsShown() or not waiting then return end
            if InCombatLockdown() then
                capture:Hide()
                notify('Keybind capture cancelled: entered combat.')
                return
            end
            local mouse = tonumber(key:match('^BUTTON(%d+)$'))
            local held = mouse and IsMouseButtonDown(mouse)
                or (not mouse and key ~= 'MOUSEWHEELUP' and key ~= 'MOUSEWHEELDOWN'
                    and IsKeyDown and IsKeyDown(key))
            if held then
                if GetTime() >= deadline then cancelCapture(); return end
                C_Timer.After(0.05, finish)
                return
            end
            local previous = GetBindingAction(combo) or ''
            capture:Hide()
            if previous ~= '' and previous ~= action then
                local name = GetBindingText and GetBindingText(previous, 'BINDING_NAME_') or previous
                StaticPopup_Show('MALIFISHING_BIND_CONFLICT', keyLabel(combo), name,
                    { key = combo, previous = previous })
            else
                applyBinding(combo, previous)
            end
        end
        C_Timer.After(0, finish)
    end
    capture:SetScript('OnKeyDown', function(_, key) acceptInput(key) end)
    capture:SetScript('OnMouseDown', function(_, button)
        local names = { LeftButton = 'BUTTON1', RightButton = 'BUTTON2', MiddleButton = 'BUTTON3' }
        local key = names[button] or (button and button:match('^Button(%d+)$'))
        if key and key:match('^%d+$') then key = 'BUTTON' .. key end
        if key then acceptInput(key) end
    end)
    capture:SetScript('OnMouseWheel', function(_, delta)
        if delta ~= 0 then acceptInput(delta > 0 and 'MOUSEWHEELUP' or 'MOUSEWHEELDOWN') end
    end)
    capture:SetScript('OnShow', function(self)
        if InCombatLockdown() then self:Hide(); return end
        readyAt = GetTime() + 0.15
        captureSerial = captureSerial + 1
        waiting = false
        self:EnableKeyboard(true)
        if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
        currentKey:SetText('Current: ' .. keyLabel(boundKey()))
        hint:SetText('')
        ClearOverrideBindings(owner)
        clearMouse()
    end)
    capture:SetScript('OnHide', function(self)
        captureSerial = captureSerial + 1
        waiting = false
        self:EnableKeyboard(false)
        if db and not InCombatLockdown() then soft(line); sync() end
    end)
    local cancel = control(box, 'Cancel', 90, cancelCapture)
    place(cancel, box, 274, -132)
    local clear = control(box, 'Clear binding', 110, function()
        capture:Hide()
        applyBinding(nil)
    end)
    place(clear, box, 16, -132)
    panel:HookScript('OnHide', function()
        capture:Hide()
        StaticPopup_Hide('MALIFISHING_BIND_CONFLICT')
    end)
    capture:RegisterEvent('PLAYER_REGEN_DISABLED')
    capture:SetScript('OnEvent', function()
        if capture:IsShown() then
            capture:Hide()
            notify('Keybind capture cancelled: entered combat.')
        end
        StaticPopup_Hide('MALIFISHING_BIND_CONFLICT')
    end)
    journal.startBinding = function()
        if InCombatLockdown() then
            notify('Keybind changes are unavailable during combat.')
            return
        end
        if line or fishing() then
            notify('Finish your current cast before setting a keybind.')
            return
        end
        StaticPopup_Hide('MALIFISHING_BIND_CONFLICT')
        capture:Show()
    end
end


do
    local function hookHUDInteraction(frame)
        for _, script in ipairs({
            'OnEnter', 'OnLeave', 'OnMouseDown', 'OnMouseUp',
            'OnMouseWheel', 'OnDragStart', 'OnDragStop',
        }) do
            if frame:HasScript(script) then
                frame:HookScript(script, refreshHUDPreview)
            end
        end
        for _, child in ipairs({ frame:GetChildren() }) do
            hookHUDInteraction(child)
        end
    end
    hookHUDInteraction(hud)
end
