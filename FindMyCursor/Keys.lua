local _, ns = ...

-- Turns what a key-capture button hears into the binding names the game's SetBinding wants
-- ("ALT-CTRL-SHIFT-F", "BUTTON3"). Plain Lua, so it can be tested.
local Keys = {}
ns.Keys = Keys

local MODIFIERS = {
    SHIFT = true, LSHIFT = true, RSHIFT = true, CTRL = true, LCTRL = true, RCTRL = true,
    ALT = true, LALT = true, RALT = true, META = true, LMETA = true, RMETA = true,
}

function Keys.IsModifier(key)
    return MODIFIERS[key] == true
end

-- `key` is the name from an OnKeyDown handler; the three flags say which modifiers are held.
-- Returns nil for a modifier on its own (the player is still building the combination).
function Keys.Build(key, alt, ctrl, shift)
    if type(key) ~= "string" or key == "" or MODIFIERS[key] then return nil end
    return (alt and "ALT-" or "") .. (ctrl and "CTRL-" or "") .. (shift and "SHIFT-" or "") .. key
end

-- The extra mouse buttons can be bound; left and right can't (they are how the player clicks).
local MOUSE = { MiddleButton = "BUTTON3", Button3 = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
function Keys.MouseButton(button)
    return MOUSE[button]
end
