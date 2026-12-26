-- Mali Style Kit 3.2: the Flavor window (theme, colors, text size). Load after Style.lua and Widgets.lua.
local addonName, ns = ...

local style = ns.style
local flavor = {}
ns.flavor = flavor

local WIDTH, BASE_HEIGHT = 430, 392
local window, pendingScale
local swatches = {}

-- Call at file load. All options are optional:
--   title       window title (default "Flavor")
--   print       function(message) for chat notices
--   toggles     extra checkboxes under the text settings: { { label, get = function() end, set = function(on) end } }
local options = { title = "Flavor", print = print, toggles = {} }

function flavor.Configure(values)
    for key, value in pairs(values or {}) do options[key] = value end
end

local SAVE_POPUP = addonName:upper() .. "_SAVE_PROFILE"
local DELETE_POPUP = addonName:upper() .. "_DELETE_PROFILE"

local function Trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function EditBoxOf(popup)
    return popup.editBox or popup.EditBox
end

local function SaveProfile(name)
    name = Trim(name):sub(1, 24)
    if name == "" then return end
    style.SaveProfile(name)
    options.print('Saved color profile "' .. name .. '".')
    flavor.Refresh()
end

StaticPopupDialogs[SAVE_POPUP] = {
    text = "Name this color profile:",
    button1 = ACCEPT or "Save",
    button2 = CANCEL or "Cancel",
    hasEditBox = 1,
    maxLetters = 24,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
    OnShow = function(self)
        local box = EditBoxOf(self)
        box:SetText("")
        box:SetFocus()
    end,
    OnAccept = function(self)
        SaveProfile(EditBoxOf(self):GetText())
    end,
    EditBoxOnEnterPressed = function(self)
        SaveProfile(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self)
        self:GetParent():Hide()
    end,
}

StaticPopupDialogs[DELETE_POPUP] = {
    text = 'Delete the color profile "%s"?',
    button1 = DELETE or "Delete",
    button2 = CANCEL or "Cancel",
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
    OnAccept = function(_, name)
        style.DeleteProfile(name)
        flavor.Refresh()
    end,
}

