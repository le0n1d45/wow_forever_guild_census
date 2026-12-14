-- FindMyCursor tests. Ping is pure Lua; the wiring in FindMyCursor.lua and Options.lua is loaded
-- against a small permissive fake client, so these prove the logic and that the files load and
-- draw without erroring, not that the real client agrees.
return function()
    local function loadFiles(ns, files)
        for _, file in ipairs(files) do loadAddonFile(ns, file, "FindMyCursor") end
        return ns
    end
    local Ping = loadFiles({}, { "Ping.lua" }).Ping

    describe("FindMyCursor Ping.Clamp*", function()
        it("keeps ring count and size inside their limits and falls back to defaults", function()
            assertEqual(Ping.ClampRings(0), Ping.MIN_RINGS)
            assertEqual(Ping.ClampRings(99), Ping.MAX_RINGS)
            assertEqual(Ping.ClampRings("5"), 5)
            assertEqual(Ping.ClampRings(nil), Ping.DEFAULT_RINGS)
            assertEqual(Ping.ClampRings("x"), Ping.DEFAULT_RINGS)
            assertEqual(Ping.ClampSize(1), Ping.MIN_SIZE)
            assertEqual(Ping.ClampSize(5000), Ping.MAX_SIZE)
            assertEqual(Ping.ClampSize(nil), Ping.DEFAULT_SIZE)
        end)
    end)

    describe("FindMyCursor Ping.Radii", function()
        it("starts with only the outermost ring, at full size", function()
            assertEqual(Ping.Radii(0, 4, 100), { 100, false, false, false })
        end)

        it("launches the rings one after another and shrinks each to nothing", function()
            -- 4 rings, 1 s, each ring travels for 0.5 s: launched every 1/6 s.
            local radii = Ping.Radii(0.25, 4, 100)
            assertEqual(radii[1], 50) -- launched at 0, halfway to the cursor
            assert(math.abs(radii[2] - 100 * (1 - (0.25 - 1 / 6) / 0.5)) < 1e-9)
            assert(radii[1] < radii[2]) -- the older ring is the smaller one
            assertEqual(radii[3], false) -- not launched yet: it starts at 1/3 s
            assertEqual(radii[4], false)
        end)

        it("has every ring gone just before the end, and the last one launches at the halfway point", function()
            local late = Ping.Radii(0.999, 4, 100)
            assertEqual(late[1], false)
            assertEqual(late[2], false)
            assertEqual(late[3], false)
            assert(late[4] and late[4] < 1)
            assertEqual(Ping.Radii(0.5, 4, 100)[4], 100)
        end)

        it("is over after one second, and before the key press", function()
            assertEqual(Ping.Radii(1, 4, 100), nil)
            assertEqual(Ping.Radii(5, 4, 100), nil)
            assertEqual(Ping.Radii(-0.1, 4, 100), nil)
        end)

        it("works with a single ring", function()
            assertEqual(Ping.Radii(0, 1, 50), { 50 })
            assertEqual(Ping.Radii(0.25, 1, 50), { 25 })
            assertEqual(Ping.Radii(0.6, 1, 50), { false })
        end)
    end)

    describe("FindMyCursor Ping.ParseCommand", function()
        it("pings with no argument or 'ping'", function()
            assertEqual(Ping.ParseCommand("").action, "ping")
            assertEqual(Ping.ParseCommand(nil).action, "ping")
            assertEqual(Ping.ParseCommand("  PING ").action, "ping")
        end)

        it("reads rings and size, with or without a number", function()
            assertEqual(Ping.ParseCommand("rings 6"), { action = "rings", value = 6 })
            assertEqual(Ping.ParseCommand("size 150"), { action = "size", value = 150 })
            assertEqual(Ping.ParseCommand("rings"), { action = "status", setting = "rings" })
            assertEqual(Ping.ParseCommand("size big"), { action = "status", setting = "size" })
        end)

        it("knows options and shows help for anything else", function()
            assertEqual(Ping.ParseCommand("options").action, "options")
            assertEqual(Ping.ParseCommand("config").action, "options")
            assertEqual(Ping.ParseCommand("nonsense").action, "help")
        end)
    end)

    describe("FindMyCursor.lua (against a permissive fake client)", function()
        local realPrint = print
        local printed, frames, lines
        local function test(name, fn)
            it(name, function()
                local ok, err = pcall(fn)
                print = realPrint
                if not ok then error(err, 0) end
            end)
        end
        local function fakeWidget()
            local w = { scripts = {}, shown = true }
            return setmetatable(w, { __index = function(t, k)
                if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
                if k == "Show" then return function(self) self.shown = true end end
                if k == "Hide" then return function(self) self.shown = false end end
                if k == "IsShown" then return function(self) return self.shown end end
                if k == "GetEffectiveScale" then return function() return 2 end end
                if k == "SetStartPoint" then return function(self, _, _, x, y) self.startX, self.startY = x, y end end
                if k == "SetEndPoint" then return function(self, _, _, x, y) self.endX, self.endY = x, y end end
                if k == "SetValue" then return function(self, v) self.value = v end end
                if k == "CreateLine" then return function() local l = t.makeLine(); return l end end
                return function() return t end
            end })
        end
        local function install()
            printed, frames, lines = {}, {}, {}
            print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
            local function newWidget()
                local f = fakeWidget()
                f.makeLine = function() local l = newWidget(); lines[#lines + 1] = l; return l end
                return f
            end
            CreateFrame = function(_, name)
                local f = newWidget()
                frames[#frames + 1] = f
                if name then _G[name] = f end
                return f
            end
            UIParent = newWidget()
            GetCursorPosition = function() return 400, 200 end -- screen pixels; scale 2 makes it (200, 100)
            SlashCmdList = {}
            Settings, InterfaceOptions_AddCategory = nil, nil
            FindMyCursorDB = nil
            FindMyCursor_Ping = nil
            local ns = loadFiles({}, { "Ping.lua", "Options.lua", "FindMyCursor.lua" })
            return ns
        end
        local function loaded()
            local ns = install()
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "ADDON_LOADED", "FindMyCursor")
            return ns
        end
        local function shownLines()
            local n = 0
            for _, l in ipairs(lines) do if l.shown and l.startX then n = n + 1 end end
            return n
        end

        test("registers the slash commands, the key binding and its strings", function()
            install()
            assert(SlashCmdList["FINDMYCURSOR"])
            assertEqual(SLASH_FINDMYCURSOR1, "/findmycursor")
            assertEqual(SLASH_FINDMYCURSOR2, "/fmc")
            assertEqual(_G["BINDING_NAME_FINDMYCURSOR_PING"], "Ping the mouse cursor")
            assertEqual(type(FindMyCursor_Ping), "function")
        end)

        test("saves default settings on load", function()
            loaded()
            assertEqual(FindMyCursorDB, { rings = 4, size = 120 })
        end)

        test("keeps settings the player already saved", function()
            install()
            FindMyCursorDB = { rings = 6, size = 80 }
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "ADDON_LOADED", "FindMyCursor")
            assertEqual(FindMyCursorDB, { rings = 6, size = 80 })
        end)

        test("ignores other addons loading", function()
            install()
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "ADDON_LOADED", "SomethingElse")
            assertEqual(FindMyCursorDB, nil)
        end)

        test("the key shows the rings and a dot centred on the cursor", function()
            loaded()
            FindMyCursor_Ping()
            assertEqual(FindMyCursorCanvas.shown, true)
            -- the first frame: one full-size ring plus the dot (12 spokes)
            assertEqual(shownLines(), 48 + 12)
            local ring = lines[1]
            assertEqual(ring.startX, 200 + 120) -- cursor x plus the outer radius, angle 0
            assertEqual(ring.startY, 100)
            local spoke = lines[8 * 48 + 1]
            assertEqual(spoke.startX, 200)
            assertEqual(spoke.startY, 100)
        end)

        test("the ping ends one second after the key press", function()
            loaded()
            FindMyCursor_Ping()
            local update = FindMyCursorCanvas.scripts.OnUpdate
            update(FindMyCursorCanvas, 0.5)
            assertEqual(FindMyCursorCanvas.shown, true)
            update(FindMyCursorCanvas, 0.49)
            assertEqual(FindMyCursorCanvas.shown, true)
            update(FindMyCursorCanvas, 0.02)
            assertEqual(FindMyCursorCanvas.shown, false)
            assertEqual(shownLines(), 0)
        end)

        test("pressing the key again restarts the ping", function()
            loaded()
            FindMyCursor_Ping()
            local update = FindMyCursorCanvas.scripts.OnUpdate
            update(FindMyCursorCanvas, 0.9)
            FindMyCursor_Ping()
            update(FindMyCursorCanvas, 0.5)
            assertEqual(FindMyCursorCanvas.shown, true)
        end)

        test("the ring count setting changes how many rings appear", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("rings 8")
            assertEqual(FindMyCursorDB.rings, 8)
            FindMyCursor_Ping()
            FindMyCursorCanvas.scripts.OnUpdate(FindMyCursorCanvas, 0.5) -- 0.5 s: ring 8 launched, ring 1 gone
            local visible = 0
            for ring = 1, 8 do if lines[(ring - 1) * 48 + 1].shown then visible = visible + 1 end end
            assert(visible >= 2 and visible <= 8)
        end)

        test("out-of-range settings are clamped and reported", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("rings 50")
            assertEqual(FindMyCursorDB.rings, 8)
            SlashCmdList["FINDMYCURSOR"]("size 1")
            assertEqual(FindMyCursorDB.size, 40)
            assert(printed[#printed]:find("size: 40"))
        end)

        test("/findmycursor with no argument pings; help lists the commands", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("")
            assertEqual(FindMyCursorCanvas.shown, true)
            SlashCmdList["FINDMYCURSOR"]("what")
            assert(printed[#printed]:find("/findmycursor rings"))
        end)

        test("the options page registers and its sliders write the settings", function()
            local ns = loaded()
            assert(ns.Options.panel)
            local rings = ns.Options.panel.controls.rings
            rings.scripts.OnValueChanged(rings, 3)
            assertEqual(FindMyCursorDB.rings, 3)
            local size = ns.Options.panel.controls.size
            size.scripts.OnValueChanged(size, 200)
            assertEqual(FindMyCursorDB.size, 200)
            ns.Options.panel.OnDefault()
            assertEqual(FindMyCursorDB, { rings = 4, size = 120 })
        end)
    end)
end
