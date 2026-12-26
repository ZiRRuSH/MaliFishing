-- Mali Style Kit 3.2: shared widgets and helpers (ns.ui). Load after Style.lua.
local addonName, ns = ...

ns.ui = ns.ui or {}
local activeRoot

-- Palette
ns.ui.color = { gold = "|cffffd100", teal = "|cff2ec4b6", green = "|cff72df79", grey = "|cff9d9d9d" }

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


ns.style.OnApply(ns.ui.RefreshColors)

-- Small helpers
function ns.ui.Tip(owner, title, message)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if message then GameTooltip:AddLine(message, 1, 1, 1, true) end
    GameTooltip:Show()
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
        -- A dropdown menu keeps its own place above every window.
        if not child.ownLayer then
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

local function Contains(entry, value)
    if entry.value ~= nil and entry.value == value then return true end
    for _, child in ipairs(entry.children or {}) do if Contains(child, value) then return true end end
    return false
end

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

-- Dropdown
-- An optional ns.ui.entryTransform(list) can reshape the entries before the menu shows them
-- (an addon might group them), so the kit stays free of any one addon's data.
local function Entries(source)
    local list = source()
    local transform = ns.ui.entryTransform
    return transform and transform(list) or list
end

function ns.ui.Dropdown(parent, width, entries, getValue, setValue)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 26)
    button.label = ns.style.Text(button:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall")
    button.label:SetPoint("LEFT", 9, 0)
    button.label:SetPoint("RIGHT", -25, 0)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(18, 18)
    button.icon:SetPoint("LEFT", 8, 0)
    button.icon:Hide()
    button.label:SetJustifyH("LEFT")
    button.label:SetWordWrap(false)
    local arrow = button:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(12, 12)
    arrow:SetPoint("RIGHT", -8, 0)
    ns.style.SetIcon(arrow, "chevron-down")
    arrow:SetVertexColor(0.6, 0.58, 0.64)
    local menus = {}
    button.measure = ns.style.Text(button:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall")
    button.measure:Hide()
    function button:Update()
        local value, list = getValue(), entries()
        self.label:SetText(#list == 0 and "No choices available" or "Select...")
        local function Find(choices)
            for _, entry in ipairs(choices) do
                if entry.value ~= nil and entry.value == value then return entry end
                local found = entry.children and Find(entry.children)
                if found then return found end
            end
        end
        local found = Find(list)
        if found then self.label:SetText(found.fullLabel or found.label) end
        local icon = found and found.icon
        self.icon:SetShown(icon ~= nil)
        if icon then ns.style.Art(self.icon, icon) end
        self.label:SetPoint("LEFT", icon and 32 or 9, 0)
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
        menu.ownLayer = true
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
        -- Whatever raised the window since, the menu goes back on top of it.
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetFrameLevel(200 + level * 10)
        local tallest = button.maxHeight or 280
        local fits = #list * 27 + 8 <= tallest
        local widest, iconRoom = 0, 0
        for _, entry in ipairs(list) do
            button.measure:SetText(entry.label or "")
            widest = math.max(widest, button.measure:GetStringWidth())
            if entry.icon then iconRoom = 25 end
        end
        local menuWidth
        if level > 1 then
            menuWidth = math.max(110, math.ceil(widest) + 44 + iconRoom)
        else
            -- Match the button; grow only for a scrollbar or a label that wouldn't fit.
            menuWidth = math.max(width, math.ceil(widest) + 44 + iconRoom + (fits and 0 or 21))
        end
        menu:SetSize(menuWidth, math.min(tallest, #list * 27 + 8))
        if level == 1 then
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
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(18, 18)
                row.icon:SetPoint("LEFT", 8, 0)
                row.arrow = row:CreateTexture(nil, "ARTWORK")
                row.arrow:SetSize(10, 10)
                row.arrow:SetPoint("RIGHT", -7, 0)
                ns.style.SetIcon(row.arrow, "chevron-right")
                row.arrow:SetVertexColor(0.6, 0.58, 0.64)
                menu.rows[i] = row
            end
            row:SetSize(menuWidth - menu.contentInset, 27)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 27)
            row.text:SetText(entry.label)
            row.icon:SetShown(entry.icon ~= nil)
            if entry.icon then ns.style.Art(row.icon, entry.icon) end
            row.text:SetPoint("LEFT", entry.icon and 32 or 7, 0)
            row.text:SetTextColor(entry.disabled and 0.45 or 0.9, entry.disabled and 0.45 or 0.88, entry.disabled and 0.45 or 0.84)
            row.arrow:SetShown(entry.children ~= nil)
            row:SetEnabled(not entry.disabled and not entry.header)
            -- A heading names the group of rows under it and can't be picked.
            if entry.header then
                local accent = Legible(ns.style.Color("accent"))
                row.text:SetTextColor(accent[1] * 0.85, accent[2] * 0.85, accent[3] * 0.85)
            end
            local chosen = not entry.header and Contains(entry, getValue())
            row.fill:SetColorTexture(RowFill(chosen, false))
            row:SetScript("OnEnter", function(self)
                if entry.header then return end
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
        ShowMenu(1, Entries(entries), button)
    end
    button:SetScript("OnClick", function()
        local wasOpen = activeRoot == button and menus[1] and menus[1]:IsShown()
        ns.ui.CloseMenus()
        if not wasOpen then activeRoot = button; ShowMenu(1, Entries(entries), button) end
    end)
    button:SetScript("OnHide", function() if activeRoot == button then ns.ui.CloseMenus() end end)
    button:RegisterEvent("GLOBAL_MOUSE_DOWN")
    button:SetScript("OnEvent", function()
        if activeRoot ~= button or button:IsMouseOver() then return end
        for _, menu in ipairs(menus) do if menu:IsShown() and menu:IsMouseOver() then return end end
        ns.ui.CloseMenus()
    end)
    local setEnabled = button.SetEnabled
    function button:SetEnabled(enabled)
        setEnabled(self, enabled)
        if not enabled and activeRoot == self then ns.ui.CloseMenus() end
        self.label:SetAlpha(enabled and 1 or 0.4)
    end
    ns.style.Field(button)
    return button
end

-- Widget styling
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

local function Skin(widget, extra)
    if not Accessible(widget) or not widget.GetObjectType then return end
    local kind = widget:GetObjectType()
    if kind == "CheckButton" then
        ns.style.Check(widget)
    elseif kind == "Button" then
        if widget.GetFontString and widget:GetFontString() then
            ns.style.Button(widget)
            ns.style.Fit(widget)
            if extra then extra(widget) end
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


local function Tree(frame, visited, extra)
    if not Accessible(frame) or visited[frame] then return end
    visited[frame] = true
    Skin(frame, extra)
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do Tree(child, visited, extra) end
    end
end


function ns.ui.StyleWidget(widget, extra)
    Skin(widget, extra)
end

function ns.ui.StyleTree(frame, extra)
    Tree(frame, {}, extra)
end

function ns.ui.StyleButtons(frame, extra)
    Tree(frame, {}, extra)
    ns.style.Resnap()
end

-- Resizable windows
local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function ScreenRoom(window)
    local scale, screen = window:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not scale or scale <= 0 or not screen then return end
    return UIParent:GetWidth() * screen / scale - 20, UIParent:GetHeight() * screen / scale - 20
end

local resizables = {}

-- Adds a corner grip. bounds is { minWidth, minHeight, maxWidth, maxHeight }.
-- options: size ({ width, height } to start from), onSize(final) while dragging
-- and once on release, onSave(width, height) on release.
-- A window never grows past the screen, so its grip always stays in reach.
function ns.ui.Resizable(window, bounds, options)
    options = options or {}
    window:SetResizable(true)
    window.bounds = { bounds[1], bounds[2], bounds[3], bounds[4] }
    function window:ApplyBounds()
        local b = self.bounds
        local maxWidth, maxHeight = b[3], b[4]
        local roomWidth, roomHeight = ScreenRoom(self)
        if roomWidth then
            maxWidth = math.max(b[1], math.min(maxWidth, roomWidth))
            maxHeight = math.max(b[2], math.min(maxHeight, roomHeight))
        end
        if self.SetResizeBounds then
            self:SetResizeBounds(b[1], b[2], maxWidth, maxHeight)
        else
            if self.SetMinResize then self:SetMinResize(b[1], b[2]) end
            if self.SetMaxResize then self:SetMaxResize(maxWidth, maxHeight) end
        end
        local width, height = self:GetWidth(), self:GetHeight()
        local fitWidth, fitHeight = Clamp(width, b[1], maxWidth), Clamp(height, b[2], maxHeight)
        if fitWidth ~= width or fitHeight ~= height then
            self:SetSize(fitWidth, fitHeight)
        end
    end
    if options.size then
        window:SetSize(options.size[1], options.size[2])
    end
    window:ApplyBounds()

    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip.icon = grip:CreateTexture(nil, "ARTWORK")
    grip.icon:SetSize(12, 12)
    grip.icon:SetPoint("CENTER")
    ns.style.SetIcon(grip.icon, "resize")
    local function Paint()
        local c = grip.hot and Legible(ns.style.Color("accent")) or { 0.81, 0.78, 0.85 }
        grip.icon:SetVertexColor(c[1], c[2], c[3])
    end
    Paint()
    ns.style.OnApply(Paint)
    grip:SetScript("OnEnter", function() grip.hot = true; Paint() end)
    grip:SetScript("OnLeave", function() grip.hot = nil; Paint() end)
    -- The grip drags the size itself rather than leaving it to the game, which
    -- could jump a window to a new size on the first click. The top left corner
    -- stays put, and the size follows the mouse from where it was pressed.
    local function Cursor()
        local x, y = GetCursorPosition()
        local scale = window:GetEffectiveScale()
        return x / scale, y / scale
    end
    local function Resize()
        local drag = grip.drag
        local x, y = Cursor()
        local b = window.bounds
        local width = Clamp(drag.width + x - drag.x, b[1], math.max(b[1], math.min(drag.maxWidth, b[3])))
        local height = Clamp(drag.height + drag.y - y, b[2], math.max(b[2], math.min(drag.maxHeight, b[4])))
        if width ~= window:GetWidth() or height ~= window:GetHeight() then window:SetSize(width, height) end
    end
    local Finish
    local function Drag()
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
            Finish()
        else
            Resize()
        end
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button and button ~= "LeftButton" then return end
        ns.ui.CloseMenus()
        local left, top = window:GetLeft(), window:GetTop()
        if not left or not top then return end
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        local x, y = Cursor()
        local screen = UIParent:GetEffectiveScale() / window:GetEffectiveScale()
        grip.drag = { x = x, y = y, width = window:GetWidth(), height = window:GetHeight(),
            maxWidth = UIParent:GetWidth() * screen - left, maxHeight = top }
        grip:SetScript("OnUpdate", Drag)
    end)
    -- Letting go ends it, and so does the window closing mid-drag.
    function Finish()
        local dragged = grip.drag ~= nil
        grip.drag = nil
        grip:SetScript("OnUpdate", nil)
        if options.onSave then
            options.onSave(math.floor(window:GetWidth() + 0.5), math.floor(window:GetHeight() + 0.5))
        end
        local placed = dragged and window:GetScript("OnDragStop")
        if placed then placed(window) end
        ns.style.Resnap()
        if options.onSize then options.onSize(true) end
    end
    grip:SetScript("OnMouseUp", function()
        if grip.drag then Resize() end
        Finish()
    end)
    grip:SetScript("OnHide", function()
        if grip.drag then Finish() end
    end)
    window.grip = grip
    window:HookScript("OnSizeChanged", function()
        if options.onSize then options.onSize(false) end
    end)
    window:HookScript("OnShow", function(self) self:ApplyBounds() end)
    resizables[#resizables + 1] = window
    return window
end

-- A new resolution or UI scale can leave a window bigger than the screen.
local screenWatch = CreateFrame("Frame")
screenWatch:RegisterEvent("DISPLAY_SIZE_CHANGED")
screenWatch:RegisterEvent("UI_SCALE_CHANGED")
screenWatch:SetScript("OnEvent", function()
    for _, window in ipairs(resizables) do window:ApplyBounds() end
end)
