-- Kjører scenarier fra tests/test_lua_parity.py mot src/MarkerPull.lua med en streng mock av
-- Resolve og UIManager, og skriver en tekstlogg som sammenlignes med Python-versjonen.
-- Kall: fuscript -l lua scenario_runner.lua MARKERPULL.lua SCENARIER.lua UTFIL
-- Kjøres med MARKERPULL_TEST=1. Ingen kall til den virkelige Resolve.

local M = assert(loadfile(arg[1]))()
local scenarios = assert(loadfile(arg[2]))()
local out = assert(io.open(arg[3], "wb"))

local function esc(s) return (tostring(s):gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("\r", "\\r")) end
local function log(...)
    local t = { ... }
    for i = 1, select("#", ...) do t[i] = esc(t[i]) end
    out:write(table.concat(t, "\t"), "\n")
end

-- ---- Resolve ----
-- Objekter krever kolonkall og feiler på ukjente metoder, slik en skrivefeil ville gjort.

local function object(kind, methods)
    local self = {}
    return setmetatable(self, { __index = function(_, name)
        local fn = methods[name]
        if not fn then error(kind .. " har ingen metode " .. tostring(name)) end
        return function(me, ...)
            if me ~= self then error(kind .. "." .. name .. " må kalles med kolon") end
            return fn(...)
        end
    end })
end

local function copy_markers(m)
    local t = {}
    for f, info in pairs(m) do
        t[f] = {}
        for k, v in pairs(info) do t[f][k] = v end
    end
    return t
end

local current -- {dlg, ui-handlinger} for reentrante klikk
local function add_marker(state, tag, frame, color, name, note, duration, custom)
    log("ADD", tag, state.uid, frame, color, name, note, duration, custom)
    local r = state.add
    if r == "reenter" then current.reenter(); r = "true" end
    if r == "error" then error("bro brutt") end
    if r == "true" or r == "silent" then
        state.markers[frame] = { color = color, name = name, note = note, duration = duration, customData = custom }
    end
    if r == "true" then return true elseif r == "false" then return false elseif r == "one" then return 1 end
    return nil
end

local function marker_methods(state, tag)
    return {
        GetUniqueId = function() return state.uid end,
        GetMarkers = function()
            if state.bad_markers == "error" then error("GetMarkers feilet") end
            if state.bad_markers then return "ikke en tabell" end
            return copy_markers(state.markers)
        end,
        AddMarker = function(...) return add_marker(state, tag, ...) end,
    }
end

local function build_world(sc)
    local w = { mpis = {}, tis = {}, sc = sc }
    for i, s in ipairs(sc.mpis) do
        local m = marker_methods(s, "mpi")
        m.GetClipProperty = function(name)
            if name == "File Path" then return s.path elseif name == "FPS" then return s.fps end
        end
        w.mpis[i] = object("MediaPoolItem", m)
    end
    for i, s in ipairs(sc.tis) do
        local m = marker_methods(s, "ti")
        m.GetMediaPoolItem = function() return s.mpi and w.mpis[s.mpi] or nil end
        m.GetStart = function() return s.start end
        m.GetDuration = function() return s.duration end
        m.GetLeftOffset = function(sub) assert(sub == true, "subframes må etterspørres"); return s.left end
        m.GetSourceStartFrame = function() return s.source_start end
        m.GetSpeed = function() return s.speed ~= nil and { Percentage = s.speed } or nil end
        w.tis[i] = object("TimelineItem", m)
    end
    local timeline = object("Timeline", {
        GetUniqueId = function() return sc.timeline_id end,
        GetName = function() return sc.timeline_name end,
        GetSetting = function(k) if k == "timelineFrameRate" then return sc.timeline_fps end end,
        GetStartFrame = function() return 86400 end,
        GetTrackCount = function(kind) return kind == "audio" and #sc.tracks or 0 end,
        GetItemListInTrack = function(kind, n)
            local t = {}
            for i, k in ipairs(sc.tracks[n]) do t[i] = w.tis[k] end
            return t
        end,
        AddMarker = function() log("FORBUDT", "Timeline.AddMarker"); return true end,
    })
    local project = object("Project", {
        GetUniqueId = function() return sc.project_id end,
        GetName = function() return sc.project_name end,
        GetSetting = function(k) if k == "timelineFrameRate" then return sc.project_fps end end,
        GetCurrentTimeline = function() if sc.has_timeline then return timeline end end,
    })
    local pm = object("ProjectManager", { GetCurrentProject = function() if sc.has_project then return project end end })
    w.resolve = object("Resolve", {
        GetProductName = function() return "Mock" end,
        GetVersionString = function() return sc.version end,
        GetProjectManager = function() return pm end,
    })
    return w
