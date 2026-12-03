local addonName, ns = ...

-- /mobhunt <name>: alerts (sound, text, a marker over the mob's nameplate, a MobHunter icon on the
-- minimap) when a mob with that name comes into range. Targeting it is left to the player:
-- TargetUnit is protected, so the addon only offers a button and a keybind that run
-- "/target <name>" when pressed.

local SCAN_SECONDS = 1
local PROBE_STEP = 8 -- minimap units between probe points; a dot answers within about 10, so 8 leaves no gaps
local PROBES_PER_FRAME = 30 -- minimap probes done per frame, so a scan never stalls the game
local PROBE_MS = 1 -- ...and at most about this many milliseconds of them per frame
local ALERT_SOUND = 8959 -- raid warning; used only if SOUNDKIT doesn't name it

local hunted -- list of normalized names being hunted, or nil
local tracker = ns.Hunt.NewTracker()
local ticker
local markers = {} -- nameplate unit token -> marker frame
local icons = {} -- minimap icon frames
local pendingMacro = false
local seenToken, seenName -- nameplate token and full name of a mob that matched; "/target" needs the full name

local frame = CreateFrame("Frame", addonName .. "EventFrame")
local handlers = {}

local function say(message)
    print("|cff66ccffMobHunter:|r " .. message)
end

-- The "Target" button is a secure button: its macro text can only be changed out of combat,
-- so a change made in combat waits for PLAYER_REGEN_ENABLED. The keybind works either way.
local button
local function showButton()
    return not (MobHunterDB and MobHunterDB.showButton == false)
end

-- An ordinary character macro ("MobHunter") that mirrors the button's text, for players who'd
-- rather have a bar button. Macro text isn't protected, so it can be edited out of combat.
local MACRO_NAME, MACRO_ICON = "MobHunter", 134400
-- The macro that targets a mob: clear a dead target, pick the mob if nothing is targeted, drop it again if
-- it is dead, stop if nothing is targeted, otherwise mark it with the skull (raid marker 8).
local function targetMacro(name)
    return table.concat({
        "/cleartarget [dead]",
        "/targetexact [noexists] " .. name,
        "/cleartarget [dead]",
        "/stopmacro [noexists]",
        "/tm 8",
    }, "\n")
end

local function syncMacro(create)
    if not (GetMacroIndexByName and EditMacro) then return false end
    local index = GetMacroIndexByName(MACRO_NAME)
    if (not index or index == 0) and create and CreateMacro then
        local ok = pcall(CreateMacro, MACRO_NAME, MACRO_ICON, "/mobhunt", true)
        if not ok then return false end
        index = GetMacroIndexByName(MACRO_NAME)
    end
    if not index or index == 0 then return false end
    local name = seenName or (hunted and hunted[1])
    pcall(EditMacro, index, nil, nil, name and targetMacro(name) or "/mobhunt")
    return true
end

local huntWindow -- the Hunt window (created on ADDON_LOADED)

-- Quest targets: mobs suggested by the quest log (see Quests.lua), listed in the Hunt window.
local suggestions, wantedItems = {}, {} -- the current list; item names quests still need
local needsItemInfo = false -- a needed item has no name yet
local autoAdded, dismissed = {}, {} -- names the addon added itself; names the player stopped hunting
local refreshSuggestions, applyAuto

local function soundOn()
    return not (MobHunterDB and MobHunterDB.playSound == false)
end

local function suggestionsOn()
    return not (MobHunterDB and MobHunterDB.showSuggestions == false)
end

local function autoAddOn()
    return MobHunterDB ~= nil and MobHunterDB.autoAddSuggestions == true
end

local function setPlaySound(on)
    MobHunterDB = MobHunterDB or {}
    MobHunterDB.playSound = on and true or false
    if huntWindow then huntWindow.SetSound(on) end
end

local applyMacro

local function setShowButton(on)
    MobHunterDB = MobHunterDB or {}
    MobHunterDB.showButton = on and true or false
    applyMacro()
end

function applyMacro()
    if not button then return end
    if InCombatLockdown() then
        pendingMacro = true
        return
    end
    pendingMacro = false
    syncMacro(false)
    button:SetAttribute("type", "macro")
    local name = seenName or (hunted and hunted[1])
    button:SetAttribute("macrotext", name and targetMacro(name) or "")
    button:SetText(name and ("Target " .. name) or "MobHunter")
    if seenToken and showButton() then button:Show() else button:Hide() end -- only while a match is in range
end

