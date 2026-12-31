-- %%SETUP_NAME%%  (generert av scripts/build_setup.py; ikke rediger manuelt)
-- Selvstendig installer for MarkerPull %%VERSION%%, %%VARIANT%%-versjonen
--
-- BRUK:
--   1. Åpne DaVinci Resolve og gå til Fusion-siden
--   2. Åpne scripting-konsollen (Workspace > Console)
--   3. Dra denne filen inn i konsollvinduet
--
-- Installereren kopierer én kjent payload til brukerens Utility-mappe, tar
-- byteidentisk backup av en kjent eldre versjon utenfor Scripts-mappene, og
-- nekter å overskrive ukjente eller lokalt endrede filer. Lua- og Python-versjonen
-- har hver sin installer og hver sin fil, og påvirker ikke hverandre. Installereren
-- installerer ingen pakker. Om scriptet faktisk laster bekreftes først når det
-- åpnes fra Workspace > Scripts > Utility.

local M = {}
M.SCRIPT_NAME = "%%SCRIPT_NAME%%"
M.VARIANT = "%%VARIANT%%"
M.MENU_NAME = "%%MENU_NAME%%"
M.OTHER_SCRIPT_NAME = "%%OTHER_SCRIPT_NAME%%"
M.OTHER_VARIANT = "%%OTHER_VARIANT%%"
M.OTHER_MENU_NAME = "%%OTHER_MENU_NAME%%"
M.RUNTIME_TEXT = "%%RUNTIME_TEXT%%"
M.VERSION = "%%VERSION%%"
M.PAYLOAD_HASH = "%%PAYLOAD_HASH%%"
M.BACKUP_DIR_NAME = "MarkerPull Backups"
M.KNOWN_HASHES = {
%%KNOWN_HASHES%%
}

M.PAYLOAD = %%PAYLOAD%%

-- ---- Plattform ----

local function detect_os()
    if jit and jit.os then return jit.os end
    if package.config:sub(1, 1) == "\\" then return "Windows" end
    return "OSX"
end
M.OS = detect_os()
M.is_windows = (M.OS == "Windows")
M.SEP = M.is_windows and "\\" or "/"

-- ---- Hash (må være identisk med payload_hash i build_setup.py) ----

function M.hash(s)
    local h1, h2 = 0, 0
    local m1, m2 = 2147483629, 2147483587
    local byte = string.byte
    for i = 1, #s do
        local b = byte(s, i)
        h1 = (h1 * 31 + b) % m1
        h2 = (h2 * 131 + b) % m2
    end
    return string.format("%08x%08x", h1, h2)
end

-- ---- Filsystem (kan byttes ut i tester) ----

M.fs = {}

function M.fs.read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    return data
end

function M.fs.write(path, data)
    local f, err = io.open(path, "wb")
    if not f then return false, err end
    local ok, werr = f:write(data)
    local cok, cerr = f:close()
    if not ok then return false, werr end
    if cok == false then return false, cerr end
    return true
end

function M.fs.exists(path)
    local f = io.open(path, "rb")
    if f then f:close(); return true end
    return false
end

function M.fs.dir_exists(path)
    if bmd and bmd.direxists then return bmd.direxists(path) and true or false end
    return M.fs.exists(path .. M.SEP .. ".")
end

function M.fs.create_dir(path)
    if bmd and bmd.createdir then
        bmd.createdir(path)
        return M.fs.dir_exists(path)
    end
    return false
end

-- Sett filmodus 0644 uavhengig av prosessens umask (Resolve/fuscript kan kjøre med
-- umask 0, som ellers gir verdensskrivbare filer i Scripts-menyen). Bruker LuaJIT FFI,
-- ingen shell-kommandoer. Returnerer true ved suksess eller når det ikke er relevant
-- (Windows), false ved feil eller når FFI mangler.
local chmod_fn = nil
function M.fs.set_mode(path)
    if M.is_windows then return true end
    if chmod_fn == nil then
        chmod_fn = false
        local okf, ffi = pcall(require, "ffi")
        if okf and ffi then
            local mode_t = (M.OS == "OSX") and "uint16_t" or "uint32_t"
            pcall(ffi.cdef, "int chmod(const char *path, " .. mode_t .. " mode);")
            local okc, fn = pcall(function() return ffi.C.chmod end)
            if okc and fn then chmod_fn = fn end
        end
    end
    if not chmod_fn then return false end
    local okc, rc = pcall(chmod_fn, path, 420) -- 420 = 0644
    return okc and rc == 0
