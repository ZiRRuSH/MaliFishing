local _, ns = ...

ns.guide = {}
local guide = ns.guide
local window, content, scroll
local texts, buttons, rules = {}, {}, {}
local verifyText, color = ns.ui.color.verify, ns.ui.color
local gold, green, grey, teal = color.gold, color.green, color.grey, color.teal
local WHITE, SOFT = "|cffffffff", "|cffd4d0dc"
local tier = { orange = "|cffff8040", yellow = "|cffffff00", green = "|cff40c040", grey = "|cff808080", red = "|cffff4040" }
local factionLabels = { Auto = "My faction", A = "Alliance", H = "Horde" }

local function Settings()
    if type(MaliFishingDB) ~= "table" then return nil end
    MaliFishingDB.guide = MaliFishingDB.guide or {}
    local state = MaliFishingDB.guide
    if not factionLabels[state.faction] then state.faction = "Auto" end
    return state
end

local function Faction(state)
    if state.faction == "Auto" then return UnitFactionGroup("player") == "Horde" and "H" or "A" end
    return state.faction
end

-- Skills

local function ReadSkill(profession)
    local rank, cap
    if GetProfessions and GetProfessionInfo then
        local ok, _, _, _, fishing, cooking = pcall(GetProfessions)
        local index = ok and (profession == "Fishing" and fishing or cooking)
        if index then
            local info = { GetProfessionInfo(index) }
            rank, cap = info[3], info[4]
        end
    end
    if not rank and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, skillRank, _, _, skillCap = GetSkillLineInfo(i)
            if not header and name == profession then rank, cap = skillRank, skillCap end
        end
    end
    if type(rank) == "number" and type(cap) == "number" then return rank, cap end
end

-- Skill colors