local function createButton()
    huntWindow = ns.HuntWindow.Create({
        onStart = function(text) ns.MobHunter.Start(text) end,
        onStop = function() ns.MobHunter.UserStop() end,
        onSound = function(on) ns.MobHunter.SetPlaySound(on) end,
        isSound = function() return ns.MobHunter.GetPlaySound() end,
        onSuggest = function(name) ns.MobHunter.AddHunt(name) end,
    })
    button = huntWindow.targetButton
    huntWindow.SetSound(soundOn()) -- OnShow doesn't fire for a frame that starts out shown
    huntWindow.frame:SetShown(ns.HuntWindow.ShouldShow())
end

local function setShowWindow(on)
    MobHunterDB = MobHunterDB or {}
    MobHunterDB.showHuntWindow = on and true or false
    if huntWindow then huntWindow.frame:SetShown(on and true or false) end
end

local function getShowWindow()
    return MobHunterDB ~= nil and MobHunterDB.showHuntWindow == true
end

local function markerFor(token)
    local marker = markers[token]
    if not marker then
        marker = CreateFrame("Frame", nil, UIParent)
        marker:SetSize(160, 20)
        marker.text = marker:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        marker.text:SetPoint("CENTER")
        markers[token] = marker
    end
    return marker
end

local function showMarker(unit)
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit.token)
    if not plate then return end
    local marker = markerFor(unit.token)
    marker.text:SetText("|cffff3333>> " .. tostring(unit.name) .. " <<|r")
    marker:ClearAllPoints()
    marker:SetPoint("BOTTOM", plate, "TOP", 0, 8)
    marker:Show()
end

local function hideMarkers()
    for _, marker in pairs(markers) do marker:Hide() end
end

-- MobHunter's icon on the minimap, one per hunted mob found among the tracking dots. The
-- client draws the dots itself and gives addons no way to hide them, so the icon is a child
-- frame above the minimap, a pixel larger than a dot, drawn on top of it.
local ICON_PATH = "Interface\\AddOns\\MobHunter\\icon"
local ICON_SIZE, MAX_ICONS = 11, 24
local function iconFor(i)
    local icon = icons[i]
    if not icon then
        icon = CreateFrame("Frame", nil, Minimap)
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:SetFrameStrata("HIGH")
        icon.texture = icon:CreateTexture(nil, "OVERLAY")
        icon.texture:SetAllPoints()
        icon.texture:SetTexture(ICON_PATH)
        icons[i] = icon
    end
    return icon
end

