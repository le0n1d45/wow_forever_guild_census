local addonName, ns = ...

-- The settings, in two places that share one set of controls: the addon's page in the game's
-- options window, and a small setup window that opens by itself the first time the addon loads
-- (and on /findmycursor setup), so a new player finds the hotkey setting straight away.
local Options = {}
ns.Options = Options

local category
local setupWindow
local sliderCount = 0

local function say(message)
    print("|cff66ccffFindMyCursor:|r " .. message)
end

-- Opens the game's colour picker on (r, g, b) and calls onChange(r, g, b) as the player picks,
-- and with the old colour if they cancel. Current clients take a table; older ones use fields.
function Options.PickColor(r, g, b, onChange)
    local function picked()
        onChange(ColorPickerFrame:GetColorRGB())
    end
    local function cancelled()
        onChange(r, g, b)
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b, hasOpacity = false, swatchFunc = picked, cancelFunc = cancelled,
        })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = picked
        ColorPickerFrame.cancelFunc = cancelled
        ColorPickerFrame:SetColorRGB(r, g, b)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

-- Builds every control inside `parent`, starting `top` pixels down. Returns { Refresh = fn,
-- controls = {...} }; Refresh re-reads the saved settings into the controls.
local function buildContent(parent, top)
    local FMC, Ping = ns.FindMyCursor, ns.Ping
    local content = { controls = {} }

    local function label(text, x, y, template)
        local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetText(text)
        return fs
    end

    -- Hotkey: click the button, then press the key or combination to use.
    label("Hotkey:", 16, top - 6)
    local keyButton = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    keyButton:SetSize(180, 24)
    keyButton:SetPoint("TOPLEFT", 80, top)
    keyButton:RegisterForClicks("AnyUp")
    content.controls.hotkey = keyButton
    local clearButton = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    clearButton:SetSize(60, 24)
    clearButton:SetPoint("TOPLEFT", 268, top)
    clearButton:SetText("Clear")
    content.controls.clearHotkey = clearButton
    label("Click the button, then press the key or key combination you want. Esc cancels.", 16, top - 32, "GameFontNormalSmall")

    -- Key capture. A frame that is hidden unless we are listening does the grabbing, because a hidden
    -- frame can never hold on to the keyboard: whatever goes wrong, hiding it gives every key back.
    -- The capture ends at once on a key, Esc, a click, the window closing, or after CAPTURE_SECONDS.
    local CAPTURE_SECONDS = 10
    local capturing, waited = false, 0
    local capture = CreateFrame("Frame", nil, parent)
    capture:EnableKeyboard(true)
    if capture.SetPropagateKeyboardInput then capture:SetPropagateKeyboardInput(false) end
    capture:Hide()
    content.controls.capture = capture

    local function refreshKey()
        local text = FMC.GetHotkey()
        keyButton:SetText(capturing and "Press a key..." or (text or "Not set"))
    end
    local function stopCapture()
        capturing = false
        capture:Hide()
        refreshKey()
    end
    -- Ends the capture first, then binds, so an error while binding can't leave the keyboard grabbed.
    local function finish(key)
        stopCapture()
        local ok, bound, info = pcall(FMC.SetHotkey, key)
        if not ok then
            say("couldn't set the hotkey: " .. tostring(bound))
        elseif bound then
            say("hotkey set to |cffffff00" .. tostring(FMC.GetHotkey() or key) .. "|r." .. (info and (" It replaced " .. info .. ".") or ""))
        else
            say(tostring(info))
        end
        refreshKey()
    end
    keyButton:SetScript("OnClick", function(_, mouseButton)
        if capturing then
            local name = ns.Keys.MouseButton(mouseButton)
            if name then finish(name) else stopCapture() end -- a left or right click cancels
        else
            capturing, waited = true, 0
            capture:Show()
            refreshKey()
        end
    end)
    capture:SetScript("OnKeyDown", function(_, key)
        if not capturing then return end
        if key == "ESCAPE" then return stopCapture() end
        local built = ns.Keys.Build(key, IsAltKeyDown(), IsControlKeyDown(), IsShiftKeyDown())
        if built then finish(built) end
    end)
    capture:SetScript("OnUpdate", function(_, dt)
        waited = waited + dt
        if waited >= CAPTURE_SECONDS then stopCapture() end
    end)
    capture:SetScript("OnHide", function()
        if capturing then capturing = false; refreshKey() end
    end)
    clearButton:SetScript("OnClick", function()
        local ok, err = FMC.ClearHotkey()
        if not ok then say(err) end
        refreshKey()
    end)

    -- Rings and size.
    local function addSlider(key, text, y, low, high, onChange)
        sliderCount = sliderCount + 1
        local name = "FindMyCursorSlider" .. sliderCount -- the slider template wants a unique global name
        local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT", 20, y)
        slider:SetWidth(220)
        slider:SetMinMaxValues(low, high)
        slider:SetValueStep(1)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        local title = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        title:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 6)
        slider.label = title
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
        content.controls[key] = slider
        return slider
    end
    local ringsSlider, sizeSlider
    ringsSlider = addSlider("rings", "Rings", top - 82, Ping.MIN_RINGS, Ping.MAX_RINGS, function(value)
        FMC.SetRings(value)
        content.Refresh()
    end)
    sizeSlider = addSlider("size", "Size (outer radius)", top - 142, Ping.MIN_SIZE, Ping.MAX_SIZE,
        function(value) FMC.SetSize(value) end)

    -- One colour swatch per ring; only as many show as there are rings.
    label("Ring colours (click one to pick; the dot takes the last ring's colour):", 16, top - 172)
    local swatches = {}
    for i = 1, Ping.MAX_RINGS do
        local column, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local swatch = CreateFrame("Button", nil, parent)
        swatch:SetSize(22, 22)
        swatch:SetPoint("TOPLEFT", 20 + column * 100, top - 200 - row * 32)
        swatch.border = swatch:CreateTexture(nil, "BACKGROUND")
        swatch.border:SetAllPoints()
        swatch.border:SetColorTexture(1, 1, 1, 1)
        swatch.fill = swatch:CreateTexture(nil, "ARTWORK")
        swatch.fill:SetPoint("TOPLEFT", 1, -1)
        swatch.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        swatch.text = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        swatch.text:SetPoint("LEFT", swatch, "RIGHT", 6, 0)
        swatch.text:SetText("Ring " .. i)
        swatch:SetScript("OnClick", function()
            local r, g, b = FMC.GetColor(i)
            Options.PickColor(r, g, b, function(nr, ng, nb)
                FMC.SetColor(i, nr, ng, nb)
                content.Refresh()
            end)
        end)
        swatches[i] = swatch
    end
    content.controls.swatches = swatches

    local test = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    test:SetSize(110, 24)
    test:SetPoint("TOPLEFT", 16, top - 272)
    test:SetText("Test ping")
    test:SetScript("OnClick", function() FMC.Ping() end)
    content.controls.test = test
    local reset = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    reset:SetSize(130, 24)
    reset:SetPoint("TOPLEFT", 134, top - 272)
    reset:SetText("Colours to black")
    reset:SetScript("OnClick", function()
        FMC.ResetColors()
        content.Refresh()
    end)
    content.controls.resetColors = reset
    local rainbow = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    rainbow:SetSize(100, 24)
    rainbow:SetPoint("TOPLEFT", 272, top - 272)
    rainbow:SetText("Rainbow")
    rainbow:SetScript("OnClick", function()
        FMC.ApplyRainbow()
        content.Refresh()
    end)
    content.controls.rainbow = rainbow

    local macro = label("In a macro: /findmycursor ping", 16, top - 308, "GameFontNormalSmall")
    content.controls.macro = macro

    function content.Refresh()
        for slider, value in pairs({ [ringsSlider] = FMC.GetRings(), [sizeSlider] = FMC.GetSize() }) do
            slider.populating = true
            slider:SetValue(value)
            slider.populating = false
            slider.label:SetText(slider.baseText .. ": " .. value)
        end
        for i, swatch in ipairs(swatches) do
            local visible = i <= FMC.GetRings()
            swatch:SetShown(visible)
            swatch.text:SetShown(visible)
            swatch.fill:SetColorTexture(FMC.GetColor(i))
        end
        refreshKey()
    end
    content.Refresh()
    return content
