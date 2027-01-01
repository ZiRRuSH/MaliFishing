-- MaliFishing's own interface helpers, built on the shared kit (Style.lua, Widgets.lua).
local addonName, ns = ...

function ns.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffd6cdf2m|r|cffb06cffFishing:|r " .. tostring(message))
end

ns.style.Configure({ default = "Mali" })
ns.flavor.Configure({
    print = ns.Print,
    toggles = {
        {
            label = "HUD follows Flavor",
            get = function() return ns.hud and ns.hud.matchesTheme() end,
            set = function(on) ns.hud.setMatch(on) end,
        },
    },
})

ns.ui.color.verify = "|cffffa040Needs Verification|r"

ns.style.OnApply(function()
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


function ns.ui.Money(value)
    local gold, silver, copper = math.floor(value / 10000), math.floor(value / 100) % 100, value % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "|TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t" end
    if silver > 0 or gold > 0 then parts[#parts + 1] = silver .. "|TInterface\\MoneyFrame\\UI-SilverIcon:14:14:2:0|t" end
    parts[#parts + 1] = copper .. "|TInterface\\MoneyFrame\\UI-CopperIcon:14:14:2:0|t"
    return table.concat(parts, " ")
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
ns.ui.entryTransform = GroupAreas

local styled = setmetatable({}, { __mode = "k" })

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


local function Apply()
    ns.ui.StyleTree(ns.optionsPanel)
    ns.ui.StyleTree(_G[addonName .. "Browser"])
    ns.ui.StyleTree(_G[addonName .. "RecipeCatalog"])
    for _, button in ipairs(ns.hudButtons or {}) do ns.ui.StyleWidget(button, HudButton) end
end

local styleEvents = CreateFrame("Frame")
styleEvents:RegisterEvent("ADDON_LOADED")
styleEvents:RegisterEvent("PLAYER_LOGIN")
styleEvents:SetScript("OnEvent", function(self, event, loaded)
    if event == "ADDON_LOADED" and loaded ~= addonName then return end
    if event == "PLAYER_LOGIN" then self:UnregisterEvent("PLAYER_LOGIN") else self:UnregisterEvent("ADDON_LOADED") end
    Apply()
end)