end

-- ---- UIManager ----
-- Bare egenskaper og metoder MarkerPull skal bruke er tillatt.

local function strict(kind, props, methods)
    local self, store = {}, props
    return setmetatable(self, {
        __index = function(_, k)
            if methods[k] then
                return function(me, ...)
                    if me ~= self then error(kind .. ":" .. k .. " må kalles med kolon") end
                    return methods[k](...)
                end
            end
            if store[k] == nil then error(kind .. " har ikke egenskapen " .. tostring(k)) end
            return store[k]
        end,
        __newindex = function(_, k, v)
            if store[k] == nil then error(kind .. " har ikke egenskapen " .. tostring(k)) end
            if type(store[k]) ~= type(v) then error(kind .. "." .. k .. " fikk " .. type(v)) end
            store[k] = v
        end,
    })
end

local raw = setmetatable({}, { __mode = "k" })
local function new_item()
    local p = { Text = {}, TextColor = {}, ToolTip = {}, CheckState = {}, Hidden = false, Expanded = false,
        FirstColumnSpanned = false, WhatsThis = {} }
    local children = {}
    local it = strict("TreeItem", p, { AddChild = function(c) children[#children + 1] = c end })
    raw[it] = { p = p, children = children }
    return it
end

local PROPS = {
    Label = { "ID", "Text", "Weight", "StyleSheet", "Alignment", "WordWrap", "MinimumSize" },
    Button = { "ID", "Text", "Weight", "StyleSheet", "ToolTip", "MinimumSize", "MaximumSize" },
    CheckBox = { "ID", "Text", "Weight" },
    TextEdit = { "ID", "Text", "Weight", "ReadOnly", "Hidden", "MinimumSize", "MaximumSize", "StyleSheet" },
    Tree = { "ID", "Weight", "RootIsDecorated", "UniformRowHeights", "SortingEnabled", "StyleSheet",
        "MinimumSize", "Events" },
    HGroup = { "ID", "Weight", "Spacing" },
    VGroup = { "ID", "Weight", "Spacing" },
}

local function describe(kind, props, children)
    local keys = {}
    for k in pairs(props) do keys[#keys + 1] = k end
    table.sort(keys)
    local function txt(v)
        if type(v) ~= "table" then return tostring(v) end
        local ks, t = {}, {}
        for k in pairs(v) do ks[#ks + 1] = k end
        table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(ks) do t[#t + 1] = (type(k) == "number" and "" or k .. "=") .. tostring(v[k]) end
        return "{" .. table.concat(t, ",") .. "}"
    end
    local t = {}
    for _, k in ipairs(keys) do t[#t + 1] = k .. "=" .. (k == "WindowTitle" and "MarkerPull" or txt(props[k])) end
    local c = {}
    for _, child in ipairs(children or {}) do
        if raw[child].id ~= "ColorRow" then c[#c + 1] = raw[child].layout end -- finnes bare i Lua
    end
    return kind .. "(" .. table.concat(t, ";") .. ")[" .. table.concat(c, "") .. "]"
end

local function make_ui()
    local ui = {}
    for kind, allowed in pairs(PROPS) do
        local ok = {}
        for _, k in ipairs(allowed) do ok[k] = true end
        ui[kind] = function(me, props, children)
            assert(me == ui, "ui:" .. kind .. " må kalles med kolon")
            for k in pairs(props) do assert(ok[k], kind .. " fikk ukjent egenskap " .. tostring(k)) end
            local rows = {}
            local p = { Text = props.Text or "", PlainText = props.Text or "", Enabled = true, Checked = false,
                Hidden = props.Hidden or false, ColumnCount = 0, ColumnWidth = {}, StyleSheet = props.StyleSheet or "",
                Geometry = { 0, 55, 593, 405 } }
            local methods = {}
            if kind == "Tree" then
                methods.NewItem = new_item
                methods.SetHeaderItem = function(h) rows.header = h end
                methods.Clear = function() for i = #rows, 1, -1 do rows[i] = nil end end
                methods.AddTopLevelItem = function(it) rows[#rows + 1] = it end
                methods.MapToGlobal = function() return { 493, 214 } end
                methods.VisualItemRect = function(it) assert(raw[it]); return { 0, 20, 100, 20 } end
                methods.InsertTopLevelItem = function(i, it)
                    if current.sc.no_insert then error("InsertTopLevelItem finnes ikke") end
                    assert(i >= 0 and i <= #rows)
                    table.insert(rows, i + 1, it)
                end
            end
            local widget = strict(kind, p, methods)
            raw[widget] = { id = props.ID, p = p, rows = rows, children = children,
                layout = describe(kind, props, children) }
            return widget
        end
    end
    return ui
end

local function run(sc)
    log("SCENARIO", sc.name)
    current = { sc = sc }
    local world = build_world(sc)
    local items, On = {}, setmetatable({}, { __index = function(t, k) t[k] = {}; return t[k] end })
    local function collect(node)
        local r = raw[node]
        if r.id then items[r.id] = node end
        for _, c in ipairs(r.children or {}) do collect(c) end
    end
    local function P(id) return raw[items[id]].p end
    local function click(id) On[id].Clicked({}) end
    local function click_file(i)
        local row = raw[items.FileList].rows[i]
        if not row then return end
        local cs = raw[row].p.CheckState
        cs[0] = cs[0] == "Checked" and "Unchecked" or "Checked" -- Qt endrer avkrysningen før hendelsen
        On.FileList.ItemClicked({ item = row })
    end

    local function color(c)
        for tone, v in pairs(M.TONE_RGBA) do if v == c then return tone end end
        return "-"
    end
    -- Fargekolonnen finnes bare i Lua og logges for seg, så resten kan sammenlignes med Python.
    local ALL, WITHOUT_COLOR = { 0, 1, 2, 3 }, { 0, 2, 3, 4 }
    local function cells(it, cols)
        local p, t = raw[it].p, {}
        cols = cols or ALL
        for _, c in ipairs(cols) do t[#t + 1] = p.Text[c] or "" end
        for _, c in ipairs(cols) do t[#t + 1] = color(p.TextColor[c]) end
        for _, c in ipairs(cols) do t[#t + 1] = p.ToolTip[c] or "" end
        t[#t + 1] = p.CheckState[0] or "-"
        return unpack(t)
    end
    local function snapshot(what)
        log("STATE", what)
        for _, id in ipairs({ "ContextLabel", "EnvLabel", "FilesCount", "SelectAllBtn", "PreviewCount",
            "StatusText", "ImportBtn", "DetailsBtn" }) do
            log(id, P(id).Text, P(id).Enabled)
        end
        for _, id in ipairs({ "RefreshBtn", "InstancesChk" }) do log(id, P(id).Enabled) end
        local active = {}
        for _, c in ipairs(M.MARKER_COLORS) do
            if P("All" .. c[1]).StyleSheet:find("solid #ffffff", 1, true) then active[#active + 1] = c[1] end
        end
        log("LUA", "common", table.concat(active, ","))
        log("Details", P("DetailsText").Hidden, P("DetailsText").PlainText)
        for _, row in ipairs(raw[items.FileList].rows) do log("FILE", cells(row)) end
        for _, g in ipairs(raw[items.PreviewList].rows) do
            if not raw[g].p.Hidden then
                log("GROUP", raw[g].p.Expanded, cells(g, WITHOUT_COLOR))
                for _, c in ipairs(raw[g].children) do
                    log("ROW", raw[c].p.FirstColumnSpanned, cells(c, WITHOUT_COLOR))
                    local p, name = raw[c].p, "-"
                    for n, v in pairs(M.COLOR_RGBA) do if v == p.TextColor[1] then name = n end end
                    log("LUA", "color", p.Text[1] == "■" and name or "", p.ToolTip[1] or "")
                end
            end
        end
    end

    current.reenter = function()
        click("ImportBtn"); click("RefreshBtn"); click_file(1)
    end

    local dlg = { On = On, Geometry = { 100, 100, 1000, 640 } }
    -- Raden i forhåndsvisningen, talt over synlige markørrader.
    local function click_row(n, column)
        for _, g in ipairs(raw[items.PreviewList].rows) do
            if not raw[g].p.Hidden then
                for _, c in ipairs(raw[g].children) do
                    n = n - 1
                    if n == 0 then On.PreviewList.ItemClicked({ item = c, column = column or 1 }); return end
                end
            end
        end
    end
    local picker_open = false
    function dlg.GetItems(me) assert(me == dlg); return items end
    function dlg.Show(me) assert(me == dlg) end
    function dlg.Hide(me) assert(me == dlg) end
    function dlg.RecalcLayout(me) assert(me == dlg) end
    local disp = {}
    function disp.ExitLoop(me) assert(me == disp) end
    function disp.AddWindow(me, props, children)
        assert(me == disp)
        if props.ID == "ColorWin" then
            local pop = { On = On }
            for _, c in ipairs(children) do collect(c) end
            function pop.GetItems(p) assert(p == pop); return items end
            function pop.Move(p, at) assert(p == pop); log("LUA", "move", at[1], at[2]) end
            function pop.Show(p) assert(p == pop); picker_open = true end
            function pop.Hide(p) assert(p == pop); picker_open = false end
            return pop
        end
        for _, c in ipairs(children) do collect(c) end
        if sc.layout then log("LAYOUT", describe("Window", props, children)) end
        return dlg
    end
    function disp.RunLoop(me)
        assert(me == disp)
        snapshot("open")
        for _, a in ipairs(sc.actions) do
            if a.op == "click" then click(a.id)
            elseif a.op == "file" then click_file(a.index)
            elseif a.op == "instances" then P("InstancesChk").Checked = not P("InstancesChk").Checked; click("InstancesChk")
            elseif a.op == "row" then
                click_row(a.index, a.column)
                log("LUA", "picker", picker_open)
                if picker_open and a.color then click("One" .. a.color) end
            elseif a.op == "set" then sc[a.key] = a.value
            elseif a.op == "mpi" then sc.mpis[a.index][a.key] = a.value
            elseif a.op == "ti" then sc.tis[a.index][a.key] = a.value
            elseif a.op == "drop" then table.remove(sc.tracks[1])
            elseif a.op == "append" then
                local f = assert(io.open(a.path, "ab")); f:write("endret"); f:close()
            else error("ukjent handling " .. tostring(a.op)) end
            snapshot(a.op .. " " .. tostring(a.id or a.index or a.key or ""))
        end
    end

    M.VERIFIED_PROFILES = { ["99.1"] = sc.profile }
    local ok, err = pcall(M.run_ui, world.resolve, { UIManager = make_ui() }, { UIDispatcher = function() return disp end })
    if not ok then log("CRASH", err) end
    for _, kind in ipairs({ "mpis", "tis" }) do
        for _, s in ipairs(sc[kind]) do
            local frames = {}
            for f in pairs(s.markers) do frames[#frames + 1] = f end
            table.sort(frames)
            for _, f in ipairs(frames) do log("MARKER", kind, s.uid or "", f, s.markers[f].name, s.markers[f].customData) end
        end
    end
end

for _, sc in ipairs(scenarios) do run(sc) end
out:close()
print("FERDIG " .. #scenarios)
