local _, ns = ...

ns.catalog = {}
local catalog, data = ns.catalog, ns.recipeData
local state, window, selected
local mapCache, icons, requested = {}, {}, {}
local factionLabels = { Auto = "My faction", A = "Alliance", H = "Horde", Both = "Both", N = "Neutral" }

local verifyText, Print, Tip, Money = ns.ui.color.verify, ns.Print, ns.ui.Tip, ns.ui.Money

local function Settings()
    if state then return true end
    if type(MaliFishingDB) ~= "table" then return false end
    MaliFishingDB.recipeCatalog = MaliFishingDB.recipeCatalog or {}
    state = MaliFishingDB.recipeCatalog
    local defaults = { faction = "Auto", source = "All", width = 1040, height = 660, showUnavailable = false, allCooking = false }
    for key, value in pairs(defaults) do if state[key] == nil then state[key] = value end end
    if not factionLabels[state.faction] then state.faction = "Auto" end
    if not ({ All = true, Vendor = true, Trainer = true, Quest = true, Drop = true, Unknown = true, ['Fishing Guide'] = true, ['Camp Features'] = true })[state.source] then state.source = "All" end
    return true
end

-- Vendor lookup by id, independent of array position
data.vendorById = {}
for _, vendor in ipairs(data.vendors) do data.vendorById[vendor.id] = vendor end