end

function M.fs.rename(a, b) return os.rename(a, b) end
function M.fs.remove(p) return os.remove(p) end

-- ---- Stier ----

local function strip_trailing(p)
    return (p:gsub("[/\\]+$", ""))
end

function M.normalize(p)
    p = strip_trailing(p)
    if M.is_windows then
        p = p:gsub("/", "\\"):lower()
    end
    return p
end

function M.expected_dir(env)
    env = env or os.getenv
    if M.is_windows then
        local appdata = env("APPDATA")
        if not appdata or appdata == "" then return nil end
        return strip_trailing(appdata) .. "\\Blackmagic Design\\DaVinci Resolve\\Support\\Fusion\\Scripts\\Utility"
    end
    local home = env("HOME")
    if not home or home == "" then return nil end
    home = strip_trailing(home)
    if M.OS == "Linux" then
        return home .. "/.local/share/DaVinciResolve/Fusion/Scripts/Utility"
    end
    return home .. "/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility"
end

-- Løs og valider Utility-mappen. Returnerer (dir, nil) eller (nil, feilmelding).
function M.resolve_install_dir(mapped, expected)
    if not expected then
        return nil, "Fant ikke brukerens hjemmemappe (HOME/APPDATA mangler)."
    end
    if not mapped or mapped == "" then
        return nil, "Fusion kunne ikke slå opp Scripts:Utility.\nForventet mappe:\n" .. expected
    end
    if mapped:find("[%c]") then
        return nil, "Utility-stien inneholder kontrolltegn og avvises."
    end
    if mapped:find(";") then
        return nil, "Scripts:Utility peker på flere mapper:\n" .. mapped
            .. "\n\nInstaller manuelt til:\n" .. expected
    end
    if M.normalize(mapped) ~= M.normalize(expected) then
        return nil, "Scripts:Utility peker ikke på brukerens godkjente plassering.\n\nFusion: "
            .. mapped .. "\nForventet: " .. expected
    end
    return strip_trailing(mapped), nil
end

