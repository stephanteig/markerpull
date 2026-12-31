-- Kontrollerer oppstartskoden i MarkerPull.lua med en falsk vert. Navnene (fusion, bmd, resolve)
-- finnes bare i scriptets eget miljø, ikke i _G, slik Resolve kjører Lua-script.
local source = arg[1]
local real_G = _G

local function run(opt)
    local log = { windows = {}, data = {}, printed = {} }
    log.data["MarkerPull.DialogOpen"] = opt.locked
    local ui = setmetatable({}, { __index = function(_, kind)
        return function(_, props, children)
            local w = { kind = kind, props = props, children = children, ColumnWidth = {} }
            function w.NewItem() return { Text = {}, TextColor = {}, ToolTip = {}, CheckState = {}, WhatsThis = {}, AddChild = function() end } end
            w.SetHeaderItem, w.Clear, w.AddTopLevelItem = function() end, function() end, function() end
            return w
        end
    end })
    local fus = { UIManager = ui }
    function fus.GetData(_, k) return log.data[k] end
    function fus.SetData(_, k, v) log.data[k] = v end
    local bmd = {}
    function bmd.UIDispatcher()
        local disp, dlg = {}, { On = setmetatable({}, { __index = function(t, k) t[k] = {}; return t[k] end }) }
        function disp.AddWindow(_, props, children)
            if opt.crash and props.ID == "MarkerPullWin" then error("vindu feilet") end
            log.windows[#log.windows + 1] = props.ID
            log.lock_during = log.data["MarkerPull.DialogOpen"]
            local items = {}
            local function collect(n)
                if n.props.ID then items[n.props.ID] = n end
                for _, c in ipairs(n.children or {}) do collect(c) end
            end
            for _, c in ipairs(children) do collect(c) end
            dlg.GetItems = function() return items end
            dlg.Show, dlg.Hide, dlg.RecalcLayout = function() end, function() end, function() end
            disp.id = props.ID
            return dlg
        end
        function disp.ExitLoop() end
        function disp.RunLoop()
            if disp.id == "MsgWin" and opt.answer then dlg.On[opt.answer].Clicked({}) end
        end
        return disp
    end
    local app = { GetVersionString = function() return "21.2.0.6" end, GetProductName = function() return "x" end,
        GetProjectManager = function() return nil end, Fusion = function() return fus end }
    if opt.scriptapp then bmd.scriptapp = function(n) return n == "Resolve" and app or nil end end
    local env = setmetatable({ bmd = bmd, arg = {}, resolve = opt.global and app or nil,
        Resolve = opt.call and function() return app end or function() return nil end,
        print = function(...) log.printed[#log.printed + 1] = table.concat({ ... }, " ") end }, { __index = real_G })
    if not opt.no_host then env.fusion, env.fu = fus, fus end
    local chunk = assert(loadfile(source))
    setfenv(chunk, env)
    chunk()
    log.names = table.concat(log.windows, ",")
    log.text = table.concat(log.printed, "\n")
    return log
end

local function check(name, cond, log)
    if not cond then error(name .. ": vinduer=" .. log.names .. " utskrift=" .. log.text, 2) end
end

for _, way in ipairs({ "global", "call", "scriptapp" }) do
    local l = run({ [way] = true })
    check(way, l.names == "MarkerPullWin" and not l.text:find("feil"), l)
    check(way .. " lås satt", l.lock_during ~= nil, l)
    check(way .. " lås frigjort", l.data["MarkerPull.DialogOpen"] == nil, l)
end
local l = run({ no_host = true, scriptapp = true })
check("uten fusion-navn", l.names == "MarkerPullWin", l)
l = run({})
check("ingen Resolve", l.names == "MsgWin", l)
l = run({ global = true, locked = "123", answer = "CancelBtn" })
check("låst, avbryt", l.names == "MsgWin" and l.data["MarkerPull.DialogOpen"] == "123", l)
l = run({ global = true, locked = "123", answer = "OkBtn" })
check("låst, åpne likevel", l.names == "MsgWin,MarkerPullWin", l)
l = run({ global = true, crash = true })
check("krasj gir melding", l.names == "MsgWin" and l.text:find("vindu feilet") and l.data["MarkerPull.DialogOpen"] == nil, l)
print("OPPSTART OK")