local function Vendors(recipe)
    local faction = state.faction
    if faction == "Auto" then faction = UnitFactionGroup("player") == "Horde" and "H" or "A" end
    local list = {}
    for _, id in ipairs(recipe.vendors) do
        local v = data.vendorById[id]
        if v and (faction == "Both" or v.faction == "N" or v.faction == faction) then list[#list + 1] = v end
    end
    return list
end

-- Recipe lists and search text are built once and reused
local recipeLists, searchText, vendorText = {}, {}, {}

local function Recipes()
    local wide = state.allCooking and state.source ~= "Fishing Guide" and state.source ~= "Camp Features" and ns.allCooking and true or false
    local list = recipeLists[wide]
    if list then return list end
    list = {}
    for _, recipe in ipairs(data.recipes) do list[#list + 1] = recipe end
    if wide then
        for _, recipe in ipairs(ns.allCooking.recipes) do list[#list + 1] = recipe end
    end
    recipeLists[wide] = list
    return list
end

local function SearchText(recipe)
    local text = searchText[recipe]
    if not text then
        local parts = { recipe.name, recipe.source }
        for _, ingredient in ipairs(recipe.ingredients or {}) do parts[#parts + 1] = ingredient.name end
        text = string.lower(table.concat(parts, " "))
        searchText[recipe] = text
    end
    return text
end

local function VendorText(vendor)
    local text = vendorText[vendor]
    if not text then
        text = string.lower(vendor.name .. " " .. vendor.zone)
        vendorText[vendor] = text
    end
    return text
end

local function Filter()
    local list = {}
    local query, maximum = string.lower(window.query or ""), tonumber(window.maximum)
    for _, recipe in ipairs(Recipes()) do
        local keep = not recipe.unavailable or state.showUnavailable
        if recipe.guide and state.source ~= (recipe.group or recipe.source) then keep = false end
        if maximum and recipe.skill > maximum then keep = false end
        if state.source ~= "All" then
            local found = false
            for _, kind in ipairs(recipe.types) do if kind == state.source then found = true end end
            if not found then keep = false end
        end
        local vendors = Vendors(recipe)
        if #recipe.vendors > 0 and #vendors == 0 then keep = false end
        if keep and query ~= "" then
            local found = string.find(SearchText(recipe), query, 1, true)
            if not found then
                for _, v in ipairs(vendors) do
                    if string.find(VendorText(v), query, 1, true) then found = true; break end
                end
            end
            if not found then keep = false end
        end
        if keep then list[#list + 1] = recipe end
    end
    table.sort(list, function(a, b)
        if a.skill ~= b.skill then return a.skill < b.skill end
        return a.name < b.name
    end)
    return list
end

local function MapID(zone)
    if mapCache[zone] then return mapCache[zone] end
    if not C_Map or not C_Map.GetBestMapForUnit or not C_Map.GetMapInfo then return nil end
    local rootMap = C_Map.GetBestMapForUnit("player")
    if not rootMap then return nil end
    local seen, matches = {}, {}
    local function Add(info)
        if info and info.name == zone then matches[info.mapID] = info end
    end
    for _ = 1, 30 do
        if seen[rootMap] then break end
        seen[rootMap] = true
        local ok, info = pcall(C_Map.GetMapInfo, rootMap)
        if not ok or not info then break end
        Add(info)
        if not info.parentMapID or info.parentMapID == 0 then break end
        rootMap = info.parentMapID
    end
    if C_Map.GetMapChildrenInfo then
        local ok, children = pcall(C_Map.GetMapChildrenInfo, rootMap, nil, true)
        if ok and children then for _, info in ipairs(children) do Add(info) end end
    end
    local zones, all = {}, {}
    for id, info in pairs(matches) do
        all[#all + 1] = id
        if info.mapType == 3 then zones[#zones + 1] = id end
    end
    local result = #zones > 0 and zones or all
    if #result ~= 1 then return nil end
    mapCache[zone] = result[1]
    return result[1]
end

local function Navigate(recipe, vendor, native)
    local id = vendor.map or MapID(vendor.zone)
    if not id then Print("Could not resolve a unique map for " .. vendor.zone .. "."); return end
    if native then
        if InCombatLockdown() then Print("Try setting the map pin after combat."); return end
        if not C_Map.SetUserWaypoint or not UiMapPoint or not UiMapPoint.CreateFromCoordinates then Print("Built-in map pins are unavailable."); return end
        if C_Map.CanSetUserWaypointOnMap then
            local ok, allowed = pcall(C_Map.CanSetUserWaypointOnMap, id)
            if not ok or not allowed then Print("The game cannot place a pin on this map."); return end
        end
        local ok, point = pcall(UiMapPoint.CreateFromCoordinates, id, vendor.x / 100, vendor.y / 100)
        if not ok or not point then Print("Could not create the map point."); return end
        local success, err = pcall(C_Map.SetUserWaypoint, point)
        if not success then Print(err); return end
        if WorldMapFrame and WorldMapFrame.SetMapID then
            WorldMapFrame:Show()
            pcall(WorldMapFrame.SetMapID, WorldMapFrame, id)
        end
        Print("Map pin: " .. vendor.name .. " - " .. vendor.zone)
    else
        if not TomTom or type(TomTom.AddWaypoint) ~= "function" then Print("TomTom is not loaded. Use Map Pin instead."); return end
        local ok, uid = pcall(TomTom.AddWaypoint, TomTom, id, vendor.x / 100, vendor.y / 100, {
            title = vendor.name .. " - " .. recipe.name,
            source = "MaliFishing", from = "MaliFishing", persistent = false,
            minimap = true, world = true, crazy = true, silent = true,
        })
        if not ok or not uid then Print("TomTom could not create the waypoint: " .. tostring(uid)); return end
        Print("TomTom: " .. vendor.name .. " - " .. vendor.zone)
    end
end

catalog.Navigate = Navigate

local function Icon(recipe)
    local id = recipe.outputItemID
    if not id then return "Interface\\Icons\\INV_Misc_Food_15" end
    if icons[id] then return icons[id] end
    if C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, id)
        if ok and icon then icons[id] = icon; return icon end
    end
    if not requested[id] and C_Item and C_Item.RequestLoadItemDataByID then
        requested[id] = true
        pcall(C_Item.RequestLoadItemDataByID, id)
    end
    return "Interface\\Icons\\INV_Misc_Food_15"
end

local function Price(recipe)
    local id = recipe.outputItemID
    if not id then return "Unknown item" end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api or not api.GetAuctionPriceByItemID then return "Auctionator not loaded" end
    local ok, value = pcall(api.GetAuctionPriceByItemID, "MaliFishing", id)
    if not ok or type(value) ~= "number" or value <= 0 then return "No Auctionator data" end
    return Money(value)
end

local function VendorPrice(recipe)
    local prices = ns.allCooking and ns.allCooking.prices
    local value = prices and recipe.outputItemID and prices[recipe.outputItemID]
    if value == nil then return "Unknown" end
    if value <= 0 then return "Cannot be sold to a vendor" end
    return Money(value)
end

local function Button(parent, width, title, callback)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 25)
    button:SetText(title)
    button:SetScript("OnClick", callback)
    return button
end

local function Details()
    local pane = window.detailChild
    pane.texts, pane.buttons = pane.texts or {}, pane.buttons or {}
    for _, object in ipairs(pane.texts) do object:Hide() end
    for _, object in ipairs(pane.buttons) do object:Hide() end
    local width, y, index, buttonIndex = math.max(150, window.detailScroll:GetWidth() - 12), -8, 0, 0
    local function Label(value, font, reserve)
        index = index + 1
        local text = pane.texts[index]
        if not text then text = ns.ui.Label(pane, "", 0, 0); pane.texts[index] = text end
        ns.style.Text(text, font or "GameFontHighlightSmall")
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", 4, y)
        text:SetWidth(math.max(70, width - 8 - (reserve or 0)))
        text:SetText(value)
        text:Show()
        y = y - text:GetStringHeight() - 10
    end
    if not pane.icon then
        local icon = CreateFrame("Frame", nil, pane)
        icon:SetSize(52, 52)
        icon:EnableMouse(true)
        ns.ui.Skin(icon)
        icon.texture = icon:CreateTexture(nil, "ARTWORK")
        icon.texture:SetPoint("TOPLEFT", 3, -3)
        icon.texture:SetPoint("BOTTOMRIGHT", -3, 3)
        icon.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetScript("OnEnter", function(self)
            if not selected then return end
            if selected.outputItemID and GameTooltip.SetItemByID then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local ok = pcall(GameTooltip.SetItemByID, GameTooltip, selected.outputItemID)
                if not ok then GameTooltip:SetText(selected.name) end
                GameTooltip:Show()
            else Tip(self, selected.name) end
        end)
        icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pane.icon = icon
    end
    pane.icon:Hide()
    if pane.hint then pane.hint:Hide() end
    if not selected then
        Label("Select a recipe", "GameFontNormalLarge")
        Label("Choose a recipe to see where to learn it and find its vendors.")
    else
        local recipe = selected
        pane.icon:ClearAllPoints()
        pane.icon:SetPoint("TOPLEFT", width - 56, -8)
        pane.icon.texture:SetTexture(Icon(recipe))
        pane.icon:Show()
        Label(recipe.name, "GameFontNormalLarge", 68)
        Label((recipe.guide and ((recipe.profession or "Cooking") .. " skill: ") or "Required Cooking: ") .. recipe.skill, "GameFontHighlight", 68)
        if recipe.ups then
            local parts = {}
            local colors = { "|cffff8040", "|cffffff00", "|cff40c040", "|cff808080" }
            local i = 0
            for number in string.gmatch(recipe.ups, "%d+") do
                i = i + 1
                parts[i] = colors[i] .. number .. "|r"
            end
            Label("Skill-ups  " .. table.concat(parts, " / "))
        end
        y = math.min(y, -76)
        Label("Acquisition", "GameFontNormal")
        local source = recipe.source or ""
        local unverified = source:find("Needs Verification", 1, true) and true or false
        Label((source:gsub("Needs Verification", verifyText)))
        if recipe.note then Label(recipe.note) end
        if unverified then
            pane.hint = pane.hint or ns.ui.CommentHint(pane)
            pane.hint:ClearAllPoints()
            pane.hint:SetPoint("TOPLEFT", 4, y)
            pane.hint:SetWidth(math.max(70, width - 8))
            pane.hint:Show()
            local height = pane.hint.text:GetStringHeight()
            pane.hint:SetHeight(height)
            y = y - height - 10
        end
        if not recipe.guide or recipe.outputItemID then
            Label("Auction price", "GameFontNormal")
            Label(Price(recipe))
            Label("Vendor sell price", "GameFontNormal")
            Label(VendorPrice(recipe))
        end
        local lines = {}
        for _, ingredient in ipairs(recipe.ingredients or {}) do
            lines[#lines + 1] = ingredient.count .. "x " .. ingredient.name
        end
        if not recipe.guide or #lines > 0 then
            Label(recipe.verify and ("Ingredients  " .. verifyText) or "Ingredients", "GameFontNormal")
            Label(#lines > 0 and table.concat(lines, "\n") or verifyText)
        end
        local list = Vendors(recipe)
        local trainers = false
        for _, vendor in ipairs(list) do if vendor.role and vendor.role:find("Trainer", 1, true) then trainers = true end end
        Label((trainers and "Vendors and trainers (" or "Vendors (") .. #list .. ")", "GameFontNormal")
        if #list == 0 then Label(#recipe.vendors > 0 and "No vendors match the selected faction." or "See the acquisition information above.") end
        for _, vendor in ipairs(list) do
            Label(vendor.name, "GameFontHighlight")
            local hasCoords = type(vendor.x) == "number" and type(vendor.y) == "number"
            local place = hasCoords and string.format("%s  %.1f, %.1f", vendor.zone, vendor.x, vendor.y) or vendor.zone
            Label(vendor.verify and (place .. "  " .. verifyText) or place)
            for i, title in ipairs({ "TomTom", "Map Pin" }) do
                buttonIndex = buttonIndex + 1
                local button = pane.buttons[buttonIndex]
                if not button then
                    button = Button(pane, 105, "", function(self)
                        local nav = self.nav
                        if nav and nav.available and nav.hasCoords then Navigate(nav.recipe, nav.vendor, nav.native) end
                    end)
                    button:SetScript("OnEnter", function(self)
                        local nav = self.nav
                        if not nav then return end
                        local hint
                        if not nav.hasCoords then hint = "No coordinates yet for this NPC."
                        elseif not nav.available then hint = nav.native and "Native map pins are unavailable." or "TomTom is not loaded. Use Map Pin instead." end
                        Tip(self, nav.vendor.name, hint)
                    end)
                    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
                    pane.buttons[buttonIndex] = button
                end
                local native = i == 2
                local available = native and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates or not native and TomTom and TomTom.AddWaypoint
                button.nav = { recipe = recipe, vendor = vendor, native = native, title = title,
                    available = available and true or false, hasCoords = hasCoords }
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", 4 + (i - 1) * 115, y)
                button:SetText(title)
                button:SetEnabled(available and hasCoords and true or false)
                button:Show()
            end
            y = y - 40
        end
    end
    pane:SetWidth(width)
    pane:SetHeight(math.max(160, -y + 8))
end

function catalog.Refresh(reset)
    if not window or not window.faction then return end
    local list, kept = Filter(), false
    window.faction:Update()
    window.source:Update()
    local special = state.source == "Fishing Guide" or state.source == "Camp Features"
    local total, wide = 0, state.allCooking and not special
    for _, recipe in ipairs(Recipes()) do if not recipe.guide then total = total + 1 end end
    window.status:SetText(special and string.format("%d shown", #list)
        or string.format(wide and "%d shown / %d cooking recipes (fishing recipes in white)" or "%d shown / %d fishing & clam recipes", #list, total))
    window.rows = window.rows or {}
    for i, recipe in ipairs(list) do
        if recipe == selected then kept = true end
        local row = window.rows[i]
        if not row then
            row = CreateFrame("Button", nil, window.listChild)
            row:SetHeight(29)
            row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8", "ADD")
            row:GetHighlightTexture():SetVertexColor(0.58, 0.47, 0.7, 0.16)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints()
            row.skill = ns.ui.Label(row, "", 6, -8)
            row.skill:SetWidth(39)
            row.name = ns.style.Text(row:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall")
            row.name:SetPoint("LEFT", 49, 0)
            row.name:SetPoint("RIGHT", -4, 0)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)
            row:SetScript("OnClick", function(self)
                ns.ui.CloseMenus()
                selected = self.recipe
                window.detailScroll:SetVerticalScroll(0)
                catalog.Refresh(false)
            end)
            window.rows[i] = row
        end
        row.recipe = recipe
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 29)
        row:SetPoint("TOPRIGHT", 0, -(i - 1) * 29)
        row.skill:SetText(recipe.skill)
        row.name:SetText(recipe.name)
        if recipe.extra then row.name:SetTextColor(0.62, 0.62, 0.62) else row.name:SetTextColor(1, 1, 1) end
        if recipe == selected then row.bg:SetColorTexture(0.3, 0.2, 0.45, 0.8)
        else row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0) end
        row:Show()
    end
    for i = #list + 1, #window.rows do window.rows[i]:Hide() end
    if not kept then selected = nil; window.detailScroll:SetVerticalScroll(0) end
    window.listChild:SetHeight(math.max(1, #list * 29))
    if reset then window.listScroll:SetVerticalScroll(0) end
    Details()
    ns.ui.StyleButtons(window)
end

local function Save()
    state.width, state.height = window:GetSize()
    state.left, state.top = window:GetLeft(), window:GetTop()
end

local function Create()
    local f = CreateFrame("Frame", "MaliFishingRecipeCatalog", UIParent)
    f:Hide()
    window = f
    f:SetSize(tonumber(state.width) or 1040, tonumber(state.height) or 660)
    if type(state.left) == "number" and type(state.top) == "number" then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", state.left, state.top)
    else f:SetPoint("CENTER") end
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(100)
    f:SetScript("OnMouseDown", function() ns.ui.Front(f) end)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(880, 500, 1500, 1100) end
    ns.ui.Skin(f)
    ns.style.Divider(f, -40)
    tinsert(UISpecialFrames, "MaliFishingRecipeCatalog")
    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT", -36, 0)
    drag:SetHeight(40)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() ns.ui.CloseMenus(); ns.ui.Front(f); f:StartMoving() end)
    drag:SetScript("OnDragStop", function() f:StopMovingOrSizing(); Save() end)
    ns.ui.Label(drag, "MaliFishing Recipe Catalog", 16, -14, "GameFontNormalLarge")
    ns.style.CloseButton(f)
    ns.ui.Label(f, "Search recipe, vendor or zone", 17, -45, "GameFontNormalSmall")
    local search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.search = search
    search:SetSize(285, 24)
    search:SetPoint("TOPLEFT", 22, -61)
    search:SetAutoFocus(false)
    search:SetMaxLetters(120)
    search:SetScript("OnTextChanged", function(self) f.query = self:GetText(); catalog.Refresh(true) end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    ns.style.EditBox(search, "Type to search", true)
    ns.ui.Label(f, "Max Cooking skill (blank = all)", 330, -45, "GameFontNormalSmall")
    local maximum = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.maximumBox = maximum
    maximum:SetSize(70, 24)
    maximum:SetPoint("TOPLEFT", 335, -61)
    maximum:SetAutoFocus(false)
    maximum:SetNumeric(true)
    maximum:SetMaxLetters(3)
    maximum:SetScript("OnTextChanged", function(self) f.maximum = self:GetText(); catalog.Refresh(true) end)
    maximum:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    maximum:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    ns.style.EditBox(maximum)
    f.faction = ns.ui.Dropdown(f, 155, function() return {
        { value = "Auto", label = "My faction" }, { value = "A", label = "Alliance" },
        { value = "H", label = "Horde" }, { value = "Both", label = "Both" },
    } end, function() return state.faction end, function(value) state.faction = value; catalog.Refresh(true) end)
    f.faction:SetPoint("TOPLEFT", 16, -110)
    f.source = ns.ui.Dropdown(f, 150, function()
        local entries = {}
        for _, kind in ipairs({ "All", "Vendor", "Trainer", "Quest", "Drop", "Unknown", "Fishing Guide", "Camp Features" }) do
            entries[#entries + 1] = { value = kind, label = kind == "All" and "All sources" or kind }
        end
        return entries
    end, function() return state.source end, function(value) state.source = value; catalog.Refresh(true) end)
    f.source:SetPoint("LEFT", f.faction, "RIGHT", 10, 0)
    ns.ui.Label(f, "Faction", 18, -94, "GameFontNormalSmall")
    ns.ui.Label(f, "Acquisition source", 183, -94, "GameFontNormalSmall")
    local unavailable = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    unavailable:SetPoint("TOPRIGHT", -205, -61)
    unavailable:SetChecked(state.showUnavailable)
    local caption = ns.ui.Label(f, "Include unavailable entries", 0, 0)
    caption:ClearAllPoints()
    caption:SetPoint("LEFT", unavailable, "RIGHT", 2, 0)
    unavailable:SetScript("OnClick", function(self) state.showUnavailable = self:GetChecked() and true or false; catalog.Refresh(true) end)
    local everything = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    everything:SetPoint("TOPRIGHT", -205, -105)
    everything:SetChecked(state.allCooking)
    local everythingCaption = ns.ui.Label(f, "Show all cooking recipes", 0, 0)
    everythingCaption:ClearAllPoints()
    everythingCaption:SetPoint("LEFT", everything, "RIGHT", 2, 0)
    everything:SetScript("OnClick", function(self) state.allCooking = self:GetChecked() and true or false; catalog.Refresh(true) end)
    everything:SetScript("OnEnter", function(self) Tip(self, "All cooking recipes", "Also list cooking recipes that are not fishing or clam recipes. They are grey in the list. Sources are inferred from game data, so check them before relying on them.") end)
    everything:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.leftPanel = CreateFrame("Frame", nil, f)
    f.leftPanel:SetPoint("TOPLEFT", 16, -148)
    f.leftPanel:SetPoint("BOTTOMLEFT", 16, 42)
    ns.ui.Skin(f.leftPanel)
    ns.ui.Label(f.leftPanel, "Skill      Recipe  (click for acquisition details)", 7, -8, "GameFontNormalSmall")
    f.listScroll = CreateFrame("ScrollFrame", "MaliFishingRecipeListScroll", f.leftPanel, "UIPanelScrollFrameTemplate")
    f.listScroll:SetPoint("TOPLEFT", 4, -28)
    f.listScroll:SetPoint("BOTTOMRIGHT", -26, 5)
    f.listChild = CreateFrame("Frame", nil, f.listScroll)
    f.listChild:SetSize(350, 1)
    f.listScroll:SetScrollChild(f.listChild)
    local right = CreateFrame("Frame", nil, f)
    right:SetPoint("TOPLEFT", f.leftPanel, "TOPRIGHT", 12, 0)
    right:SetPoint("BOTTOMRIGHT", -16, 42)
    ns.ui.Skin(right)
    f.detailScroll = CreateFrame("ScrollFrame", "MaliFishingRecipeDetailsScroll", right, "UIPanelScrollFrameTemplate")
    f.detailScroll:SetPoint("TOPLEFT", 8, -6)
    f.detailScroll:SetPoint("BOTTOMRIGHT", -27, 6)
    f.detailChild = CreateFrame("Frame", nil, f.detailScroll)
    f.detailChild:SetSize(400, 160)
    f.detailScroll:SetScrollChild(f.detailChild)
    f.status = ns.ui.Label(f, "", 0, 0)
    f.status:ClearAllPoints()
    f.status:SetPoint("BOTTOMLEFT", 17, 16)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(20, 20)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then ns.ui.CloseMenus(); f:StartSizing("BOTTOMRIGHT") end end)
    grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); Save() end)
    local function Layout()
        f.leftPanel:SetWidth(math.floor((f:GetWidth() - 44) * 0.46))
        f.listChild:SetWidth(math.max(150, f.listScroll:GetWidth()))
        f.detailChild:SetWidth(math.max(150, f.detailScroll:GetWidth() - 12))
        catalog.Refresh(false)
    end
    f:SetScript("OnSizeChanged", function() ns.ui.CloseMenus(); Layout() end)
    f:SetScript("OnShow", Layout)
    f:SetScript("OnHide", function()
        ns.ui.CloseMenus()
        search:ClearFocus()
        maximum:ClearFocus()
        f:StopMovingOrSizing()
        Save()
        GameTooltip:Hide()
    end)
    Layout()
end

function catalog.Toggle()
    if not Settings() then Print("The catalog will be ready after login."); return end
    if not window then Create() end
    window:SetShown(not window:IsShown())
    if window:IsShown() then
        ns.ui.Front(window)
        ns.ui.StyleButtons(window)
        C_Timer.After(0, function() ns.ui.StyleButtons(window) end)
    end
end

function catalog.Show(name)
    if not Settings() then Print("The catalog will be ready after login."); return end
    if not window then Create() end
    local target
    for _, recipe in ipairs(data.recipes) do if recipe.name == name then target = recipe end end
    state.source = target and target.guide and (target.group or target.source) or "All"
    window.query, window.maximum = "", ""
    window.search:SetText("")
    window.maximumBox:SetText("")
    selected = target
    window:Show()
    ns.ui.Front(window)
    catalog.Refresh(true)
    ns.ui.StyleButtons(window)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
events:SetScript("OnEvent", function(_, _, itemID, success)
    if requested[itemID] and success and selected and selected.outputItemID == itemID and window and window:IsShown() then
        C_Timer.After(0, function() if window and window:IsShown() then Details() end end)
    end
end)
