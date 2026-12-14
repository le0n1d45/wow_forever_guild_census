local addonName, ns = ...

-- The addon's page in the game's options window. Same registration as MobHunter.
local Options = {}
ns.Options = Options

local category

local function build()
    local panel = CreateFrame("Frame", addonName .. "OptionsPanel")
    panel.name = "FindMyCursor"
    panel.controls = {}

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("FindMyCursor")

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    hint:SetPoint("TOPLEFT", 16, -44)
    hint:SetText("Bind a key under Options > Keybindings > AddOns > FindMyCursor, or type /findmycursor.")

    local function addSlider(key, text, y, low, high, onChange)
        local name = addonName .. key .. "Slider"
        local slider = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT", 20, y)
        slider:SetWidth(220)
        slider:SetMinMaxValues(low, high)
        slider:SetValueStep(1)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 6)
        slider.label = label
        slider.baseText = text
        slider:SetScript("OnValueChanged", function(self, value)
            if self.populating then return end
            value = math.floor(value + 0.5)
            self.label:SetText(self.baseText .. ": " .. value)
            onChange(value)
        end)
        for _, part in ipairs({ "Low", "High" }) do
            local fs = slider[part] or _G[name .. part]
            if type(fs) == "table" then fs:SetText(part == "Low" and low or high) end
        end
        local fs = slider.Text or _G[name .. "Text"]
        if type(fs) == "table" then fs:SetText("") end
        panel.controls[key] = slider
        return slider
    end

    local ringsSlider = addSlider("rings", "Rings", -90, ns.Ping.MIN_RINGS, ns.Ping.MAX_RINGS,
        function(value) ns.FindMyCursor.SetRings(value) end)
    local sizeSlider = addSlider("size", "Size (outer radius)", -150, ns.Ping.MIN_SIZE, ns.Ping.MAX_SIZE,
        function(value) ns.FindMyCursor.SetSize(value) end)

    local test = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    test:SetSize(120, 24)
    test:SetPoint("TOPLEFT", 16, -190)
    test:SetText("Test ping")
    test:SetScript("OnClick", function() ns.FindMyCursor.Ping() end)
    panel.controls.test = test

    local function populate()
        for slider, value in pairs({ [ringsSlider] = ns.FindMyCursor.GetRings(), [sizeSlider] = ns.FindMyCursor.GetSize() }) do
            slider.populating = true
            slider:SetValue(value)
            slider.populating = false
            slider.label:SetText(slider.baseText .. ": " .. value)
        end
    end
    panel.OnDefault = function()
        ns.FindMyCursor.SetRings(ns.Ping.DEFAULT_RINGS)
        ns.FindMyCursor.SetSize(ns.Ping.DEFAULT_SIZE)
        populate()
    end
    panel:SetScript("OnShow", populate)
    populate()
    return panel
end

-- Call once FindMyCursorDB is initialised (after ADDON_LOADED).
function Options.Register()
    local panel = build()
    Options.panel = panel
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

function Options.Open()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        -- Known quirk: the first call only opens the frame on some clients.
        InterfaceOptionsFrame_OpenToCategory(Options.panel)
        InterfaceOptionsFrame_OpenToCategory(Options.panel)
    end
end
