local addonName, ns = ...

-- Press the bound key (or type /findmycursor) and black rings shrink onto the mouse cursor,
-- leaving a dot, then disappear one second after the key press. The rings are drawn with Line
-- objects (like Guild Census's pie charts), so the addon needs no texture files.

local SEGMENTS = 48 -- straight pieces per ring
local THICKNESS = 4
local DOT_SPOKES, DOT_RADIUS, DOT_THICKNESS = 12, 5, 3

local canvas -- full-screen frame above everything that holds the lines
local ringLines, dotLines = {}, {}
local elapsed = 0
local draw -- draws one frame of the ping (defined below)

local function say(message)
    print("|cff66ccffFindMyCursor:|r " .. message)
end

local function db()
    FindMyCursorDB = FindMyCursorDB or {}
    return FindMyCursorDB
end

local function getRings() return ns.Ping.ClampRings(db().rings) end
local function getSize() return ns.Ping.ClampSize(db().size) end

local function setRings(value) db().rings = ns.Ping.ClampRings(value) end
local function setSize(value) db().size = ns.Ping.ClampSize(value) end

local function makeLine()
    local line = canvas:CreateLine(nil, "OVERLAY")
    line:SetColorTexture(0, 0, 0, 1)
    line:Hide()
    return line
end

local function createCanvas()
    canvas = CreateFrame("Frame", addonName .. "Canvas", UIParent)
    canvas:SetAllPoints(UIParent)
    canvas:SetFrameStrata("TOOLTIP")
    canvas:Hide()
    for ring = 1, ns.Ping.MAX_RINGS do
        ringLines[ring] = {}
        for j = 1, SEGMENTS do
            local line = makeLine()
            line:SetThickness(THICKNESS)
            ringLines[ring][j] = line
        end
    end
    for j = 1, DOT_SPOKES do
        local line = makeLine()
        line:SetThickness(DOT_THICKNESS)
        dotLines[j] = line
    end
    canvas:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        draw()
    end)
end

local function cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    if not scale or scale == 0 then scale = 1 end
    return x / scale, y / scale
end

local function drawRing(lines, cx, cy, radius)
    for j = 1, SEGMENTS do
        local a1, a2 = 2 * math.pi * (j - 1) / SEGMENTS, 2 * math.pi * j / SEGMENTS
        lines[j]:SetStartPoint("BOTTOMLEFT", canvas, cx + radius * math.cos(a1), cy + radius * math.sin(a1))
        lines[j]:SetEndPoint("BOTTOMLEFT", canvas, cx + radius * math.cos(a2), cy + radius * math.sin(a2))
        lines[j]:Show()
    end
end

local function hideLines(lines)
    for _, line in ipairs(lines) do line:Hide() end
end

local function stop()
    canvas:Hide()
    for _, lines in ipairs(ringLines) do hideLines(lines) end
    hideLines(dotLines)
end

-- Draws the current frame of the ping, or ends it when the second is up.
draw = function()
    local rings = getRings()
    local radii = ns.Ping.Radii(elapsed, rings, getSize())
    if not radii then return stop() end
    local cx, cy = cursor()
    for ring = 1, ns.Ping.MAX_RINGS do
        if radii[ring] then
            drawRing(ringLines[ring], cx, cy, radii[ring])
        else
            hideLines(ringLines[ring])
        end
    end
    for j = 1, DOT_SPOKES do
        local angle = 2 * math.pi * (j - 1) / DOT_SPOKES
        dotLines[j]:SetStartPoint("BOTTOMLEFT", canvas, cx, cy)
        dotLines[j]:SetEndPoint("BOTTOMLEFT", canvas, cx + DOT_RADIUS * math.cos(angle), cy + DOT_RADIUS * math.sin(angle))
        dotLines[j]:Show()
    end
end

-- The key binding calls this (see Bindings.xml); pressing it again restarts the ping.
function FindMyCursor_Ping()
    if not canvas then return end
    elapsed = 0
    canvas:Show()
    draw()
end

_G["BINDING_HEADER_FINDMYCURSOR"] = "FindMyCursor"
_G["BINDING_NAME_FINDMYCURSOR_PING"] = "Ping the mouse cursor"

local frame = CreateFrame("Frame", addonName .. "EventFrame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, loadedName)
    if event ~= "ADDON_LOADED" or loadedName ~= addonName then return end
    FindMyCursorDB = FindMyCursorDB or {}
    if FindMyCursorDB.rings == nil then FindMyCursorDB.rings = ns.Ping.DEFAULT_RINGS end
    if FindMyCursorDB.size == nil then FindMyCursorDB.size = ns.Ping.DEFAULT_SIZE end
    createCanvas()
    if ns.Options then ns.Options.Register() end
    self:UnregisterEvent("ADDON_LOADED")
end)

SLASH_FINDMYCURSOR1 = "/findmycursor"
SLASH_FINDMYCURSOR2 = "/fmc"
SlashCmdList["FINDMYCURSOR"] = function(msg)
    local command = ns.Ping.ParseCommand(msg)
    if command.action == "ping" then
        FindMyCursor_Ping()
    elseif command.action == "rings" then
        setRings(command.value)
        say("rings: " .. getRings() .. ".")
    elseif command.action == "size" then
        setSize(command.value)
        say("size: " .. getSize() .. ".")
    elseif command.action == "status" then
        say(command.setting == "rings" and ("rings: " .. getRings() .. " (" .. ns.Ping.MIN_RINGS .. " to " .. ns.Ping.MAX_RINGS .. ").")
            or ("size: " .. getSize() .. " (" .. ns.Ping.MIN_SIZE .. " to " .. ns.Ping.MAX_SIZE .. ")."))
    elseif command.action == "options" then
        if ns.Options and ns.Options.Open then ns.Options.Open() end
    else
        say("/findmycursor pings the cursor. /findmycursor rings <n>, /findmycursor size <n>, /findmycursor options. Bind a key under Keybindings > AddOns > FindMyCursor.")
    end
end

ns.FindMyCursor = { Ping = FindMyCursor_Ping, GetRings = getRings, SetRings = setRings,
    GetSize = getSize, SetSize = setSize, IsShown = function() return canvas and canvas:IsShown() end }