local function Items()
    local items = { { header = "Presets" } }
    for _, preset in ipairs(style.presets) do
        items[#items + 1] = { text = preset.name, colors = preset.colors, current = style.ColorsMatch(preset.colors) }
    end
    items[#items + 1] = { header = "Your profiles" }
    local names = style.ProfileNames()
    if #names == 0 then
        items[#items + 1] = { text = "None saved yet", inert = true }
    end
    for _, name in ipairs(names) do
        local colors = style.Profile(name)
        items[#items + 1] = { text = name, profile = name, colors = colors, deletable = true, current = style.ColorsMatch(colors) }
    end
    return items
end

local function SyncTheme()
    for _, item in ipairs(Items()) do
        if item.current then
            window.theme:SetValue(item.text, item.colors)
            return
        end
    end
    window.theme:SetValue("Custom colors", style.CurrentColors())
end

local function Swatch(parent, entry, x, y)
    local button = style.Swatch(parent, 18)
    button:SetPoint("TOPLEFT", x, y)
    button:SetScript("OnClick", function()
        if not style.PickColor(entry.key, flavor.Refresh) then
            options.print("The color picker is unavailable on this client.")
        end
    end)
    ns.ui.Label(parent, entry.label, x + 26, y - 3)
    swatches[entry.key] = button
end

local function Check(parent, text, x, y, onClick)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", x, y)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    ns.ui.Label(parent, text, x + 34, y - 9)
    return check
end

local function SizeText(value)
    return "Text size: " .. value .. "%"
end

local function ApplyScale()
    if pendingScale then
        style.SetFontScale(pendingScale)
        pendingScale = nil
    end
end

function flavor.Refresh()
    if not window then return end
    SyncTheme()
    for _, entry in ipairs(style.colorNames) do
        local color = style.Color(entry.key)
        swatches[entry.key]:SetColor(color[1], color[2], color[3])
    end
    local percent = math.floor(style.Scale() * 100 + 0.5)
    window.updating = true
    window.size:SetValue(percent)
    window.updating = false
    window.sizeText:SetText(SizeText(percent))
    window.gameFont:SetChecked(not style.UseInter())
    for _, toggle in ipairs(window.toggles) do
        toggle.check:SetChecked(toggle.get() and true or false)
    end
end

local function Create()
    window = CreateFrame("Frame", addonName .. "Flavor", UIParent)
    style.ScaleWindow(window, function() return 1 / style.WindowScale() end)
    local extra = #options.toggles
    window:SetSize(WIDTH, BASE_HEIGHT + (extra > 0 and 32 + extra * 28 or 0))
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetFrameLevel(90)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    ns.ui.Skin(window)
    ns.style.Divider(window, -40)
    tinsert(UISpecialFrames, addonName .. "Flavor")
    style.CloseButton(window)
    ns.ui.Label(window, options.title, 16, -14, "GameFontNormalLarge")

    ns.ui.Label(window, "Theme", 18, -52, "GameFontNormalSmall")
    window.theme = style.Dropdown(window, WIDTH - 36)
    window.theme:SetPoint("TOPLEFT", 18, -70)
    window.theme.getItems = Items
    window.theme.onSelect = function(item)
        if item.profile then style.LoadProfile(item.profile) else style.UseColors(item.colors) end
        flavor.Refresh()
    end
    window.theme.onDelete = function(item)
        window.theme:Close()
        StaticPopup_Show(DELETE_POPUP, item.profile, nil, item.profile)
    end

    ns.ui.Label(window, "Colors (click a swatch to change it)", 18, -110, "GameFontNormalSmall")
    for index, entry in ipairs(style.colorNames) do
        local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
        Swatch(window, entry, 18 + column * 200, -132 - row * 28)
    end

    local save = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    save:SetSize(130, 22)
    save:SetText("Save profile...")
    save:SetPoint("TOPLEFT", 18, -226)
    save:SetScript("OnClick", function() StaticPopup_Show(SAVE_POPUP) end)
    local restore = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    restore:SetSize(130, 22)
    restore:SetText("Restore colors")
    restore:SetPoint("LEFT", save, "RIGHT", 8, 0)
    restore:SetScript("OnClick", function()
        style.RestoreColors()
        flavor.Refresh()
    end)

    style.Divider(window, -262)
    ns.ui.Label(window, "Text", 18, -274, "GameFontNormalSmall")
    window.sizeText = ns.ui.Label(window, SizeText(100), 18, -296)
    window.size = CreateFrame("Slider", nil, window, "OptionsSliderTemplate")
    window.size:SetPoint("TOPLEFT", 18, -326)
    window.size:SetSize(WIDTH - 36, 16)
    window.size:SetMinMaxValues(80, 140)
    window.size:SetValueStep(5)
    if window.size.SetObeyStepOnDrag then window.size:SetObeyStepOnDrag(true) end
    for _, key in ipairs({ "Low", "High", "Text" }) do
        if window.size[key] then window.size[key]:SetText("") end
    end
    window.size:SetScript("OnValueChanged", function(self, value)
        if window.updating then return end
        value = math.floor(value / 5 + 0.5) * 5
        window.sizeText:SetText(SizeText(value))
        pendingScale = value
        if not self.dragging then ApplyScale() end
    end)
    window.size:HookScript("OnMouseDown", function(self) self.dragging = true end)
    window.size:HookScript("OnMouseUp", function(self)
        self.dragging = false
        ApplyScale()
    end)
    style.Slider(window.size)

    window.gameFont = Check(window, "Use game font instead of Inter", 14, -346, function(on)
        style.SetGameFont(on)
    end)

    window.toggles = {}
    if extra > 0 then
        style.Divider(window, -388)
        for index, toggle in ipairs(options.toggles) do
            local entry = { get = toggle.get }
            entry.check = Check(window, toggle.label, 14, -396 - (index - 1) * 28, toggle.set)
            window.toggles[index] = entry
        end
    end

    window:HookScript("OnShow", flavor.Refresh)
    window:HookScript("OnShow", function(self) ns.ui.Front(self) end)
    window:HookScript("OnMouseDown", function(self) ns.ui.Front(self) end)
    style.Prime(window)
    ns.ui.StyleButtons(window)
end

function flavor.Toggle()
    if not window then Create() end
    if window:IsShown() then
        window:Hide()
    else
        window:Show()
    end
end
