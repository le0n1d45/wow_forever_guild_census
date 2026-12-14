local _, ns = ...

-- The maths of the ping, with no game calls so it can be tested: how many rings, how big, and
-- where each ring is at a given moment. Rings are launched one after another from the outer
-- radius and shrink to the cursor, like a sonar; a dot stays on the cursor until the ping ends.
local Ping = {}
ns.Ping = Ping

Ping.DURATION = 1 -- seconds from the key press until everything is gone
Ping.TRAVEL_FRACTION = 0.5 -- a ring takes this share of DURATION to shrink to nothing
Ping.DEFAULT_RINGS, Ping.MIN_RINGS, Ping.MAX_RINGS = 4, 1, 8
Ping.DEFAULT_SIZE, Ping.MIN_SIZE, Ping.MAX_SIZE = 120, 40, 300 -- outer radius, in UI units

local function clamp(value, low, high, default)
    value = tonumber(value)
    if not value or value ~= value then return default end
    return math.max(low, math.min(high, math.floor(value + 0.5)))
end

function Ping.ClampRings(value)
    return clamp(value, Ping.MIN_RINGS, Ping.MAX_RINGS, Ping.DEFAULT_RINGS)
end

function Ping.ClampSize(value)
    return clamp(value, Ping.MIN_SIZE, Ping.MAX_SIZE, Ping.DEFAULT_SIZE)
end

-- Ring colours: each ring has its own, black unless the player picked another. Stored as a list
-- of { r, g, b } with values from 0 to 1; anything missing or malformed reads as black.
function Ping.ClampColor(r, g, b)
    local function channel(v)
        v = tonumber(v)
        if not v or v ~= v then return 0 end
        return math.max(0, math.min(1, v))
    end
    return channel(r), channel(g), channel(b)
end

function Ping.ColorFor(colors, ring)
    local c = type(colors) == "table" and colors[ring]
    if type(c) ~= "table" then return 0, 0, 0 end
    return Ping.ClampColor(c.r, c.g, c.b)
end

-- A rainbow for `rings` rings: red on the first, through orange, yellow, green and blue, to
-- violet on the last (a single ring is red). Returns a list of { r, g, b }.
function Ping.Rainbow(rings)
    local colors = {}
    for i = 1, rings do
        local hue = rings > 1 and (i - 1) / (rings - 1) * 0.75 or 0 -- 0 is red, 0.75 is violet
        local sector = hue * 6
        local f = sector - math.floor(sector)
        local r, g, b
        local n = math.floor(sector)
        if n == 0 then r, g, b = 1, f, 0
        elseif n == 1 then r, g, b = 1 - f, 1, 0
        elseif n == 2 then r, g, b = 0, 1, f
        elseif n == 3 then r, g, b = 0, 1 - f, 1
        else r, g, b = f, 0, 1 end
        colors[i] = { r = r, g = g, b = b }
    end
    return colors
end

-- The radius of each ring `elapsed` seconds after the key press: a list indexed by ring, with
-- false for a ring that hasn't been launched yet or has already reached the cursor. The last
-- ring reaches the cursor exactly when the ping ends. Returns nil once the ping is over.
function Ping.Radii(elapsed, rings, size)
    if elapsed < 0 or elapsed >= Ping.DURATION then return nil end
    local travel = Ping.DURATION * Ping.TRAVEL_FRACTION
    local stagger = rings > 1 and (Ping.DURATION - travel) / (rings - 1) or 0
    local radii = {}
    for i = 1, rings do
        local age = elapsed - (i - 1) * stagger
        radii[i] = (age >= 0 and age < travel) and size * (1 - age / travel) or false
    end
    return radii
end

-- "/findmycursor" and its arguments. Returns { action = "ping" | "rings" | "size" | "options" | "setup" | "help" | "status", value = n }.
function Ping.ParseCommand(msg)
    local word, rest = tostring(msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "" or word == "ping" then return { action = "ping" } end
    if word == "options" or word == "config" then return { action = "options" } end
    if word == "setup" or word == "hotkey" or word == "key" then return { action = "setup" } end
    if word == "rings" or word == "size" then
        local number = tonumber(rest)
        if not number then return { action = "status", setting = word } end
        return { action = word, value = number }
    end
    return { action = "help" }
end
