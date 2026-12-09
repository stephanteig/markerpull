-- Testharness for MarkerPull_Setup.lua. Kjøres med Resolves fuscript (LuaJIT) eller luajit.
-- Miljø: MP_SETUP (installer), MP_ROOT (disponibel testrot), MP_OUT (utdatamappe),
--        MP_OLD (fil med kjent eldre payload), MP_HOME (falsk hjemmemappe).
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
local f = io.open(OUT .. "/payload.py", "wb"); f:write(M.PAYLOAD); f:close()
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

local dest = expected .. "/MarkerPull.py"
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

print("FAILURES " .. failures)
