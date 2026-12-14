-- FindMyCursor tests. Ping is pure Lua; the wiring in FindMyCursor.lua and Options.lua is loaded
-- against a small permissive fake client, so these prove the logic and that the files load and
-- draw without erroring, not that the real client agrees.
return function()
    local function loadFiles(ns, files)
        for _, file in ipairs(files) do loadAddonFile(ns, file, "FindMyCursor-Forever") end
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

    describe("FindMyCursor Ping colours", function()
        it("reads black for a ring with no colour saved or a malformed one", function()
            assertEqual({ Ping.ColorFor(nil, 1) }, { 0, 0, 0 })
            assertEqual({ Ping.ColorFor({}, 3) }, { 0, 0, 0 })
            assertEqual({ Ping.ColorFor({ "red" }, 1) }, { 0, 0, 0 })
        end)

        it("returns each ring's own colour, clamped to 0..1", function()
            local colors = { { r = 1, g = 0.5, b = 0 }, [3] = { r = 2, g = -1, b = "x" } }
            assertEqual({ Ping.ColorFor(colors, 1) }, { 1, 0.5, 0 })
            assertEqual({ Ping.ColorFor(colors, 2) }, { 0, 0, 0 })
            assertEqual({ Ping.ColorFor(colors, 3) }, { 1, 0, 0 })
        end)
    end)

    describe("FindMyCursor Ping.Rainbow", function()
        it("gives one colour per ring, from red to violet", function()
            local colors = Ping.Rainbow(4)
            assertEqual(#colors, 4)
            assertEqual(colors[1], { r = 1, g = 0, b = 0 })
            assertEqual(colors[4], { r = 0.5, g = 0, b = 1 }) -- the violet end
            assertEqual(Ping.Rainbow(1), { { r = 1, g = 0, b = 0 } })
            assertEqual(#Ping.Rainbow(0), 0)
        end)

        it("passes through green and blue, with every channel in range and no two rings alike", function()
            local colors = Ping.Rainbow(8)
            local seen = {}
            for _, c in ipairs(colors) do
                for _, v in ipairs({ c.r, c.g, c.b }) do assert(v >= 0 and v <= 1) end
                local key = string.format("%.3f,%.3f,%.3f", c.r, c.g, c.b)
                assert(not seen[key], "duplicate " .. key)
                seen[key] = true
            end
            assertEqual(Ping.Rainbow(5)[3], { r = 0, g = 1, b = 0.25 }) -- the middle ring is green with a little blue
        end)
    end)

    describe("FindMyCursor Keys", function()
        local Keys = loadFiles({}, { "Keys.lua" }).Keys

        it("builds the binding name with the modifiers in the game's order", function()
            assertEqual(Keys.Build("F", false, false, false), "F")
            assertEqual(Keys.Build("F", true, true, true), "ALT-CTRL-SHIFT-F")
            assertEqual(Keys.Build("5", false, true, false), "CTRL-5")
        end)

        it("ignores a modifier pressed on its own, or no key at all", function()
            assertEqual(Keys.Build("LSHIFT", false, false, true), nil)
            assertEqual(Keys.Build("RCTRL", false, true, false), nil)
            assertEqual(Keys.Build("", false, false, false), nil)
            assertEqual(Keys.Build(nil, false, false, false), nil)
        end)

        it("accepts the extra mouse buttons but not left and right", function()
            assertEqual(Keys.MouseButton("MiddleButton"), "BUTTON3")
            assertEqual(Keys.MouseButton("Button4"), "BUTTON4")
            assertEqual(Keys.MouseButton("Button5"), "BUTTON5")
            assertEqual(Keys.MouseButton("LeftButton"), nil)
            assertEqual(Keys.MouseButton("RightButton"), nil)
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

        it("opens the setup window for setup, hotkey and key", function()
            assertEqual(Ping.ParseCommand("setup").action, "setup")
            assertEqual(Ping.ParseCommand("Hotkey").action, "setup")
            assertEqual(Ping.ParseCommand("key").action, "setup")
        end)

        it("knows options and shows help for anything else", function()
            assertEqual(Ping.ParseCommand("options").action, "options")
            assertEqual(Ping.ParseCommand("config").action, "options")
            assertEqual(Ping.ParseCommand("nonsense").action, "help")
        end)
    end)

    describe("FindMyCursor.lua (against a permissive fake client)", function()
        local realPrint = print
        local printed, frames, lines, bindings, saved, combat, held, loadedNs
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
                if k == "SetColorTexture" then return function(self, r, g, b) self.color = { r, g, b } end end
                if k == "CreateFontString" or k == "CreateTexture" then return function() return t.makeWidget() end end
                if k == "TitleText" then local w = t.makeWidget(); rawset(t, "TitleText", w); return w end
                if k == "SetText" then return function(self, text) self.text = text end end
                if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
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
                f.makeWidget = newWidget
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
            -- The game's key bindings: key name -> action, plus what the fake modifiers say.
            bindings, saved, combat, held = {}, 0, false, {}
            GetBindingKey = function(action)
                local keys = {}
                for key, bound in pairs(bindings) do if bound == action then keys[#keys + 1] = key end end
                table.sort(keys)
                return unpack(keys)
            end
            GetBindingAction = function(key) return bindings[key] or "" end
            SetBinding = function(key, action) bindings[key] = action; return true end
            SaveBindings = function() saved = saved + 1 end
            GetCurrentBindingSet = function() return 1 end
            GetBindingText = function(key) return "<" .. key .. ">" end
            InCombatLockdown = function() return combat end
            IsAltKeyDown = function() return held.alt or false end
            IsControlKeyDown = function() return held.ctrl or false end
            IsShiftKeyDown = function() return held.shift or false end
            ColorPickerFrame = nil
            UISpecialFrames = {}
            FindMyCursorSetup = nil
            SlashCmdList = {}
            Settings, InterfaceOptions_AddCategory = nil, nil
            FindMyCursorDB = nil
            FindMyCursor_Ping = nil
            local ns = loadFiles({}, { "Keys.lua", "Ping.lua", "Options.lua", "FindMyCursor.lua" })
            loadedNs = ns
            return ns
        end
        local function ns_FMC() return loadedNs.FindMyCursor end
        local function loaded()
            local ns = install()
            loadedNs = ns
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "ADDON_LOADED", "FindMyCursor-Forever")
            return ns
        end
        local function controls_capture() return FindMyCursorSetup.content.controls.capture end
        local function enterWorld()
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "PLAYER_ENTERING_WORLD")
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
            assertEqual(SLASH_FINDMYCURSOR3, "/fmcf")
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
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "ADDON_LOADED", "FindMyCursor-Forever")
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

        test("a /findmycursor ping macro works whatever the capitals", function()
            loaded()
            for _, text in ipairs({ "ping", "Ping", "  PING " }) do
                FindMyCursorCanvas:Hide()
                SlashCmdList["FINDMYCURSOR"](text)
                assertEqual(FindMyCursorCanvas.shown, true)
            end
        end)

        test("the first time the addon loads it opens the setup window, once", function()
            loaded()
            enterWorld()
            assertEqual(FindMyCursorSetup.shown, true)
            assertEqual(FindMyCursorDB.setupShown, true)
            assertEqual(#printed, 0)
            assertEqual(FindMyCursorSetup.content.controls.hotkey.text, "Not set")
        end)

        test("later loads print how to bind a key while none is bound, and do not open the window", function()
            install()
            FindMyCursorDB = { rings = 4, size = 120, setupShown = true }
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "ADDON_LOADED", "FindMyCursor-Forever")
            enterWorld()
            assertEqual(FindMyCursorSetup, nil)
            assertEqual(#printed, 1)
            assert(printed[1]:find("no hotkey is bound", 1, true))
            assert(printed[1]:find("/findmycursor setup", 1, true))
            assert(printed[1]:find("Keybindings > AddOns > FindMyCursor-Forever", 1, true))
            assert(printed[1]:find("/findmycursor ping", 1, true))
        end)

        test("later loads stay quiet when a key is bound", function()
            install()
            FindMyCursorDB = { setupShown = true }
            bindings["F"] = "FINDMYCURSOR_PING"
            FindMyCursorEventFrame.scripts.OnEvent(FindMyCursorEventFrame, "ADDON_LOADED", "FindMyCursor-Forever")
            enterWorld()
            assertEqual(#printed, 0)
        end)

        test("/findmycursor setup opens the setup window again", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            assertEqual(FindMyCursorSetup.shown, true)
            FindMyCursorSetup:Hide()
            SlashCmdList["FINDMYCURSOR"]("setup")
            assertEqual(FindMyCursorSetup.shown, true)
        end)

        test("the hotkey button captures a key combination and binds it", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local button = FindMyCursorSetup.content.controls.hotkey
            button.scripts.OnClick(button, "LeftButton")
            assertEqual(button.text, "Press a key...")
            held.ctrl, held.shift = true, true
            controls_capture(button).scripts.OnKeyDown(controls_capture(button), "LSHIFT") -- a modifier alone changes nothing
            assertEqual(next(bindings), nil)
            controls_capture(button).scripts.OnKeyDown(controls_capture(button), "F")
            assertEqual(bindings["CTRL-SHIFT-F"], "FINDMYCURSOR_PING")
            assertEqual(saved, 1)
            assertEqual(button.text, "<CTRL-SHIFT-F>")
            assert(printed[#printed]:find("hotkey set to", 1, true))
        end)

        test("the keyboard is only grabbed while capturing, and always given back", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local controls = FindMyCursorSetup.content.controls
            assertEqual(controls.capture.shown, false)
            controls.hotkey.scripts.OnClick(controls.hotkey, "LeftButton")
            assertEqual(controls.capture.shown, true)
            controls.capture.scripts.OnKeyDown(controls.capture, "F")
            assertEqual(controls.capture.shown, false)
            controls.hotkey.scripts.OnClick(controls.hotkey, "LeftButton")
            controls.capture.scripts.OnKeyDown(controls.capture, "ESCAPE")
            assertEqual(controls.capture.shown, false)
        end)

        test("an error while binding still gives the keyboard back", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local controls = FindMyCursorSetup.content.controls
            SetBinding = function() error("boom") end
            controls.hotkey.scripts.OnClick(controls.hotkey, "LeftButton")
            controls.capture.scripts.OnKeyDown(controls.capture, "F")
            assertEqual(controls.capture.shown, false)
            assert(printed[#printed]:find("couldn't set the hotkey", 1, true))
            assert(printed[#printed]:find("boom", 1, true))
            assertEqual(controls.hotkey.text, "Not set")
        end)

        test("a capture nobody finishes gives up after ten seconds", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local controls = FindMyCursorSetup.content.controls
            controls.hotkey.scripts.OnClick(controls.hotkey, "LeftButton")
            controls.capture.scripts.OnUpdate(controls.capture, 9)
            assertEqual(controls.capture.shown, true)
            controls.capture.scripts.OnUpdate(controls.capture, 1.5)
            assertEqual(controls.capture.shown, false)
            assertEqual(controls.hotkey.text, "Not set")
        end)

        test("binding a new key replaces the old one and says what the new key used to do", function()
            loaded()
            bindings["F"] = "FINDMYCURSOR_PING"
            bindings["G"] = "TOGGLEBACKPACK"
            _G["BINDING_NAME_TOGGLEBACKPACK"] = "Toggle Backpack"
            local ok, replaced = ns_FMC().SetHotkey("G")
            assertEqual(ok, true)
            assertEqual(replaced, "Toggle Backpack")
            assertEqual(bindings["F"], nil)
            assertEqual(bindings["G"], "FINDMYCURSOR_PING")
        end)

        test("Esc and a left click cancel the capture; a middle click binds BUTTON3", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local button = FindMyCursorSetup.content.controls.hotkey
            button.scripts.OnClick(button, "LeftButton")
            controls_capture(button).scripts.OnKeyDown(controls_capture(button), "ESCAPE")
            assertEqual(button.text, "Not set")
            assertEqual(next(bindings), nil)
            button.scripts.OnClick(button, "LeftButton")
            button.scripts.OnClick(button, "RightButton")
            assertEqual(button.text, "Not set")
            button.scripts.OnClick(button, "LeftButton")
            button.scripts.OnClick(button, "MiddleButton")
            assertEqual(bindings["BUTTON3"], "FINDMYCURSOR_PING")
        end)

        test("keys are ignored until the button is clicked, and Clear unbinds", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local controls = FindMyCursorSetup.content.controls
            controls.capture.scripts.OnKeyDown(controls.capture, "F")
            assertEqual(next(bindings), nil)
            bindings["F"] = "FINDMYCURSOR_PING"
            controls.clearHotkey.scripts.OnClick(controls.clearHotkey)
            assertEqual(bindings["F"], nil)
            assertEqual(controls.hotkey.text, "Not set")
        end)

        test("bindings can't be changed in combat", function()
            loaded()
            combat = true
            local ok, why = ns_FMC().SetHotkey("F")
            assertEqual(ok, false)
            assert(why:find("combat", 1, true))
            assertEqual(next(bindings), nil)
            local cleared = ns_FMC().ClearHotkey()
            assertEqual(cleared, false)
        end)

        test("each ring has its own colour, black by default, and a ping draws with them", function()
            loaded()
            assertEqual({ ns_FMC().GetColor(1) }, { 0, 0, 0 })
            ns_FMC().SetColor(1, 1, 0, 0)
            ns_FMC().SetColor(2, 0, 1, 0)
            ns_FMC().SetColor(4, 0, 0, 1)
            assertEqual({ ns_FMC().GetColor(2) }, { 0, 1, 0 })
            FindMyCursor_Ping()
            assertEqual(lines[1].color, { 1, 0, 0 }) -- ring 1's first piece
            assertEqual(lines[48 + 1].color, { 0, 1, 0 })
            assertEqual(lines[2 * 48 + 1].color, { 0, 0, 0 })
            assertEqual(lines[8 * 48 + 1].color, { 0, 0, 1 }) -- the dot takes the last of the 4 rings
            ns_FMC().ResetColors()
            assertEqual({ ns_FMC().GetColor(1) }, { 0, 0, 0 })
        end)

        test("the Rainbow button colours the configured rings, and the swatches follow", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local controls = FindMyCursorSetup.content.controls
            controls.rainbow.scripts.OnClick(controls.rainbow)
            assertEqual({ ns_FMC().GetColor(1) }, { 1, 0, 0 })
            assertEqual({ ns_FMC().GetColor(4) }, { 0.5, 0, 1 })
            assertEqual(#FindMyCursorDB.colors, 4)
            assertEqual(controls.swatches[1].fill.color, { 1, 0, 0 })
            controls.resetColors.scripts.OnClick(controls.resetColors)
            assertEqual({ ns_FMC().GetColor(1) }, { 0, 0, 0 })
            assertEqual(controls.swatches[1].fill.color, { 0, 0, 0 })
        end)

        test("a swatch opens the colour picker and saves what is picked, or puts the old colour back on cancel", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local opened
            ColorPickerFrame = { SetupColorPickerAndShow = function(_, info) opened = info end,
                GetColorRGB = function() return 0.2, 0.4, 0.6 end }
            local swatch = FindMyCursorSetup.content.controls.swatches[2]
            swatch.scripts.OnClick(swatch)
            assertEqual({ opened.r, opened.g, opened.b }, { 0, 0, 0 })
            opened.swatchFunc()
            assertEqual({ ns_FMC().GetColor(2) }, { 0.2, 0.4, 0.6 })
            assertEqual(swatch.fill.color, { 0.2, 0.4, 0.6 })
            swatch.scripts.OnClick(swatch)
            assertEqual({ opened.r, opened.g, opened.b }, { 0.2, 0.4, 0.6 })
            opened.cancelFunc()
            assertEqual({ ns_FMC().GetColor(2) }, { 0.2, 0.4, 0.6 })
        end)

        test("the colour picker also works on older clients that use fields", function()
            local ns = loaded()
            local shown, rgb = 0, nil
            ColorPickerFrame = { Show = function() shown = shown + 1 end, Hide = function() end,
                SetColorRGB = function(_, r, g, b) rgb = { r, g, b } end,
                GetColorRGB = function() return 1, 1, 1 end }
            local got
            ns.Options.PickColor(0.1, 0.2, 0.3, function(r, g, b) got = { r, g, b } end)
            assertEqual(rgb, { 0.1, 0.2, 0.3 })
            assertEqual(shown, 1)
            ColorPickerFrame.func()
            assertEqual(got, { 1, 1, 1 })
            ColorPickerFrame.cancelFunc()
            assertEqual(got, { 0.1, 0.2, 0.3 })
        end)

        test("only as many swatches show as there are rings", function()
            loaded()
            SlashCmdList["FINDMYCURSOR"]("setup")
            local controls = FindMyCursorSetup.content.controls
            for i = 1, 8 do assertEqual(controls.swatches[i].shown, i <= 4) end
            controls.rings.scripts.OnValueChanged(controls.rings, 7)
            for i = 1, 8 do assertEqual(controls.swatches[i].shown, i <= 7) end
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
