local addonName, ns = ...

ns.ui = {}
local activeRoot

-- Shared chat output, palette and small helpers
function ns.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffb898eeMaliFishing:|r " .. tostring(message))
end

ns.ui.color = {
    gold = "|cffffd100", green = "|cff72df79", grey = "|cff9d9d9d", teal = "|cff2ec4b6",
    verify = "|cffffa040Needs Verification|r",
}

local function Hex(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

local function Legible(c)
    local light = 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
    if light >= 0.55 then return c end
    local t = (0.55 - light) / (1 - light)
    return { c[1] + (1 - c[1]) * t, c[2] + (1 - c[2]) * t, c[3] + (1 - c[3]) * t }
end

function ns.ui.RefreshColors()
    ns.ui.color.gold = Hex(Legible(ns.style.Color("accent")))
    ns.ui.color.teal = Hex(Legible(ns.style.Color("secondary")))
end

ns.style.OnApply(function()
    ns.ui.RefreshColors()
    if ns.guide and ns.guide.Rebuild then ns.guide.Rebuild() end
end)

local COMMENT_URL = "https://www.curseforge.com/wow/addons/malifishing"

StaticPopupDialogs["MALIFISHING_COMMENT"] = {
    text = "Press Ctrl+C to copy the CurseForge address, then paste it into your browser.",
    button1 = CLOSE or "Close",
    hasEditBox = 1,
    editBoxWidth = 330,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
    OnShow = function(self)
        local box = self.editBox or self.EditBox
        box:SetText(COMMENT_URL)
        box:HighlightText()
        box:SetFocus()
    end,
    EditBoxOnTextChanged = function(self)
        if self:GetText() ~= COMMENT_URL then self:SetText(COMMENT_URL) end
        self:HighlightText()
    end,
    EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

function ns.ui.CommentHint(parent)
    local button = CreateFrame("Button", nil, parent)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ns.style.Text(button.text, "GameFontHighlightSmall")
    button.text:SetPoint("TOPLEFT")
    button.text:SetPoint("TOPRIGHT")
    button.text:SetJustifyH("LEFT")
    button.text:SetJustifyV("TOP")
    button.text:SetTextColor(0.55, 0.54, 0.62)
    button.text:SetText("Solved this riddle? Comments on CurseForge are welcome. Please include the zone, coordinates and the mob or NPC name.")
    button:SetScript("OnEnter", function(self)
        self.text:SetTextColor(0.85, 0.83, 0.9)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Click for the CurseForge address")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.text:SetTextColor(0.55, 0.54, 0.62)
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function() StaticPopup_Show("MALIFISHING_COMMENT") end)
    button:Hide()
    return button
end

function ns.ui.Tip(owner, title, message)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if message then GameTooltip:AddLine(message, 1, 1, 1, true) end
    GameTooltip:Show()
end

function ns.ui.Money(value)
    local gold, silver, copper = math.floor(value / 10000), math.floor(value / 100) % 100, value % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "|TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t" end
    if silver > 0 or gold > 0 then parts[#parts + 1] = silver .. "|TInterface\\MoneyFrame\\UI-SilverIcon:14:14:2:0|t" end
    parts[#parts + 1] = copper .. "|TInterface\\MoneyFrame\\UI-CopperIcon:14:14:2:0|t"
    return table.concat(parts, " ")
end

function ns.ui.Skin(frame)
    ns.style.Panel(frame)
end

function ns.ui.Label(parent, value, x, y, font)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    ns.style.Text(label, font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x, y)
    label:SetJustifyH("LEFT")
    label:SetText(value or "")
    return label
end

local frontLevel, frontFrame = 100, nil

local offsets = setmetatable({}, { __mode = "k" })

local function Layer(parent, level)
    for _, child in ipairs({ parent:GetChildren() }) do
        local offset = offsets[child]
        if not offset then
            offset = math.max(1, math.min(child:GetFrameLevel() - parent:GetFrameLevel(), 15))
            offsets[child] = offset
        end
        child:SetFrameStrata("DIALOG")
        child:SetFrameLevel(level + offset)
        Layer(child, level + offset)
    end
end

function ns.ui.Front(frame)
    if frontFrame == frame then return end
    frontFrame = frame
    frontLevel = frontLevel + 20
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(frontLevel)
    Layer(frame, frontLevel)
end

function ns.ui.CloseMenus()
    if activeRoot then
        local root = activeRoot
        activeRoot = nil
        root:CloseFrom(1)
    end
end

local function SortKey(value)
    return tostring(value or ""):lower():gsub("^the%s+", "")
end

local function Alphabetical(a, b)
    local left, right = SortKey(a.label), SortKey(b.label)
    if left ~= right then return left < right end
    if a.label ~= b.label then return a.label < b.label end
    return tostring(a.value or "") < tostring(b.value or "")
end

-- Zone grouping

local function GroupAreas(entries)
    local isPlacePicker = #entries > 0
    for _, entry in ipairs(entries) do
        if type(entry.zone) ~= "string" then isPlacePicker = false; break end
    end
    if not isPlacePicker then return entries end
    local groups, result = {}, {}
    local function Group(zone)
        if not groups[zone] then
            groups[zone] = { label = zone, children = {}, zoneEntry = nil }
            result[#result + 1] = groups[zone]
        end
        return groups[zone]
    end
    for _, entry in ipairs(entries) do
        local group = Group(entry.zone)
        if entry.isZone then
            group.zoneEntry = { label = "Entire zone", fullLabel = entry.label, value = entry.value, disabled = entry.disabled }
        else
            local area = entry.label
            if area:sub(1, #entry.zone) == entry.zone then
                area = area:sub(#entry.zone + 1):gsub("^%s*/%s*", ""):gsub("^%s+", "")
            end
            if area ~= "" then
                group.children[#group.children + 1] = {
                    label = area, fullLabel = entry.label, value = entry.value, disabled = entry.disabled,
                }
            end
        end
    end
    table.sort(result, Alphabetical)
    for _, group in ipairs(result) do
        table.sort(group.children, Alphabetical)
        if group.zoneEntry then table.insert(group.children, 1, group.zoneEntry) end
    end
    return result
end

local function Contains(entry, value)
    if entry.value ~= nil and entry.value == value then return true end
    for _, child in ipairs(entry.children or {}) do if Contains(child, value) then return true end end
    return false
end

-- Dropdown

local function RowFill(chosen, hover)
    local background = ns.style.Color("background")
    if hover then
        local highlight = ns.style.Color("highlight")
        return highlight[1] * 0.22 + background[1] * 0.78, highlight[2] * 0.22 + background[2] * 0.78,
            highlight[3] * 0.22 + background[3] * 0.78, 1
    end
    if chosen then
        local accent = ns.style.Color("accent")
        return accent[1] * 0.2 + background[1] * 0.8, accent[2] * 0.2 + background[2] * 0.8,
            accent[3] * 0.2 + background[3] * 0.8, 1
    end
    return background[1], background[2], background[3], 1
end

function ns.ui.Dropdown(parent, width, entries, getValue, setValue)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 26)
    button.label = ns.style.Text(button:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall")
    button.label:SetPoint("LEFT", 9, 0)
    button.label:SetPoint("RIGHT", -25, 0)
    button.label:SetJustifyH("LEFT")
    button.label:SetWordWrap(false)
    local arrow = button:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(12, 12)
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetTexture(ns.style.Icon("chevron-down"))
    arrow:SetVertexColor(0.6, 0.58, 0.64)
    local menus = {}
    button.measure = ns.style.Text(button:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall")
    button.measure:Hide()
    function button:Update()
        local value, list = getValue(), entries()
        self.label:SetText(#list == 0 and "No choices available" or "Select...")
        local function Find(choices)
            for _, entry in ipairs(choices) do
                if entry.value ~= nil and entry.value == value then return entry.fullLabel or entry.label end
                local found = entry.children and Find(entry.children)
                if found then return found end
            end
        end
        local text = Find(list)
        if text then self.label:SetText(text) end
    end
    function button:CloseFrom(level)
        for i = #menus, level, -1 do menus[i]:Hide() end
        if level <= 1 then ns.style.SetFieldOpen(self, false) end
    end
    local ShowMenu
    local function Menu(level)
        if menus[level] then return menus[level] end
        local menu = CreateFrame("Frame", nil, button)
        menu:Hide()
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetFrameLevel(200 + level * 10)
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        ns.ui.Skin(menu)
        menu.rows = {}
        if level == 1 then
            menu.scroll = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
            ns.style.Scroll(menu.scroll)
            menu.scroll:SetPoint("TOPLEFT", 4, -4)
            menu.scroll:SetPoint("BOTTOMRIGHT", -25, 4)
            menu.contentInset = 33
        else
            menu.scroll = CreateFrame("ScrollFrame", nil, menu)
            menu.scroll:SetPoint("TOPLEFT", 4, -4)
            menu.scroll:SetPoint("BOTTOMRIGHT", -4, 4)
            menu.scroll:EnableMouseWheel(true)
            menu.scroll:SetScript("OnMouseWheel", function(self, delta)
                local top = math.max(0, math.min(self:GetVerticalScrollRange() or 0, self:GetVerticalScroll() - delta * 27))
                self:SetVerticalScroll(top)
            end)
            menu.contentInset = 8
        end
        menu.content = CreateFrame("Frame", nil, menu.scroll)
        menu.scroll:SetScrollChild(menu.content)
        menu.scroll:HookScript("OnVerticalScroll", function() button:CloseFrom(level + 1) end)
        menu:SetScript("OnHide", function() button:CloseFrom(level + 1) end)
        if menu.SetPropagateKeyboardInput then
            menu:EnableKeyboard(true)
            menu:SetScript("OnKeyDown", function(self, key)
                self:SetPropagateKeyboardInput(key ~= "ESCAPE")
                if key == "ESCAPE" then ns.ui.CloseMenus() end
            end)
        end
        menus[level] = menu
        return menu
    end
    ShowMenu = function(level, list, owner)
        if level > 5 then return end
        button:CloseFrom(level)
        if #list == 0 then list = { { label = "No choices available", disabled = true } } end
        local menu = Menu(level)
        local menuWidth = width + 25
        local widest = 0
        for _, entry in ipairs(list) do
            button.measure:SetText(entry.label or "")
            widest = math.max(widest, button.measure:GetStringWidth())
        end
        if level > 1 then
            menuWidth = math.max(110, math.ceil(widest) + 44)
        else
            menuWidth = math.max(menuWidth, math.ceil(widest) + 44)
        end
        menu:SetSize(menuWidth, math.min(280, #list * 27 + 8))
        if level == 1 then
            local fits = #list * 27 + 8 <= 280
            local bar = menu.scroll.ScrollBar
            if bar then bar:SetAlpha(fits and 0 or 1) end
            menu.scroll:SetPoint("BOTTOMRIGHT", fits and -4 or -25, 4)
            menu.contentInset = fits and 8 or 33
        end
        menu:ClearAllPoints()
        if level == 1 then
            menu:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2)
        else
            local right, screenRight = owner:GetRight(), UIParent:GetRight()
            if right and screenRight and right + 28 + menuWidth > screenRight - 4 then
                menu:SetPoint("TOPRIGHT", owner, "TOPLEFT", -3, 0)
            else
                menu:SetPoint("TOPLEFT", owner, "TOPRIGHT", 28, 0)
            end
        end
        menu.content:SetSize(menuWidth - menu.contentInset, math.max(1, #list * 27))
        for i, entry in ipairs(list) do
            local row = menu.rows[i]
            if not row then
                row = CreateFrame("Button", nil, menu.content)
                row.fill = row:CreateTexture(nil, "BACKGROUND")
                row.fill:SetAllPoints()
                row.text = ns.style.Text(row:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", 7, 0)
                row.text:SetPoint("RIGHT", -22, 0)
                row.text:SetJustifyH("LEFT")
                row.text:SetWordWrap(false)
                row.arrow = row:CreateTexture(nil, "ARTWORK")
                row.arrow:SetSize(10, 10)
                row.arrow:SetPoint("RIGHT", -7, 0)
                row.arrow:SetTexture(ns.style.Icon("chevron-right"))
                row.arrow:SetVertexColor(0.6, 0.58, 0.64)
                menu.rows[i] = row
            end
            row:SetSize(menuWidth - menu.contentInset, 27)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 27)
            row.text:SetText(entry.label)
            row.text:SetTextColor(entry.disabled and 0.45 or 0.9, entry.disabled and 0.45 or 0.88, entry.disabled and 0.45 or 0.84)
            row.arrow:SetShown(entry.children ~= nil)
            row:SetEnabled(not entry.disabled)
            local chosen = Contains(entry, getValue())
            row.fill:SetColorTexture(RowFill(chosen, false))
            row:SetScript("OnEnter", function(self)
                self.fill:SetColorTexture(RowFill(chosen, true))
                if entry.children then ShowMenu(level + 1, entry.children, self)
                else button:CloseFrom(level + 1) end
            end)
            row:SetScript("OnLeave", function(self)
                self.fill:SetColorTexture(RowFill(chosen, false))
            end)
            row:SetScript("OnClick", function(self)
                if entry.children then ShowMenu(level + 1, entry.children, self)
                else
                    ns.ui.CloseMenus()
                    setValue(entry.value)
                    button:Update()
                end
            end)
            row:Show()
        end
        for i = #list + 1, #menu.rows do menu.rows[i]:Hide() end
        menu.scroll:SetVerticalScroll(0)
        menu:Show()
        if level == 1 then ns.style.SetFieldOpen(button, true) end
    end
    function button:Open()
        ns.ui.CloseMenus()
        activeRoot = button
        ShowMenu(1, GroupAreas(entries()), button)
    end
    button:SetScript("OnClick", function()
        local wasOpen = activeRoot == button and menus[1] and menus[1]:IsShown()
        ns.ui.CloseMenus()
        if not wasOpen then activeRoot = button; ShowMenu(1, GroupAreas(entries()), button) end
    end)
    button:SetScript("OnHide", function() if activeRoot == button then ns.ui.CloseMenus() end end)
    button:RegisterEvent("GLOBAL_MOUSE_DOWN")
    button:SetScript("OnEvent", function()
        if activeRoot ~= button or button:IsMouseOver() then return end
        for _, menu in ipairs(menus) do if menu:IsShown() and menu:IsMouseOver() then return end end
        ns.ui.CloseMenus()
    end)
    ns.style.Field(button)
    return button
end

-- Widget styling

local styled = setmetatable({}, { __mode = "k" })

local function Accessible(frame)
    if not frame then return false end
    if frame.IsForbidden then
        local forbidden = frame:IsForbidden()
        if (issecretvalue and issecretvalue(forbidden)) or forbidden then return false end
    end
    if frame.CanBeAccessedInContext then
        local allowed = frame:CanBeAccessedInContext()
        if (issecretvalue and issecretvalue(allowed)) or allowed ~= true then return false end
    end
    return true
end

local function Plain(text)
    return tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

local HUD_HINTS = {
    Session = "Showing this session. Click for all-time catches.",
    ["All-time"] = "Showing all-time catches. Click for this session.",
    Area = "Showing this area. Click for the whole zone.",
    Zone = "Showing this zone. Click for the current area.",
    ["<"] = "Previous page.",
    [">"] = "Next page.",
}

local function HudTooltip(button)
    local text = Plain(button:GetText())
    local hint = HUD_HINTS[text]
    if text:find("Catches", 1, true) then
        hint = text:find("^v ") and "Hide the catch list." or "Show the catch list."
    end
    if hint then
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(hint, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end
end

local function HudButton(button)
    if styled[button] then return end
    styled[button] = true
    button:HookScript("OnEnter", HudTooltip)
    button:HookScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

local function Skin(widget, hud)
    if not Accessible(widget) or not widget.GetObjectType then return end
    local kind = widget:GetObjectType()
    if kind == "CheckButton" then
        ns.style.Check(widget)
    elseif kind == "Button" then
        if widget.GetFontString and widget:GetFontString() then
            ns.style.Button(widget)
            ns.style.Fit(widget)
            if hud then HudButton(widget) end
        end
    elseif kind == "EditBox" then
        ns.style.EditBox(widget)
    elseif kind == "ScrollFrame" then
        ns.style.Scroll(widget)
    elseif kind == "Slider" then
        local parent = widget:GetParent()
        if not (parent and parent.GetObjectType and parent:GetObjectType() == "ScrollFrame") then
            ns.style.Slider(widget)
        end
    end
end

local function Tree(frame, visited)
    if not Accessible(frame) or visited[frame] then return end
    visited[frame] = true
    Skin(frame, false)
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do Tree(child, visited) end
    end
end

function ns.ui.StyleButtons(frame)
    Tree(frame, {})
    ns.style.Resnap()
end

local function Apply()
    Tree(ns.optionsPanel, {})
    Tree(_G[addonName .. "Browser"], {})
    Tree(_G[addonName .. "RecipeCatalog"], {})
    for _, button in ipairs(ns.hudButtons or {}) do Skin(button, true) end
end

local styleEvents = CreateFrame("Frame")
styleEvents:RegisterEvent("ADDON_LOADED")
styleEvents:RegisterEvent("PLAYER_LOGIN")
styleEvents:SetScript("OnEvent", function(self, event, loaded)
    if event == "ADDON_LOADED" and loaded ~= addonName then return end
    if event == "PLAYER_LOGIN" then self:UnregisterEvent("PLAYER_LOGIN") else self:UnregisterEvent("ADDON_LOADED") end
    Apply()
end)