end

local function buildPanel()
    local panel = CreateFrame("Frame", "FindMyCursorOptionsPanel")
    panel.name = "FindMyCursor-Forever"
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("FindMyCursor-Forever")
    panel.content = buildContent(panel, -50)
    panel.controls = panel.content.controls
    panel.OnDefault = function()
        ns.FindMyCursor.SetRings(ns.Ping.DEFAULT_RINGS)
        ns.FindMyCursor.SetSize(ns.Ping.DEFAULT_SIZE)
        ns.FindMyCursor.ResetColors()
        panel.content.Refresh()
    end
    panel:SetScript("OnShow", panel.content.Refresh)
    return panel
end

-- Call once FindMyCursorDB is initialised (after ADDON_LOADED).
function Options.Register()
    local panel = buildPanel()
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

-- The small setup window: the same controls, in a window of their own.
function Options.OpenSetup()
    if not setupWindow then
        local window = CreateFrame("Frame", "FindMyCursorSetup", UIParent, "BasicFrameTemplateWithInset")
        window:SetSize(440, 420)
        window:SetPoint("CENTER")
        window:SetFrameStrata("DIALOG")
        window:SetMovable(true)
        window:EnableMouse(true)
        window:RegisterForDrag("LeftButton")
        window:SetScript("OnDragStart", function(self) self:StartMoving() end)
        window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        if window.TitleText then window.TitleText:SetText("FindMyCursor-Forever setup") end
        window.content = buildContent(window, -40)
        local done = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
        done:SetSize(100, 24)
        done:SetPoint("BOTTOMRIGHT", -16, 14)
        done:SetText("Done")
        done:SetScript("OnClick", function() window:Hide() end)
        window.done = done
        window:SetScript("OnShow", function(self) self.content.Refresh() end)
        if UISpecialFrames then table.insert(UISpecialFrames, "FindMyCursorSetup") end
        setupWindow = window
        Options.setupWindow = window
    end
    setupWindow.content.Refresh()
    setupWindow:Show()
end
