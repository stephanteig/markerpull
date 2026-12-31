-- Testharness for installerne (MarkerPull_Setup_Lua.lua og MarkerPull_Setup_Python.lua). Kjøres med Resolves fuscript (LuaJIT) eller luajit.
-- Miljø: MP_SETUP (installer), MP_ROOT (disponibel testrot), MP_OUT (utdatamappe),
--        MP_OLD (fil med kjent eldre payload), MP_HOME (falsk hjemmemappe),
--        MP_NAME (filnavnet installereren skal bruke).
MARKERPULL_SETUP_TEST = true
local M = dofile(os.getenv("MP_SETUP"))
local OUT = os.getenv("MP_OUT")
local HOME = os.getenv("MP_HOME")

local failures = 0
local function check(name, cond, msg)
    if cond then
        print("OK " .. name)
    else
        failures = failures + 1
        print("FAIL " .. name .. ": " .. tostring(msg))
    end
end

-- Kopier av fs-funksjonene så de kan feilinjiseres og gjenopprettes
local real = {}
for k, v in pairs(M.fs) do real[k] = v end
local function restore_fs() for k, v in pairs(real) do M.fs[k] = v end end

-- 1. Payload og hash
local f = io.open(OUT .. "/payload", "wb"); f:write(M.PAYLOAD); f:close()
check("hash_matches", M.hash(M.PAYLOAD) == M.PAYLOAD_HASH, M.hash(M.PAYLOAD))
print("LUAHASH " .. M.PAYLOAD_HASH)

-- 2. Stivalidering
local env = function(k) if k == "HOME" then return HOME end return nil end
local expected = M.expected_dir(env)
check("expected_dir", expected == HOME .. "/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility", expected)
check("no_home", M.expected_dir(function() return nil end) == nil)
local d, e = M.resolve_install_dir(nil, expected)
check("map_failed", d == nil and e:find("Scripts:Utility"), e)
d, e = M.resolve_install_dir("/tmp/annen/Utility", expected)
check("map_mismatch", d == nil, e)
d, e = M.resolve_install_dir(expected .. ";/x", expected)
check("map_multi", d == nil, e)
d, e = M.resolve_install_dir(expected .. "/", expected)
check("map_trailing_slash_ok", d == expected, e)
check("backup_dir", M.backup_dir_for(expected) == HOME .. "/Library/Application Support/Blackmagic Design/DaVinci Resolve/MarkerPull Backups", M.backup_dir_for(expected))
check("backup_dir_invalid", M.backup_dir_for("/a/b/c/Utility") == nil)

check("script_name", M.SCRIPT_NAME == os.getenv("MP_NAME"), M.SCRIPT_NAME)
local dest = expected .. "/" .. os.getenv("MP_NAME")
local other = expected .. "/" .. M.OTHER_SCRIPT_NAME
local bdir = M.backup_dir_for(expected)

-- 3. Fersk installasjon (mappe opprettes)
local r = M.install(expected)
check("fresh_install", r.status == "installed" and M.fs.read(dest) == M.PAYLOAD, r.message)

-- 4. Ny kjøring er uendret
r = M.install(expected)
check("rerun_unchanged", r.status == "unchanged", r.status)