local function ParseUps(text)
    local values = {}
    for number in string.gmatch(text or "", "%d+") do values[#values + 1] = tonumber(number) end
    if #values == 4 then return values end
end

local function UpsColor(skill, ups)
    if skill < ups[2] then return tier.orange end
    if skill < ups[3] then return tier.yellow end
    if skill < ups[4] then return tier.green end
    return tier.grey
end

local function ColoredUps(text)
    local ups = ParseUps(text)
    if not ups then return text end
    local parts = {}
    for i, color in ipairs({ tier.orange, tier.yellow, tier.green, tier.grey }) do
        parts[i] = color .. ups[i] .. "|r"
    end
    return table.concat(parts, " / ")
end

local function RequirementText(zone)
    local levels = ns.requirements and ns.requirements[zone]
    if not levels then return "" end
    return "  (skill " .. tier.orange .. levels[1] .. "|r / " .. tier.green .. levels[2] .. "|r)"
end

-- Layout

local STEP_GAP = 28

local function Text(value, font, indent, width, gap)
    guide.index = guide.index + 1
    local text = texts[guide.index]
    if not text then
        text = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetJustifyH("LEFT")
        text:SetJustifyV("TOP")
        texts[guide.index] = text
    end
    ns.style.Text(text, font or "GameFontHighlightSmall", 1)
    text:ClearAllPoints()
    text:SetPoint("TOPLEFT", indent or 0, guide.y)
    text:SetWidth(width or (guide.width - (indent or 0) - 24))
    text:SetSpacing(2)
    text:SetText(value)
    text:Show()
    if value:find("Needs Verification", 1, true) then guide.unverified = true end
    local height = text:GetStringHeight()
    guide.y = guide.y - height - (gap or 5)
    return height
end

local function Action(button)
    local action = button.action
    if action and action.run and action.enabled then action.run() end
end

local function Tip(button)
    local action = button.action
    if not action then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(action.heading or action.title)
    if action.tip then GameTooltip:AddLine(action.tip, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function Row(value, indent, actions, gap)
    local top = guide.y
    local height = Text(value, "GameFontHighlightSmall", indent, guide.width - (indent or 0) - 190, gap or 4)
    local hasActions = actions and #actions > 0
    local rowHeight = hasActions and math.max(height, 22) or height
    if hasActions then
        local text = texts[guide.index]
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", indent or 0, top - (rowHeight - height) / 2)
        guide.y = top - rowHeight - (gap or 4)
    end
    for i, action in ipairs(actions or {}) do
        guide.buttonIndex = guide.buttonIndex + 1
        local button = buttons[guide.buttonIndex]
        if not button then
            button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
            button:SetSize(82, 22)
            button:SetScript("OnClick", Action)
            button:SetScript("OnEnter", Tip)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
            if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
            buttons[guide.buttonIndex] = button
        end
        button.action = action
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", guide.width - 178 + (i - 1) * 88, top - (rowHeight - 22) / 2)
        button:SetText(action.title)
        button:SetEnabled(action.enabled and true or false)
        button:Show()
    end
    return height
end

-- Map pins

local function PinActions(npc)
    local hasCoords = type(npc.x) == "number" and type(npc.y) == "number"
    local tomtom = TomTom and TomTom.AddWaypoint and true or false
    local native = C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates and true or false
    local recipe = { name = "MaliFishing Guide" }
    local noCoords = "No coordinates yet for this NPC."
    return {
        {
            title = "TomTom", enabled = hasCoords and tomtom, heading = npc.name,
            tip = not hasCoords and noCoords or (not tomtom and "TomTom is not loaded. Use Map Pin instead." or nil),
            run = function() ns.catalog.Navigate(recipe, npc, false) end,
        },
        {
            title = "Map Pin", enabled = hasCoords and native, heading = npc.name,
            tip = not hasCoords and noCoords or (not native and "Native map pins are unavailable." or nil),
            run = function() ns.catalog.Navigate(recipe, npc, true) end,
        },
    }
end

local function NpcRow(key, indent)
    local npc = ns.recipeData.guide.npcs[key]
    if not npc then return end
    local place = type(npc.x) == "number" and string.format("%s  %.1f, %.1f", npc.zone, npc.x, npc.y) or npc.zone
    Row((indent and indent >= 24 and (grey .. "Nearby " .. (npc.label or "NPC") .. ":|r ") or "") .. gold .. npc.name .. "|r  " .. grey .. place .. "|r" .. (npc.verify and ("  " .. verifyText) or "")
        .. (npc.note and ("\n" .. grey .. npc.note .. "|r") or ""), indent, PinActions(npc))
end

local function NpcList(list, indent)
    for _, key in ipairs(list or {}) do NpcRow(key, indent) end
end

local function RankNpcs(rank, side, indent)
    NpcList(rank.npcs, indent)
    NpcList(side == "A" and rank.npcsA or rank.npcsH, indent)
end

local function RecipeVendors(zone, side, step, cookSteps)
    local wanted = {}
    for _, entry in ipairs(cookSteps) do
        if entry.from < step.to and entry.to > step.from then
            for _, recipe in ipairs(entry.recipes) do wanted[recipe.name] = true end
        end
    end
    local byId = ns.recipeData.vendorById
    local found, list = {}, {}
    for _, recipe in ipairs(ns.recipeData.recipes) do
        if wanted[recipe.name] and not recipe.guide then
            for _, id in ipairs(recipe.vendors or {}) do
                local vendor = byId[id]
                if vendor and vendor.zone == zone and (vendor.faction == "N" or vendor.faction == side) then
                    if not found[id] then
                        found[id] = { vendor = vendor, names = {} }
                        list[#list + 1] = found[id]
                    end
                    table.insert(found[id].names, recipe.name)
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.vendor.name < b.vendor.name end)
    return list
end

local function VendorRow(entry, indent)
    local vendor = entry.vendor
    local place = type(vendor.x) == "number" and string.format("%.1f, %.1f", vendor.x, vendor.y) or ""
    Row(teal .. "Recipe vendor:|r " .. gold .. vendor.name .. "|r  " .. grey .. place .. "|r"
        .. (vendor.verify and ("  " .. verifyText) or "")
        .. "\n" .. grey .. "Sells: " .. table.concat(entry.names, ", ") .. "|r", indent, PinActions(vendor))
end

local function RecipeRow(entry, indent)
    local value = "Cook: " .. entry.name
    if entry.ups then value = value .. "  " .. ColoredUps(entry.ups) end
    Row(value, indent, { {
        title = "Details", enabled = true, tip = "Open this recipe in the Recipe Finder.",
        run = function() ns.catalog.Show(entry.name) end,
    } })
end

-- Camp features shown at the skill level where their Blueprint can be used
local function CampRows(profession, from, to, indent)
    local camp = ns.recipeData.guide.camp
    for _, entry in ipairs(camp or {}) do
        local inRange = entry.skill >= from and (entry.skill < to or (entry.skill >= 300 and to >= 300))
        if entry.profession == profession and inRange then
            Row(teal .. "Camp feature:|r " .. gold .. entry.name .. "|r  " .. grey .. "skill " .. entry.skill .. "|r", indent, { {
                title = "Details", enabled = true, tip = "Open this camp feature in the Recipe Finder.",
                run = function() ns.catalog.Show(entry.name) end,
            } })
        end
    end
end

-- Content

local function Rule(inset, alpha)
    guide.rule = guide.rule + 1
    local line = rules[guide.rule]
    if not line then
        line = ns.style.Divider(content, 0, 0, 100)
        rules[guide.rule] = line
    end
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", content, "TOPLEFT", inset, guide.y + 1)
    line:SetWidth(guide.width - inset)
    line:SetAlpha(alpha)
    line:Show()
    guide.y = guide.y - 9
end

local function Section(title)
    if guide.index > 0 then guide.y = guide.y - 12 end
    Text(title, "GameFontNormalLarge", 0, nil, 6)
    Rule(0, 1)
end

local function Heading(value)
    Text(value, "GameFontNormal", 0, nil, 5)
    Rule(0, 0.45)
end

local function StepFor(steps, skill)
    for _, step in ipairs(steps) do
        if skill >= step.from and skill < step.to then return step end
    end
    return skill >= 300 and steps[#steps] or nil
end

local function RankNotice(rank, skill, cap, level)
    if not skill then return end
    local ranks = { { 75, 50, nil, "Journeyman" }, { 150, 125, 20, "Expert" }, { 225, 225, 35, "Artisan" } }
    for _, entry in ipairs(ranks) do
        if cap == entry[1] and skill >= entry[2] then
            if entry[3] and level < entry[3] then
                return gold .. entry[4] .. " is next, once you reach level " .. entry[3] .. ".|r"
            end
            return green .. "Time to learn " .. entry[4] .. ".|r"
        end
    end
end

local function Current(side, level, steps, cookSteps, ranks)
    Section("Where you are now")
    local fishing, fishCap = ReadSkill("Fishing")
    local cooking, cookCap = ReadSkill("Cooking")
    if not fishing and not cooking then
        Text("Fishing and Cooking are not learned yet, or the game would not report them. The full route is below. Learn Apprentice Fishing and Cooking from a trainer first.")
        NpcList(ranks.fishing[1][side == "A" and "npcsA" or "npcsH"], 0)
        return
    end
    if fishing then
        local step = StepFor(steps, fishing)
        if fishing >= 300 then
            Text(string.format("%sFishing|r %s%d / %d|r   %sMax skill level achieved|r", WHITE, SOFT, fishing, fishCap, green), "GameFontHighlight")
        else
            Text(string.format("%sFishing|r %s%d / %d|r%s", WHITE, SOFT, fishing, fishCap,
                step and ("   " .. gold .. step.title .. " (" .. step.from .. "-" .. step.to .. ")|r") or ""), "GameFontHighlight")
            local notice = RankNotice("Fishing", fishing, fishCap, level)
            if notice then Text(notice) end
        end
    else
        Text(WHITE .. "Fishing|r " .. grey .. "not learned yet|r", "GameFontHighlight")
    end
    if cooking and cooking >= 300 then
        Text(string.format("%sCooking|r %s%d / %d|r   %sMax skill level achieved|r", WHITE, SOFT, cooking, cookCap, green), "GameFontHighlight")
    elseif cooking then
        local entries = {}
        for _, recipe in ipairs(ns.recipeData.recipes) do
            local ups = not recipe.guide and ParseUps(recipe.ups)
            if ups and cooking >= ups[1] and cooking < ups[4] then
                local order = cooking < ups[2] and 1 or (cooking < ups[3] and 2 or 3)
                entries[#entries + 1] = { order = order, name = recipe.name, color = UpsColor(cooking, ups) }
            end
        end
        table.sort(entries, function(x, y)
            if x.order ~= y.order then return x.order < y.order end
            return x.name < y.name
        end)
        local names = {}
        for _, entry in ipairs(entries) do names[#names + 1] = entry.color .. entry.name .. "|r" end
        local list = #names > 0 and ("   " .. table.concat(names, ", ")) or ""
        Text(string.format("%sCooking|r %s%d / %d|r%s", WHITE, SOFT, cooking, cookCap, list), "GameFontHighlight")
        local notice = RankNotice("Cooking", cooking, cookCap, level)
        if notice then Text(notice) end
    else
        Text(WHITE .. "Cooking|r " .. grey .. "not learned yet|r", "GameFontHighlight")
    end
end

local function Build()
    if not window then return end
    local state = Settings()
    if not state then return end
    local data = ns.recipeData.guide
    local side = Faction(state)
    local level = UnitLevel("player") or 1
    ns.ui.RefreshColors()
    gold, teal = color.gold, color.teal
    guide.index, guide.buttonIndex, guide.rule, guide.y = 0, 0, 0, -4
    guide.unverified = false
    if guide.hint then guide.hint:Hide() end
    for _, line in ipairs(rules) do line:Hide() end
    guide.width = math.max(300, (scroll:GetWidth() or 620) - 24)
    content:SetWidth(guide.width + 12)
    window.faction:Update()
    for _, text in ipairs(texts) do text:Hide() end
    for _, button in ipairs(buttons) do button:Hide() end

    Current(side, level, data.steps, data.cooking, data.ranks)

    Section("Route (" .. factionLabels[side == "A" and "A" or "H"] .. ")")
    local fishingSkill = ReadSkill("Fishing")
    local active = fishingSkill and StepFor(data.steps, fishingSkill)
    for _, step in ipairs(data.steps) do
        local marker = step == active and (green .. "> You are here  |r") or ""
        Heading(marker .. gold .. "Fishing " .. step.from .. "-" .. step.to .. "|r  " .. step.title)
        for _, spot in ipairs(step.spots[side]) do
            Text(spot.zone .. RequirementText(spot.zone), "GameFontHighlight", 14, nil, 2)
            local note = (spot.note or "") .. (spot.verify and ("  " .. verifyText) or "")
            if note ~= "" then Text(grey .. note .. "|r", nil, 14, nil, 4) end
            Text(green .. "Catches: " .. spot.catch .. "|r", nil, 30, nil, 4)
            for _, entry in ipairs(RecipeVendors(spot.zone, side, step, data.cooking)) do VendorRow(entry, 30) end
            NpcList(spot.npcs, 30)
            guide.y = guide.y - 10
        end
        local cookLine = {}
        for _, name in ipairs(step.cook) do cookLine[#cookLine + 1] = name end
        Rule(14, 0.25)
        Text(teal .. "Save these for cooking:|r " .. table.concat(cookLine, ", "), nil, 14)
        CampRows("Fishing", step.from, step.to, 14)
        guide.y = guide.y - STEP_GAP + 5
    end

    Section("Cooking skill route")
    for _, entry in ipairs(data.cooking) do
        Heading(gold .. "Cooking " .. entry.from .. "-" .. entry.to .. "|r")
        for _, recipe in ipairs(entry.recipes) do RecipeRow(recipe, 14) end
        CampRows("Cooking", entry.from, entry.to, 14)
        guide.y = guide.y - STEP_GAP + 5
    end
    Text(grey .. "Recipes are fish-only; other cooking routes exist.|r")

    for _, profession in ipairs({ "fishing", "cooking" }) do
        Section((profession == "fishing" and "Fishing" or "Cooking") .. " ranks and quests")
        for _, rank in ipairs(data.ranks[profession]) do
            local requirement = "skill " .. rank.skill .. (rank.level and (", level " .. rank.level) or "")
            Heading(gold .. rank.title .. "|r  " .. grey .. requirement .. "|r")
            for _, line in ipairs(rank.lines) do
                Text(line:gsub("Needs Verification", verifyText), nil, 14)
            end
            RankNpcs(rank, side, 14)
            for _, name in ipairs(rank.details or {}) do
                Row("Recipe Finder: " .. name, 14, { {
                    title = "Details", enabled = true, tip = "Open this in the Recipe Finder.",
                    run = function() ns.catalog.Show(name) end,
                } })
            end
            guide.y = guide.y - STEP_GAP + 5
        end
    end
    if guide.unverified then
        guide.hint = guide.hint or ns.ui.CommentHint(content)
        guide.hint:ClearAllPoints()
        guide.hint:SetPoint("TOPLEFT", 0, guide.y - 6)
        guide.hint:SetWidth(guide.width)
        guide.hint:Show()
        local height = guide.hint.text:GetStringHeight()
        guide.hint:SetHeight(height)
        guide.y = guide.y - height - 14
    end
    content:SetHeight(math.max(100, -guide.y + 8))
    ns.ui.StyleButtons(window)
end

function guide.Rebuild()
    if window and window:IsShown() then Build() end
end

-- Window

local function Create()
    local f = CreateFrame("Frame", "MaliFishingGuide", UIParent)
    window = f
    f:Hide()
    f:SetSize(760, 620)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(100)
    f:SetScript("OnMouseDown", function() ns.ui.Front(f) end)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    ns.ui.Skin(f)
    ns.style.Divider(f, -40)
    tinsert(UISpecialFrames, "MaliFishingGuide")
    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT", -36, 0)
    drag:SetHeight(40)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() ns.ui.CloseMenus(); ns.ui.Front(f); f:StartMoving() end)
    drag:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    ns.ui.Label(drag, "MaliFishing Fishing and Cooking Guide", 16, -14, "GameFontNormalLarge")
    ns.style.CloseButton(f)
    ns.ui.Label(f, "Route for", 18, -48, "GameFontNormalSmall")
    f.faction = ns.ui.Dropdown(f, 155, function()
        return { { value = "Auto", label = "My faction" }, { value = "A", label = "Alliance" }, { value = "H", label = "Horde" } }
    end, function() local state = Settings(); return state and state.faction end, function(value)
        local state = Settings()
        if state then state.faction = value end
        Build()
    end)
    f.faction:SetPoint("TOPLEFT", 16, -62)
    scroll = CreateFrame("ScrollFrame", "MaliFishingGuideScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -100)
    scroll:SetPoint("BOTTOMRIGHT", -34, 16)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(660, 100)
    scroll:SetScrollChild(content)
    f:SetScript("OnShow", function()
        Build()
        C_Timer.After(0, Build)
    end)
    f:SetScript("OnHide", function() ns.ui.CloseMenus(); GameTooltip:Hide() end)
    f:SetScript("OnEvent", function() if f:IsShown() then Build() end end)
    for _, event in ipairs({ "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP" }) do pcall(f.RegisterEvent, f, event) end
end

function guide.Toggle()
    if not Settings() then ns.Print("The guide will be ready after login."); return end
    if not window then Create() end
    window:SetShown(not window:IsShown())
    if window:IsShown() then ns.ui.Front(window) end
end