-- centres: list of { dx, dy } offsets from the minimap's middle, as Probe.Find returns them.
local function showIcons(centres)
    if not (Minimap and CreateFrame) then return end
    local radius = Minimap:GetWidth() / 2
    for i = 1, math.min(#centres, MAX_ICONS) do
        local icon = iconFor(i)
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", Minimap, "BOTTOMLEFT", radius + centres[i][1], radius + centres[i][2])
        icon:Show()
    end
    for i = math.min(#centres, MAX_ICONS) + 1, #icons do icons[i]:Hide() end
end

local function hideIcons()
    for _, icon in ipairs(icons) do icon:Hide() end
end

-- A window with the text in a selectable box, so it can be copied with Ctrl+C (chat can't be).
local reportFrame
local function showReport(title, text)
    if not reportFrame then
        reportFrame = CreateFrame("Frame", "MobHunterReportFrame", UIParent, "BasicFrameTemplateWithInset")
        reportFrame:SetSize(520, 360)
        reportFrame:SetPoint("CENTER")
        reportFrame:SetFrameStrata("DIALOG")
        reportFrame:SetMovable(true)
        reportFrame:EnableMouse(true)
        reportFrame:RegisterForDrag("LeftButton")
        reportFrame:SetScript("OnDragStart", reportFrame.StartMoving)
        reportFrame:SetScript("OnDragStop", reportFrame.StopMovingOrSizing)
        if UISpecialFrames then table.insert(UISpecialFrames, "MobHunterReportFrame") end -- Esc closes it
        local scroll = CreateFrame("ScrollFrame", "MobHunterReportScroll", reportFrame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 12, -32)
        scroll:SetPoint("BOTTOMRIGHT", -32, 12)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject(ChatFontNormal or GameFontHighlight)
        box:SetWidth(470)
        box:SetScript("OnEscapePressed", function() reportFrame:Hide() end)
        scroll:SetScrollChild(box)
        reportFrame.box = box
    end
    if type(reportFrame.TitleText) == "table" then reportFrame.TitleText:SetText(title) end
    reportFrame.box:SetText(text)
    reportFrame:Show()
    reportFrame.box:SetFocus()
    reportFrame.box:HighlightText() -- selected: just press Ctrl+C
end

local function alert(name)
    local sound = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or ALERT_SOUND
    if soundOn() then pcall(PlaySound, sound) end
    say("found |cffffff00" .. tostring(name) .. "|r. Press the Target button or your MobHunter keybind to target it.")
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage("MobHunter: " .. tostring(name), 1, 0.2, 0.2)
    end
end

-- What the client says is in range: the visible nameplates.
local function readUnits()
    local units = {}
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return units end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local token = plate.unitToken
        if token then
            units[#units + 1] = {
                token = token,
                name = UnitName(token),
                guid = UnitGUID(token),
                isDead = UnitIsDead(token),
                isPlayer = UnitIsPlayer(token),
                isTarget = UnitIsUnit and UnitIsUnit(token, "target") or false,
            }
        end
    end
    return units
end

-- True when the player's current target is a mob being hunted: already found, so no sound.
local function targetIsHunted()
    if not (UnitExists and UnitExists("target")) then return false end
    if UnitIsPlayer("target") or UnitIsDead("target") then return false end
    return ns.Hunt.Matches(hunted, UnitName("target"))
end

-- The minimap scan runs as a job advanced a few probes per frame, then waits (longer after
-- scans that found nothing) before the next one.
local job, nextScan, emptyScans = nil, 0, 0
local driver

local function now()
    return GetTime and GetTime() or 0
end

local function stopJob()
    job = nil
    if driver then driver:SetScript("OnUpdate", nil) end
end

local function finishMinimapScan(centres)
    if #centres > 0 then
        emptyScans = 0
        if not tracker.onMinimap and not targetIsHunted() then alert(ns.Hunt.Describe(hunted)) end
        tracker.onMinimap = true
        showIcons(centres)
    else
        emptyScans = emptyScans + 1
        tracker.onMinimap = nil
        hideIcons()
    end
    nextScan = now() + SCAN_SECONDS * (1 + math.min(emptyScans, 3))
end

local function advanceJob()
    if not job then return end
    if not hunted or InCombatLockdown() then return stopJob() end
    local done, centres = ns.Probe.Advance(job, PROBES_PER_FRAME, PROBE_MS)
    if done then
        stopJob()
        finishMinimapScan(centres)
    end
end

local function scan()
    if not hunted then return end

    -- 1) mobs in range (nameplates)
    for _, unit in ipairs(ns.Hunt.Scan(tracker, hunted, readUnits())) do
        if not unit.isTarget then alert(unit.name) end
        showMarker(unit)
        seenToken, seenName = unit.token, unit.name
        applyMacro()
    end

    -- 2) mobs among the minimap's tracking dots, when something is being tracked (they get our icon)
    if not job and now() >= nextScan and not InCombatLockdown() and ns.Probe.Available(Minimap)
        and ns.Probe.IsTracking() then
        job = ns.Probe.StartScan(Minimap, hunted, PROBE_STEP)
        if job then
            driver = driver or CreateFrame("Frame", "MobHunterDriverFrame")
            driver:SetScript("OnUpdate", advanceJob)
        end
    end
end

local function stop()
    hunted, seenToken, seenName, autoAdded = nil, nil, nil, {}
    stopJob()
    nextScan, emptyScans = 0, 0
    if huntWindow then huntWindow.SetHunting(nil) end
    tracker = ns.Hunt.NewTracker()
    if ticker then ticker:Cancel(); ticker = nil end
    hideMarkers()
    hideIcons()
    applyMacro()
end

-- Begins hunting a list of normalized names (assumes nothing is being hunted).
local function begin(names)
    hunted = names
    if not button then createButton() end
    huntWindow.SetHunting(names)
    applyMacro()
    if C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(SCAN_SECONDS, scan) end
    say("hunting |cffffff00" .. ns.Hunt.Describe(names) .. "|r. Type /mobhunt stop to cancel.")
    local ok, shown = pcall(GetCVar, "nameplateShowEnemies")
    if ok and shown == "0" then
        say("enemy nameplates are off, so mobs in range can't be seen. Turn them on (Options > Interface > Names, or the V key).")
    end
    scan()
end

-- names: a list of normalized names, or text like "raptor, lion".
local function start(names)
    if type(names) ~= "table" then names = ns.Hunt.ParseNames(names) end
    if #names == 0 then return end
    stop()
    begin(names)
    applyAuto()
end

-- Adds one mob to the hunt without disturbing the others (a quest target was clicked).
local function addHunt(name)
    local key = ns.Hunt.Normalize(name)
    if key == "" then return end
    if not hunted then
        begin({ key })
        return
    end
    for _, existing in ipairs(hunted) do
        if existing == key then return end
    end
    hunted[#hunted + 1] = key
    huntWindow.SetHunting(hunted)
    applyMacro()
    say("also hunting |cffffff00" .. key .. "|r.")
end

-- What the player asked for: Stop (button or /mobhunt stop). Remembers the current quest targets
-- so automatic adding doesn't start them again straight away.
local function userStop()
    for _, suggestion in ipairs(suggestions) do dismissed[ns.Hunt.Normalize(suggestion.name)] = true end
    stop()
end

-- With "add quest targets automatically" on, hunts every suggestion (except ones the player
-- stopped), and drops the ones it added when their objective is done.
function applyAuto()
    if not autoAddOn() then return end
    local current = {}
    for _, suggestion in ipairs(suggestions) do
        local key = ns.Hunt.Normalize(suggestion.name)
        current[key] = true
        if not dismissed[key] then
            local already = false
            for _, existing in ipairs(hunted or {}) do
                if existing == key then already = true end
            end
            if not already then
                autoAdded[key] = true
                addHunt(key)
            end
        end
    end
    for key in pairs(dismissed) do
        if not current[key] then dismissed[key] = nil end
    end
    if not hunted then return end
    local changed = false
    for i = #hunted, 1, -1 do
        if autoAdded[hunted[i]] and not current[hunted[i]] then
            autoAdded[hunted[i]] = nil
            table.remove(hunted, i)
            changed = true
        end
    end
    if changed then
        if #hunted == 0 then
            stop()
        else
            huntWindow.SetHunting(hunted)
            applyMacro()
        end
    end
end

-- Re-reads the quest log (a moment after the last change: the log fires many updates at once).
local refreshPending = false
local function doRefresh()
    refreshPending = false
    if not suggestionsOn() then
        suggestions, wantedItems, needsItemInfo = {}, {}, false
    else
        suggestions, wantedItems, needsItemInfo = ns.Quests.Collect(ns.Drops.ForRow)
    end
    if huntWindow then huntWindow.SetSuggestions(suggestions) end
    applyAuto()
end

function refreshSuggestions(now)
    if now or not (C_Timer and C_Timer.After) then
        doRefresh()
    elseif not refreshPending then
        refreshPending = true
        C_Timer.After(1, doRefresh)
    end
end

function handlers.ADDON_LOADED(loadedName)
    if loadedName ~= addonName then return end
    MobHunterDB = MobHunterDB or {}
    if MobHunterDB.showButton == nil then MobHunterDB.showButton = true end
    if MobHunterDB.playSound == nil then MobHunterDB.playSound = true end
    if MobHunterDB.showSuggestions == nil then MobHunterDB.showSuggestions = true end
    if MobHunterDB.autoAddSuggestions == nil then MobHunterDB.autoAddSuggestions = false end
    createButton()
    if ns.Options then ns.Options.Register() end
    frame:UnregisterEvent("ADDON_LOADED")
end

function handlers.QUEST_LOG_UPDATE()
    refreshSuggestions()
end

-- Item names arrive a moment after the log shows them blank ("0/15  ").
function handlers.GET_ITEM_INFO_RECEIVED()
    if needsItemInfo then refreshSuggestions() end
end

-- Looting an item a quest still needs from a mob you have targeted teaches us that mob drops it.
function handlers.LOOT_OPENED()
    if next(wantedItems) == nil then return end
    if not (GetNumLootItems and GetLootSlotLink and GetLootSourceInfo and UnitGUID and UnitName) then return end
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local itemName = type(link) == "string" and link:match("%[(.-)%]")
        if itemName and wantedItems[ns.Hunt.Normalize(itemName)] then
            local sources = { GetLootSourceInfo(slot) }
            for i = 1, #sources, 2 do
                for _, unit in ipairs({ "target", "mouseover" }) do
                    local ok, same = pcall(function() return UnitGUID(unit) == sources[i] end)
                    if ok and same and not (UnitIsPlayer and UnitIsPlayer(unit)) then
                        ns.Drops.Learn(itemName, UnitName(unit))
                        break
                    end
                end
            end
        end
    end
    refreshSuggestions()
end

function handlers.NAME_PLATE_UNIT_ADDED()
    scan()
end

function handlers.NAME_PLATE_UNIT_REMOVED(token)
    if markers[token] then markers[token]:Hide() end
    if token == seenToken then
        seenToken, seenName = nil, nil
        applyMacro()
    end
end

function handlers.PLAYER_REGEN_ENABLED()
    if pendingMacro then applyMacro() end
end

frame:SetScript("OnEvent", function(_, event, ...)
    local handler = handlers[event]
    if handler then handler(...) end
end)

for event in pairs(handlers) do
    frame:RegisterEvent(event)
end

_G["BINDING_HEADER_MOBHUNTER"] = "MobHunter"
_G["BINDING_NAME_CLICK MobHunterTargetButton:LeftButton"] = "Target the hunted mob"

local function showDebug()
    local report = ns.Probe.Diagnose(Minimap, PROBE_STEP, hunted)
    MobHunterDB = MobHunterDB or {}
    MobHunterDB.lastDebug = report -- also lands in the SavedVariables file on /reload or logout
    showReport("MobHunter debug", table.concat(report, "\n"))
    say("debug info is in the window (already selected: press Ctrl+C to copy). It is also saved to MobHunter.lua in your WTF\\Account\\<account>\\SavedVariables folder after /reload.")
end

local function createMacro()
    if InCombatLockdown() then
        say("can't create a macro during combat.")
    elseif syncMacro(true) then
        applyMacro()
        say("macro |cffffff00MobHunter|r is ready. Open /macro and drag it to an action bar. It follows your hunt and targets the mob it matched.")
    else
        say("couldn't create the macro (the macro list may be full).")
    end
end

SLASH_MOBHUNT1 = "/mobhunt"
SLASH_MOBHUNT2 = "/mobhunter"
SlashCmdList["MOBHUNT"] = function(msg)
    local command = ns.Hunt.ParseCommand(msg)
    if command.action == "hunt" then
        start(command.names)
    elseif command.action == "stop" then
        userStop()
        say("stopped.")
    elseif command.action == "button" then
        if command.on ~= nil then setShowButton(command.on) end
        say("the Target button is " .. (showButton() and "on" or "off") .. ". /mobhunt button on|off to change it.")
    elseif command.action == "sound" then
        if command.on ~= nil then setPlaySound(command.on) end
        say("the alert sound is " .. (soundOn() and "on" or "off") .. ". /mobhunt sound on|off to change it.")
    elseif command.action == "window" then
        setShowWindow(not getShowWindow())
        say("the Hunt window is " .. (getShowWindow() and "shown" or "hidden") .. ".")
    elseif command.action == "quests" then
        refreshSuggestions(true)
        if #suggestions == 0 then
            say("no quest targets right now. They come from kill and item objectives in your quest log; click one in the Hunt window to hunt it.")
        else
            for _, suggestion in ipairs(suggestions) do
                say("|cffffff00" .. suggestion.name .. "|r  (" .. table.concat(suggestion.quests, ", ") .. ")")
            end
        end
    elseif command.action == "options" then
        if ns.Options and ns.Options.Open then ns.Options.Open() end
    elseif command.action == "debug" then
        showDebug()
    elseif command.action == "macro" then
        createMacro()
    elseif command.action == "target" then
        -- Targeting is protected: it only runs from a click or keypress on a secure button, never
        -- from a slash command. A macro can click the button (shown or not) instead.
        say("addons can't target from a slash command. Type |cffffff00/mobhunt macro|r to make a MobHunter macro for your action bar (or bind a key under Keybindings > AddOns > MobHunter).")
    elseif command.action == "status" then
        say(hunted and ("hunting |cffffff00" .. ns.Hunt.Describe(hunted) .. "|r.") or "not hunting anything. Type /mobhunt <mob name>, or several: /mobhunt raptor, lion.")
    else
        say("/mobhunt <mob name> to start, /mobhunt stop to cancel, /mobhunt window to show or hide the Hunt window, /mobhunt options.")
    end
end

local function setShowSuggestions(on)
    MobHunterDB = MobHunterDB or {}
    MobHunterDB.showSuggestions = on and true or false
    refreshSuggestions(true)
end

local function setAutoAdd(on)
    MobHunterDB = MobHunterDB or {}
    MobHunterDB.autoAddSuggestions = on and true or false
    applyAuto()
end

ns.MobHunter = { AddHunt = addHunt, UserStop = userStop, RefreshSuggestions = refreshSuggestions,
    GetSuggestions = function() return suggestions end, SetShowSuggestions = setShowSuggestions,
    GetShowSuggestions = suggestionsOn, SetAutoAdd = setAutoAdd, GetAutoAdd = autoAddOn,
    Start = start, Stop = stop, Scan = scan, SetShowButton = setShowButton,
    GetShowButton = showButton, GetWindow = function() return huntWindow end, SetPlaySound = setPlaySound, GetPlaySound = soundOn, SetShowWindow = setShowWindow, GetShowWindow = getShowWindow, CreateMacro = createMacro, ShowDebug = showDebug }