-- 5. Oppgradering fra kjent eldre payload med backup
local old = M.fs.read(os.getenv("MP_OLD"))
check("old_is_known", M.classify(old) == "known", M.hash(old or ""))
M.fs.write(dest, old)
r = M.install(expected)
check("upgrade", r.status == "upgraded" and M.fs.read(dest) == M.PAYLOAD, r.message)
check("backup_identical", r.backup and M.fs.read(r.backup) == old, r.backup)
check("backup_outside_scripts", r.backup and r.backup:sub(1, #bdir) == bdir and not r.backup:find("/Fusion/Scripts/"), r.backup)
check("no_staging_left", not M.fs.exists(dest .. ".markerpull-staging"))

-- 6. Ukjent/endret fil avvises
local foreign = old .. "\n# lokal endring\n"
M.fs.write(dest, foreign)
r = M.install(expected)
check("unknown_refused", r.status == "refused" and M.fs.read(dest) == foreign, r.status)
local ok, msg = M.uninstall(expected)
check("uninstall_unknown_refused", not ok and M.fs.read(dest) == foreign, msg)

-- 7. Skrivefeil ved staging lar forrige installasjon stå
M.fs.write(dest, old)
M.fs.write = function(path, data)
    if path:find("staging") then return false, "simulert diskfeil" end
    return real.write(path, data)
end
r = M.install(expected)
restore_fs()
check("stage_failure_keeps_old", r.status == "failed" and M.fs.read(dest) == old, r.message)
check("stage_failure_no_staging", not M.fs.exists(dest .. ".markerpull-staging"))

-- 8. Avkortet staging oppdages
M.fs.write = function(path, data)
    if path:find("staging") then return real.write(path, data:sub(1, 100)) end
    return real.write(path, data)
end
r = M.install(expected)
restore_fs()
check("stage_truncated_detected", r.status == "failed" and M.fs.read(dest) == old, r.message)

-- 9. Rename-feil lar forrige installasjon stå
M.fs.rename = function() return nil, "simulert rename-feil" end
r = M.install(expected)
restore_fs()
check("rename_failure_keeps_old", r.status == "failed" and M.fs.read(dest) == old, r.message)

-- 10. Backup-feil stopper før endring
M.fs.write = function(path, data)
    if path:find("%.bak$") then return false, "simulert backupfeil" end
    return real.write(path, data)
end
r = M.install(expected)
restore_fs()
check("backup_failure_keeps_old", r.status == "failed" and M.fs.read(dest) == old, r.message)

-- 10b. Filmodus: set_mode virker på ekte fs, og feil gir advarsel uten å stoppe installasjonen
M.fs.write(dest, old)
M.fs.set_mode = function() return false end
r = M.install(expected)
restore_fs()
check("mode_failure_warns", r.status == "upgraded" and M.fs.read(dest) == M.PAYLOAD
    and r.mode_warning ~= nil and r.mode_warning:find("644", 1, true) ~= nil, r.mode_warning)
print("MODEFAILBACKUP " .. tostring(r.backup))
M.fs.write(dest, old)
r = M.install(expected)
check("mode_ok_no_warning", r.status == "upgraded" and r.mode_warning == nil, r.mode_warning)
M.fs.write(dest, old) -- utgangstilstand for scenario 11

-- 11. Avinstallasjon av kjent payload, backups beholdes
r = M.install(expected)
check("reinstall", r.status == "upgraded", r.message)
ok, msg = M.uninstall(expected)
check("uninstall_current", ok and not M.fs.exists(dest), msg)
check("backups_kept", r.backup and M.fs.exists(r.backup), r.backup)
ok, msg = M.uninstall(expected)
check("uninstall_absent", not ok, msg)

-- 12. Symlenke: målfil er lenke til kjent payload utenfor; lenken erstattes, målet urørt
local linkdir = os.getenv("MP_LINKDIR")
if linkdir and linkdir ~= "" then
    r = M.install(linkdir)
    check("symlink_upgrade", r.status == "upgraded", r.message)
end

-- 13. Den andre versjonen ligger der fra før: den nevnes, men røres aldri
local function has(text, part) return text:find(part, 1, true) ~= nil end
r = M.install(expected)
check("text_alone", not has(M.describe(r, expected), M.OTHER_VARIANT .. "-versjonen er også"), M.describe(r, expected))
M.fs.write(other, "den andre versjonen")
M.fs.write(dest, old)
r = M.install(expected)
local text = M.describe(r, expected)
check("other_kept_on_upgrade", r.status == "upgraded" and M.fs.read(other) == "den andre versjonen", r.status)
check("text_upgrade", has(text, M.VARIANT .. ") er oppgradert til " .. M.VERSION) and has(text, r.backup)
    and has(text, "Workspace > Scripts > " .. M.MENU_NAME .. " (") and has(text, M.OTHER_VARIANT .. "-versjonen er også"), text)
check("backup_name", has(r.backup, "/" .. M.SCRIPT_NAME .. "."), r.backup)
M.fs.write(dest, foreign)
text = M.describe(M.install(expected), expected)
check("text_refused", has(text, "Ingenting er endret") and has(text, dest) and not has(text, "Åpne:"), text)
M.fs.write(dest, M.PAYLOAD)
ok, msg = M.uninstall(expected)
check("other_kept_on_uninstall", ok and M.fs.read(other) == "den andre versjonen", msg)

-- 14. Hele installereren slik Fusion-konsollen kjører den, med falskt vindu og falsk hjemmemappe
local function run_dialog(mapped, clicks)
    local real_getenv, real_bmd = os.getenv, bmd
    local seen = { exits = 0 }
    os.getenv = env
    local global_bmd = _G.bmd
    _G.MARKERPULL_SETUP_TEST = nil
    local widgets, on = {}, setmetatable({}, { __index = function(t, k) t[k] = {}; return t[k] end })
    local ui = {}
    for _, kind in ipairs({ "Button", "Label", "VGroup", "HGroup" }) do
        ui[kind] = function(_, props) if props.ID then widgets[props.ID] = props end; return props end
    end
    local disp = {}
    function disp.AddWindow(_, props)
        seen.title = props.WindowTitle
        return { On = on, GetItems = function() return widgets end, Show = function() end, Hide = function() end }
    end
    function disp.ExitLoop() seen.exits = seen.exits + 1 end
    function disp.RunLoop()
        seen.first = widgets.Msg.Text
        for _, id in ipairs(clicks) do on[id].Clicked({}) end
        seen.last = widgets.Msg.Text
        seen.uninstall = widgets.UninstallBtn ~= nil
    end
    -- dofile kjører i _G, mens fuscript gir denne filen et eget miljø
    _G.fu = { UIManager = ui, MapPath = function(_, p) assert(p == "Scripts:Utility"); return mapped end }
    _G.bmd = { UIDispatcher = function() return disp end, direxists = real_bmd and real_bmd.direxists,
        createdir = real_bmd and real_bmd.createdir }
    local okr, err = pcall(dofile, real_getenv("MP_SETUP"))
    os.getenv, _G.bmd, _G.fu = real_getenv, global_bmd, nil
    check("dialog_runs", okr, err)
    return seen
end
local seen = run_dialog(expected .. "/", { "OkBtn" })
check("dialog_install", M.fs.read(dest) == M.PAYLOAD and has(seen.first or "", "(" .. M.VARIANT .. ") er kopiert")
    and has(seen.title or "", M.VARIANT) and seen.exits == 1, seen.first)
seen = run_dialog(expected, { "UninstallBtn" })
check("dialog_uninstall_asks_first", M.fs.exists(dest) and has(seen.last or "", "Fjerne " .. M.SCRIPT_NAME), seen.last)
seen = run_dialog(expected, { "UninstallBtn", "UninstallBtn" })
check("dialog_uninstall", not M.fs.exists(dest) and M.fs.exists(other), seen.last)
seen = run_dialog("/et/annet/sted", {})
check("dialog_wrong_dir", not M.fs.exists(dest) and not seen.uninstall and has(seen.first or "", "Ingenting er endret"), seen.first)
M.fs.remove(other)

print("FAILURES " .. failures)