-- Backup-mappe: tre nivåer over Utility (…/Fusion/Scripts/Utility -> …/MarkerPull Backups).
function M.backup_dir_for(install_dir)
    local parts = {}
    for part in install_dir:gmatch("[^/\\]+") do parts[#parts + 1] = part end
    local n = #parts
    if n < 4 then return nil end
    local tail = (parts[n - 2] .. "/" .. parts[n - 1] .. "/" .. parts[n]):lower()
    if tail ~= "fusion/scripts/utility" then return nil end
    local base = install_dir
    for _ = 1, 3 do base = base:gsub("[/\\][^/\\]+$", "") end
    return base .. M.SEP .. M.BACKUP_DIR_NAME
end

-- ---- Installasjon ----

-- Klassifiser eksisterende fil: "absent" | "current" | "known" | "unknown"
function M.classify(data)
    if data == nil then return "absent", nil end
    local h = M.hash(data)
    if h == M.PAYLOAD_HASH then return "current", h end
    if M.KNOWN_HASHES[h] then return "known", h end
    return "unknown", h
end

local function make_backup(install_dir, data, h)
    local bdir = M.backup_dir_for(install_dir)
    if not bdir then return nil, "Kunne ikke utlede backup-mappe utenfor Scripts." end
    if not M.fs.dir_exists(bdir) and not M.fs.create_dir(bdir) then
        return nil, "Kunne ikke opprette backup-mappe:\n" .. bdir
    end
    local stamp = os.date("%Y%m%d-%H%M%S")
    local base = bdir .. M.SEP .. M.SCRIPT_NAME .. "." .. stamp .. "." .. h
    local path = base .. ".bak"
    local i = 1
    while M.fs.exists(path) do
        i = i + 1
        path = base .. "-" .. i .. ".bak"
    end
    local ok, err = M.fs.write(path, data)
    if not ok then return nil, "Backup kunne ikke skrives:\n" .. path .. "\n" .. tostring(err) end
    if M.fs.read(path) ~= data then
        M.fs.remove(path)
        return nil, "Backup ble ikke byteidentisk:\n" .. path
    end
    local mode_ok = M.fs.set_mode(path)
    return path, nil, mode_ok
end

-- Returnerer resultat-tabell: { status = ..., dest = ..., backup = ..., message = ... }
-- status: installed | upgraded | unchanged | refused | failed
function M.install(install_dir)
    local r = { dest = install_dir .. M.SEP .. M.SCRIPT_NAME }
    if not M.fs.dir_exists(install_dir) and not M.fs.create_dir(install_dir) then
        r.status = "failed"
        r.message = "Kunne ikke opprette Utility-mappen:\n" .. install_dir
        return r
    end
    local existing = M.fs.read(r.dest)
    local kind, h = M.classify(existing)
    r.previous = kind
    if kind == "current" then
        r.status = "unchanged"
        r.message = "Den installerte filen er identisk."
        return r
    end
    if kind == "unknown" then
        r.status = "refused"
        r.message = "Det finnes allerede en " .. M.SCRIPT_NAME .. " som ikke er en kjent, uendret "
            .. "MarkerPull-versjon:\n" .. r.dest .. "\n\nFilen er ikke endret. Flytt den manuelt "
            .. "hvis du vil installere denne versjonen."
        return r
    end
    if kind == "known" then
        local bpath, berr, bmode = make_backup(install_dir, existing, h)
        if not bpath then
            r.status = "failed"
            r.message = berr .. "\n\nForrige installasjon er ikke endret."
            return r
        end
        r.backup = bpath
        if not bmode then
            r.mode_warning = "Kunne ikke sette filrettigheter 644 på backup:\n" .. bpath
        end
    end
    -- Stage og kontroller før erstatning
    local staging = r.dest .. ".markerpull-staging"
    M.fs.remove(staging)
    local ok, err = M.fs.write(staging, M.PAYLOAD)
    if not ok or M.fs.read(staging) ~= M.PAYLOAD then
        M.fs.remove(staging)
        r.status = "failed"
        r.message = "Kunne ikke skrive og kontrollere midlertidig fil:\n" .. staging .. "\n"
            .. tostring(err or "innhold avvek") .. "\n\nForrige installasjon er ikke endret."
        return r
    end
    if not M.fs.set_mode(staging) then
        local w = "Kunne ikke sette filrettigheter 644 på:\n" .. r.dest
            .. "\nKontroller rettighetene manuelt (filen kan være skrivbar for andre brukere)."
        r.mode_warning = r.mode_warning and (r.mode_warning .. "\n" .. w) or w
    end
    local renamed = M.fs.rename(staging, r.dest)
    if not renamed and existing ~= nil and M.is_windows then
        -- Windows erstatter ikke eksisterende fil ved rename. Backup finnes allerede.
        if M.fs.read(r.dest) == existing and M.fs.remove(r.dest) then
            renamed = M.fs.rename(staging, r.dest)
            if not renamed then
                M.fs.write(r.dest, existing)
            end
        end
    end
    if not renamed then
        M.fs.remove(staging)
        r.status = "failed"
        local restored = (existing == nil) or (M.fs.read(r.dest) == existing)
        r.message = "Kunne ikke erstatte " .. r.dest .. "."
            .. (restored and "\nForrige installasjon er uendret." or
                ("\nForrige installasjon må gjenopprettes fra backup:\n" .. tostring(r.backup)))
        return r
    end
    if M.fs.read(r.dest) ~= M.PAYLOAD then
        r.status = "failed"
        r.message = "Installert fil avviker fra payload. Gjenopprett fra backup:\n" .. tostring(r.backup)
        return r
    end
    r.status = (kind == "known") and "upgraded" or "installed"
    return r
end

-- Avinstaller kun en kjent, uendret MarkerPull-fil. Backups beholdes.
function M.uninstall(install_dir)
    local dest = install_dir .. M.SEP .. M.SCRIPT_NAME
    local data = M.fs.read(dest)
    local kind = M.classify(data)
    if kind == "absent" then return false, "Ingen " .. M.SCRIPT_NAME .. " funnet i:\n" .. install_dir end
    if kind == "unknown" then
        return false, M.SCRIPT_NAME .. " er endret eller ukjent og fjernes ikke:\n" .. dest
    end
    local ok, err = M.fs.remove(dest)
    if not ok then return false, "Fjerning feilet:\n" .. dest .. "\n" .. tostring(err) end
    return true, "MarkerPull (" .. M.VARIANT .. ") er fjernet fra Utility-mappen. Backups er beholdt."
end

-- Teksten som vises etter et installasjonsforsøk.
function M.describe(result, install_dir)
    local name = "MarkerPull " .. M.VERSION .. " (" .. M.VARIANT .. ")"
    local status_lines = {
        installed = name .. " er kopiert.",
        upgraded = "MarkerPull (" .. M.VARIANT .. ") er oppgradert til " .. M.VERSION .. ".",
        unchanged = name .. " var allerede installert.",
        refused = "Installasjon avbrutt. Ingenting er endret.",
        failed = "Installasjon feilet.",
    }
    local msg = status_lines[result.status] or result.status
    if result.message then msg = msg .. "\n\n" .. result.message end
    if result.status == "refused" or result.status == "failed" then return msg end
    msg = msg .. "\n\nFil: " .. result.dest
    if result.backup then msg = msg .. "\nBackup av forrige versjon: " .. result.backup end
    if result.mode_warning then msg = msg .. "\n\nAdvarsel: " .. result.mode_warning end
    msg = msg .. "\n\nÅpne: Workspace > Scripts > Utility > " .. M.MENU_NAME
        .. " (start Resolve på nytt om den mangler).\n" .. M.RUNTIME_TEXT
    if M.fs.exists(install_dir .. M.SEP .. M.OTHER_SCRIPT_NAME) then
        msg = msg .. "\n\n" .. M.OTHER_VARIANT .. "-versjonen er også installert og er ikke endret. Den heter "
            .. M.OTHER_MENU_NAME .. " i menyen. De to kjenner igjen hverandres markører."
    end
    return msg
end

-- Testmodus (kun funksjonene returneres, ingen UI/skriving): brukes av tests/lua.
if MARKERPULL_SETUP_TEST or os.getenv("MARKERPULL_SETUP_TEST") == "1" then
    do return M end
end

-- ---- Kjøring i Resolve ----

local fusion_obj = fu or fusion
if not fusion_obj or not bmd then
    print("MarkerPull Setup må kjøres fra Fusion-konsollen i DaVinci Resolve. Ingenting er endret.")
    do return end
end
local mapped = nil
if fusion_obj then
    local okm, val = pcall(function() return fusion_obj:MapPath("Scripts:Utility") end)
    if okm then mapped = val end
end
local install_dir, path_err = M.resolve_install_dir(mapped, M.expected_dir())
local result
if install_dir then
    result = M.install(install_dir)
else
    result = { status = "refused", message = path_err }
end

local msg = M.describe(result, install_dir)

local ui = fusion_obj.UIManager
local disp = bmd.UIDispatcher(ui)
local can_uninstall = install_dir ~= nil and (result.status ~= "refused" and result.status ~= "failed")
local btn_row = {}
if can_uninstall then
    table.insert(btn_row, ui:Button({ ID = "UninstallBtn", Text = "Avinstaller…", Weight = 0 }))
end
table.insert(btn_row, ui:Button({ ID = "OkBtn", Text = "OK", Weight = 0 }))

local dlg = disp:AddWindow(
    { WindowTitle = "MarkerPull Setup (" .. M.VARIANT .. ")", ID = "SetupWin", Geometry = { 200, 200, 640, 420 } },
    {
        ui:VGroup({ Spacing = 10, Weight = 1 }, {
            ui:Label({ ID = "Msg", Text = msg, Weight = 1, WordWrap = true }),
            ui:HGroup({ Spacing = 6, Weight = 0 }, btn_row),
        }),
    }
)
local itm = dlg:GetItems()
local confirm_pending = false

function dlg.On.SetupWin.Close(ev) disp:ExitLoop() end
function dlg.On.OkBtn.Clicked(ev) disp:ExitLoop() end

if can_uninstall then
    function dlg.On.UninstallBtn.Clicked(ev)
        if not confirm_pending then
            confirm_pending = true
            itm.Msg.Text = "Fjerne " .. M.SCRIPT_NAME .. " fra\n" .. install_dir
                .. "?\n\nKlikk «Bekreft avinstallasjon» for å fortsette. Backups og eksisterende "
                .. "markører i Resolve berøres ikke."
            itm.UninstallBtn.Text = "Bekreft avinstallasjon"
            return
        end
        local ok, text = M.uninstall(install_dir)
        itm.Msg.Text = text
        itm.UninstallBtn.Enabled = false
    end
end

dlg:Show()
disp:RunLoop()
dlg:Hide()
