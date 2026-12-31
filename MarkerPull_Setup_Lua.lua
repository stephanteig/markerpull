-- MarkerPull_Setup_Lua.lua  (generert av scripts/build_setup.py; ikke rediger manuelt)
-- Selvstendig installer for MarkerPull 3.1.1, Lua-versjonen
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
M.SCRIPT_NAME = "MarkerPull Lua.lua"
M.VARIANT = "Lua"
M.MENU_NAME = "MarkerPull Lua"
M.OTHER_SCRIPT_NAME = "MarkerPull.py"
M.OTHER_VARIANT = "Python"
M.OTHER_MENU_NAME = "MarkerPull"
M.RUNTIME_TEXT = "Lua-versjonen trenger verken Python eller wavinfo."
M.VERSION = "3.1.1"
M.PAYLOAD_HASH = "5b3af5a86296818e"
M.BACKUP_DIR_NAME = "MarkerPull Backups"
M.KNOWN_HASHES = {
    ["0de94f713cd01644"] = "MarkerPull b798fbf (2026-12-31, kildefil)",
    ["1b55229838670295"] = "MarkerPull b798fbf (2026-12-31, kildefil CRLF)",
    ["52df5c9c42727227"] = "MarkerPull f3d1df6 (2026-12-30, kildefil)",
    ["5b3af5a86296818e"] = "denne versjonen (3.1.1)",
    ["5bba76b260321e85"] = "MarkerPull f3d1df6 (2026-12-30, kildefil CRLF)",
}

M.PAYLOAD = [=[
-- MarkerPull (Lua): importerer WAV cue points som markører på Media Pool-klipp i DaVinci Resolve.
--
-- Samme vindu, regler og markørtagger som src/MarkerPull.py, men uten Python og wavinfo.
-- * Workspace > Scripts > Utility åpner dialogen.
-- * fuscript -l lua MarkerPull.lua [--diagnose | --read-wav FIL ...] er skrivefri diagnostikk.
-- * Med MARKERPULL_TEST=1 (miljøvariabel eller global) returneres bare modulen.
--
-- Skriving skjer kun via MediaPoolItem:AddMarker (standard) og, når en verifisert
-- forekomstmodus er valgt, TimelineItem:AddMarker. Tidslinjens egen AddMarker kalles aldri.
-- Eksisterende markører slettes, flyttes eller overskrives aldri.

local bit = require("bit")
local floor, fmt = math.floor, string.format

local M = {}

M.VERSION = "3.1.1"
M.TAG_PREFIX = "markerpull/1"

-- Resolves egne markørfarger, i samme rekkefølge som i Resolves markørdialog.
-- Navnet sendes til AddMarker; fargekoden brukes bare i dette vinduet.
M.MARKER_COLORS = {
    { "Blue", "#007fe3" }, { "Cyan", "#00ced0" }, { "Green", "#00ad00" }, { "Yellow", "#f09d00" },
    { "Red", "#e12401" }, { "Pink", "#ff44c8" }, { "Purple", "#9013fe" }, { "Fuchsia", "#c02e6f" },
    { "Rose", "#ffa1b9" }, { "Lavender", "#a193c8" }, { "Sky", "#92e2fd" }, { "Mint", "#72db00" },
    { "Lemon", "#dce95a" }, { "Sand", "#c4915e" }, { "Cocoa", "#6e5143" }, { "Cream", "#f5ebe1" },
}
M.DEFAULT_COLOR = "Blue"
M.COLOR_HEX = {}
for _, c in ipairs(M.MARKER_COLORS) do M.COLOR_HEX[c[1]] = c[2] end

-- ---------------------------------------------------------------------------
-- Fase 0-register
-- ---------------------------------------------------------------------------
-- Skriving tillates bare for Resolve-versjoner der plassering er målt i et isolert
-- testprosjekt. Målingen gjelder Resolves egne frames og er derfor felles med Python-versjonen.
M.VERIFIED_PROFILES = {
    ["21.2.0.6"] = {
        mediapool = { fps_source = "clip", evidence = "docs/fase0-21.2.0.6.md" },
        custom_data_roundtrip = true,
        instance = { mapping = "source_absolute", evidence = "docs/fase0-21.2.0.6.md" },
    },
}
M.INSTANCE_MAPPING = "source_absolute"
M.HYPOTHESIS_MEDIAPOOL_FPS_SOURCE = "clip"

-- ---------------------------------------------------------------------------
-- Tekster
-- ---------------------------------------------------------------------------

M.REASONS = {
    no_resolve = "Kunne ikke koble til DaVinci Resolve.",
    no_project_manager = "Kunne ikke hente ProjectManager.",
    no_project = "Ingen aktivt prosjekt.",
    no_timeline = "Ingen aktiv tidslinje.",
    project_id_unknown = "Prosjektets ID kunne ikke leses.",
    timeline_id_unknown = "Tidslinjens ID kunne ikke leses.",
    no_wav = "Ingen WAV-filer i aktiv tidslinje.",
    no_selection = "Ingen filer er valgt.",
    read_failed = "WAV-filen kunne ikke leses.",
    not_found = "WAV-filen finnes ikke på disk.",
    unreadable = "WAV-filen kan ikke åpnes (tilgang).",
    changed_during_read = "WAV-filen endret seg under lesing.",
    no_cues = "Ingen cue points i filen.",
    target_id_unknown = "Media Pool-klippets ID kunne ikke leses.",
    target_ambiguous = "Samme mål-ID peker på ulike filer.",
    instance_id_unknown = "Tidslinjeklippets ID kunne ikke leses.",
    fps_missing = "FPS mangler eller er ugyldig.",
    fps_unsupported = "FPS-verdien er ikke støttet.",
    fps_conflict = "Klipp-FPS og prosjekt-FPS er ulike; riktig kilde er ikke verifisert.",
    mapping_unverified = "Markørplassering er ikke verifisert for denne Resolve-versjonen.",
    instance_mapping_unverified = "Forekomstmodus er ikke verifisert for denne Resolve-versjonen.",
    speed_unknown = "Klippets hastighet kunne ikke verifiseres som 100 %.",
    trim_unknown = "Klippets trim kunne ikke leses.",
    subframe_trim = "Klippet har trim med subframes.",
    trim_conflict = "GetLeftOffset og GetSourceStartFrame er uenige.",
    marker_read_failed = "Eksisterende markører kunne ikke leses.",
    stale_context = "Prosjekt, tidslinje, mål eller filer er endret etter forhåndsvisningen.",
    preview_used = "Forhåndsvisningen er allerede brukt.",
    busy = "En handling pågår allerede.",
    nothing_pending = "Ingen nye markører å opprette.",
}

M.CANDIDATE_STATES = {
    pending = "Klar",
    created = "Opprettet",
    already_imported = "Allerede importert",
    tag_elsewhere = "Importert på annen frame",
    occupied = "Opptatt",
    collision = "Kollisjon",
    out_of_bounds = "Utenfor klippet",
    invalid_cue = "Ugyldig cue",
    rejected = "Avvist",
    uncertain = "Usikkert utfall",
    blocked = "Blokkert",
    unprocessed = "Ubehandlet",
}

M.COUNTER_KEYS = { "created", "already_imported", "occupied", "collision", "tag_elsewhere",
    "out_of_bounds", "invalid_cue", "rejected", "uncertain", "blocked", "unprocessed" }

function M.reason_text(code, detail)
    local base = M.REASONS[code] or tostring(code)
    if detail and detail ~= "" then return base .. " (" .. detail .. ")" end
    return base
end

-- ---------------------------------------------------------------------------
-- Små hjelpere
-- ---------------------------------------------------------------------------

local function is_number(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function truthy(v)
    return v ~= nil and v ~= false and v ~= "" and v ~= 0
end

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Korteste desimaltekst som gir nøyaktig samme tall tilbake.
local function num_text(v)
    if v == floor(v) and math.abs(v) < 1e15 then return fmt("%.0f", v) end
    for p = 1, 17 do
        local s = fmt("%." .. p .. "g", v)
        if tonumber(s) == v then return s end
    end
    return fmt("%.17g", v)
end

local function float_text(v)
    local s = num_text(v)
    return s:find("[%.en]") and s or s .. ".0"
end

-- Verdier fra Resolve skrives likt som i Python-versjonen (None, '25', 25.0).
local function show(v, as_float)
    if v == nil then return "None" end
    if v == true then return "True" end
    if v == false then return "False" end
    if type(v) == "number" then return as_float and float_text(v) or num_text(v) end
    if type(v) == "string" then return "'" .. v .. "'" end
    return tostring(v)
end

local function raw_text(v)
    if type(v) == "string" then return v end
    return show(v, true)
end

-- Kall obj:method(...). Returnerer (ok, verdi) uten å kaste.
local function call(obj, method, ...)
    if obj == nil or obj == false then return false, nil end
    local args, n = { ... }, select("#", ...)
    return pcall(function() return (obj[method](obj, unpack(args, 1, n))) end)
end

local function value(obj, method, ...)
    local ok, val = call(obj, method, ...)
    if ok then return val end
    return nil
end

local function text_id(val)
    if val == nil or val == false then return nil end
    local s = trim(tostring(val))
    if s == "" then return nil end
    return s
end

M.is_windows = package.config:sub(1, 1) == "\\"

local function basename(path)
    return path:match(M.is_windows and "([^/\\]*)$" or "([^/]*)$")
end

local function dirname(path)
    return path:match(M.is_windows and "^(.*)[/\\][^/\\]*$" or "^(.*)/[^/]*$") or ""
end

function M.path_key(path)
    if M.is_windows then path = path:gsub("/", "\\"):lower() end
    local sep = M.is_windows and "\\" or "/"
    local parts = {}
    for part in path:gmatch(M.is_windows and "[^\\]+" or "[^/]+") do
        if part == ".." and #parts > 0 and parts[#parts] ~= ".." then
            parts[#parts] = nil
        elseif part ~= "." then
            parts[#parts + 1] = part
        end
    end
    return (path:sub(1, 1) == sep and sep or "") .. table.concat(parts, sep)
end

-- ---------------------------------------------------------------------------
-- SHA-256 (samme kilde-ID som Python-versjonen, så eldre importer gjenkjennes)
-- ---------------------------------------------------------------------------

do
    local band, bxor, bnot, ror, rsh, tobit = bit.band, bit.bxor, bit.bnot, bit.ror, bit.rshift, bit.tobit
    local K = {}
    for h in ([[
        428a2f98 71374491 b5c0fbcf e9b5dba5 3956c25b 59f111f1 923f82a4 ab1c5ed5
        d807aa98 12835b01 243185be 550c7dc3 72be5d74 80deb1fe 9bdc06a7 c19bf174
        e49b69c1 efbe4786 0fc19dc6 240ca1cc 2de92c6f 4a7484aa 5cb0a9dc 76f988da
        983e5152 a831c66d b00327c8 bf597fc7 c6e00bf3 d5a79147 06ca6351 14292967
        27b70a85 2e1b2138 4d2c6dfc 53380d13 650a7354 766a0abb 81c2c92e 92722c85
        a2bfe8a1 a81a664b c24b8b70 c76c51a3 d192e819 d6990624 f40e3585 106aa070
        19a4c116 1e376c08 2748774c 34b0bcb5 391c0cb3 4ed8aa4a 5b9cca4f 682e6ff3
        748f82ee 78a5636f 84c87814 8cc70208 90befffa a4506ceb bef9a3f7 c67178f2]]):gmatch("%x+") do
        K[#K + 1] = tobit(tonumber(h, 16))
    end

    function M.sha256(msg)
        local bits = #msg * 8
        local tail = {}
        for i = 7, 0, -1 do tail[#tail + 1] = string.char(floor(bits / 256 ^ i) % 256) end
        msg = msg .. "\128" .. ("\0"):rep((55 - #msg) % 64) .. table.concat(tail)
        local H = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
        for i = 1, 8 do H[i] = tobit(H[i]) end
        local w = {}
        for p = 1, #msg, 64 do
            for i = 1, 16 do
                local a, b, c, d = msg:byte(p + i * 4 - 4, p + i * 4 - 1)
                w[i] = tobit(a * 16777216 + b * 65536 + c * 256 + d)
            end
            for i = 17, 64 do
                local x, y = w[i - 15], w[i - 2]
                w[i] = tobit(w[i - 16] + bxor(ror(x, 7), ror(x, 18), rsh(x, 3)) + w[i - 7]
                    + bxor(ror(y, 17), ror(y, 19), rsh(y, 10)))
            end
            local a, b, c, d, e, f, g, h = unpack(H)
            for i = 1, 64 do
                local t1 = tobit(h + bxor(ror(e, 6), ror(e, 11), ror(e, 25))
                    + bxor(band(e, f), band(bnot(e), g)) + K[i] + w[i])
                local t2 = tobit(bxor(ror(a, 2), ror(a, 13), ror(a, 22)) + bxor(band(a, b), band(a, c), band(b, c)))
                h, g, f, e, d, c, b, a = g, f, e, tobit(d + t1), c, b, a, tobit(t1 + t2)
            end
            local v = { a, b, c, d, e, f, g, h }
            for i = 1, 8 do H[i] = tobit(H[i] + v[i]) end
        end
        for i = 1, 8 do H[i] = bit.tohex(H[i]) end
        return table.concat(H)
    end
end

-- ---------------------------------------------------------------------------
-- FPS og tidsregning
-- ---------------------------------------------------------------------------
-- FPS er en eksakt brøk {num, den}. Alle produkter her er heltall under 2^53, så
-- flyttallene i Lua er eksakte og avrundingen blir den samme som med Pythons Fraction.

local INTEGER_RATES = { 16, 18, 24, 25, 30, 48, 50, 60, 72, 90, 96, 100, 120 }
local NTSC_RATES = { 24000, 30000, 48000, 60000, 120000 }

-- tonumber godtar også heksadesimale tall; de er ikke gyldige her.
local function decimal(text)
    return text:match("^%s*[%+%-]?[%d%.]+[eE]?[%+%-]?%d*%s*$") and tonumber(text) or nil
end

-- Returnerer (fps | nil, årsak | nil, proveniens). Ingen fallback.
function M.parse_fps(raw)
    if raw == nil or raw == false or raw == "" then return nil, "fps_missing", "ingen verdi" end
    local text, note = trim(tostring(raw)), ""
    local shown = show(raw, true)
    if text:upper():sub(-2) == "DF" then
        text = trim(text:sub(1, -3))
        note = " (DF-visning fjernet)"
    end
    local v = decimal(text)
    if not v then return nil, "fps_missing", "ikke tall: " .. shown end
    if not (v > 0) then return nil, "fps_missing", "ikke positiv: " .. shown end
    for _, rate in ipairs(INTEGER_RATES) do
        if math.abs(v - rate) < 1e-6 then
            return { num = rate, den = 1 }, nil, shown .. " -> " .. rate .. note
        end
    end
    for _, num in ipairs(NTSC_RATES) do
        if math.abs(v - num / 1001) < 5e-4 then
            return { num = num, den = 1001 }, nil, shown .. " -> " .. num .. "/1001" .. note
        end
    end
    return nil, "fps_unsupported", shown
end

local function same_fps(a, b)
    return a.num == b.num and a.den == b.den
end

-- Nærmeste frame for et sample offset, halvveis til partall.
function M.cue_to_frame(offset, sample_rate, fps)
    if not is_number(offset) or offset < 0 or offset ~= floor(offset) then
        error("sample offset må være et heltall som ikke er negativt")
    end
    if not is_number(sample_rate) or sample_rate <= 0 or sample_rate ~= floor(sample_rate) then
        error("sample rate må være positivt heltall")
    end
    if type(fps) ~= "table" or not (fps.num > 0 and fps.den > 0) then error("fps må være en positiv brøk") end
    local n, d = offset * fps.num, sample_rate * fps.den
    if n >= 2 ^ 53 then error("posisjonen er for stor til eksakt beregning") end
    local r = n % d
    local q = (n - r) / d
    if 2 * r > d or (2 * r == d and q % 2 == 1) then q = q + 1 end
    return q
end

function M.format_seconds(offset, sample_rate)
    local rest = offset % sample_rate
    local whole = (offset - rest) / sample_rate
    local ms = (rest * 1000 - (rest * 1000) % sample_rate) / sample_rate
    return fmt("%02d:%02d:%02d.%03d", floor(whole / 3600), floor(whole / 60) % 60, whole % 60, ms)
end

-- ---------------------------------------------------------------------------
-- WAV-lesing og cache
-- ---------------------------------------------------------------------------

local function u16(s, i)
    local a, b = s:byte(i, i + 1)
    return a + b * 256
end

local function u32(s, i)
    local a, b, c, d = s:byte(i, i + 3)
    return a + b * 256 + c * 65536 + d * 16777216
end

local function u64(s, i)
    return u32(s, i) + u32(s, i + 4) * 4294967296
end

local function valid_utf8(s)
    local i, n = 1, #s
    while i <= n do
        local c = s:byte(i)
        local k, lo, hi = nil, 0x80, 0xBF
        if c < 0x80 then k = 0
        elseif c >= 0xC2 and c <= 0xDF then k = 1
        elseif c >= 0xE0 and c <= 0xEF then
            k = 2
            if c == 0xE0 then lo = 0xA0 elseif c == 0xED then hi = 0x9F end
        elseif c >= 0xF0 and c <= 0xF4 then
            k = 3
            if c == 0xF0 then lo = 0x90 elseif c == 0xF4 then hi = 0x8F end
        else return false end
        for j = 1, k do
            local d = s:byte(i + j)
            if not d or d < lo or d > hi then return false end
            lo, hi = 0x80, 0xBF
        end
        i = i + k + 1
    end
    return true
end

-- Samme blanktegn som str.strip() i Python.
local UNICODE_SPACE = {
    ["\194\133"] = true, ["\194\160"] = true, ["\225\154\128"] = true, ["\227\128\128"] = true,
    ["\226\128\168"] = true, ["\226\128\169"] = true, ["\226\128\175"] = true, ["\226\129\159"] = true,
}
for b = 128, 138 do UNICODE_SPACE["\226\128" .. string.char(b)] = true end

local function is_space(ch)
    if #ch > 1 then return UNICODE_SPACE[ch] or false end
    local b = ch:byte()
    return b == 32 or (b >= 9 and b <= 13) or (b >= 28 and b <= 31)
end

-- UTF-8 der bytene er gyldig UTF-8, ellers latin-1.
function M.decode_label(s)
    if not valid_utf8(s) then
        s = s:gsub("[\128-\255]", function(c)
            local b = c:byte()
            return string.char(0xC0 + floor(b / 64), 0x80 + b % 64)
        end)
    end
    s = s:gsub("%z", "")
    local chars = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    local a, b = 1, #chars
    while a <= b and is_space(chars[a]) do a = a + 1 end
    while b >= a and is_space(chars[b]) do b = b - 1 end
    return table.concat(chars, "", a, b)
end

local function clean_error(err)
    return (tostring(err):gsub("^.-:%d+: ", ""))
end

-- Les bare chunk-hodene og metadata; lyddataene hoppes over.
-- Returnerer (meta | nil, status, detalj).
local function load_meta(path)
    local f, err, code = io.open(path, "rb")
    if not f then
        if code == 2 or code == 20 then return nil, "not_found" end
        return nil, "unreadable", tostring(err)
    end
    local size
    local ok, res = pcall(function()
        size = f:seek("end")
        local function take(at, n)
            if at + n > size then error("filen slutter midt i en chunk") end
            if n == 0 then return "" end
            f:seek("set", at)
            local s = f:read(n)
            if not s or #s ~= n then error("filen kunne ikke leses ferdig") end
            return s
        end
        local head = take(0, 12)
        local id = head:sub(1, 4)
        if not (id == "RIFF" or id == "RF64" or id == "BW64") or head:sub(9, 12) ~= "WAVE" then
            error("ikke en WAV-fil")
        end
        local big, stop = {}, 8 + u32(head, 5)
        if id ~= "RIFF" then
            if take(12, 4) ~= "ds64" then error("ds64-chunk mangler") end
            local ds = take(20, 28)
            big.data = u64(ds, 9)
            stop = 8 + u64(ds, 1)
        end
        local m = { size = size }
        local pos = 12
        while pos + 8 < stop do
            local h = take(pos, 8)
            local cid, n = h:sub(1, 4), u32(h, 5)
            if n == 4294967295 then n = big[cid] or error("ukjent chunk-størrelse") end
            local at = pos + 8
            if cid == "fmt " and not m.fmt then m.fmt = take(at, n)
            elseif cid == "data" and not m.data then m.data = n
            elseif cid == "cue " and not m.cue then m.cue = take(at, n)
            elseif cid == "LIST" and not m.adtl and n >= 4 and take(at, 4) == "adtl" then m.adtl = take(at, n)
            end
            pos = at + n + n % 2
        end
        return m
    end)
    f:close()
    if ok then return res, "ok" end
    return nil, "read_failed", clean_error(res), size
end

-- Endringstid fra Resolves egen filfunksjon. Mangler den, brukes bare størrelse og innhold.
local function write_time(path)
    if type(bmd) ~= "table" and type(bmd) ~= "userdata" then return "?" end
    local ok, t = pcall(function()
        local d = bmd.readdir(path)
        local e = d and d[1]
        return e and e.Name == basename(path) and e.WriteTime or nil
    end)
    return ok and t and tostring(t) or "?"
end

-- Filidentitet for cache og gyldig forhåndsvisning: størrelse, endringstid og selve
-- metadataene. Brukes aldri i markørtaggen. Returnerer (fingeravtrykk | nil, status).
function M.file_fingerprint(path)
    local m, status, detail, size = load_meta(path)
    if m then
        return table.concat({ num_text(m.size), write_time(path), m.data and num_text(m.data) or "-",
            M.sha256((m.fmt or "") .. "|" .. (m.cue or "") .. "|" .. (m.adtl or "")) }, "/")
    end
    if status == "read_failed" then
        return table.concat({ size and num_text(size) or "?", write_time(path), detail or "" }, "/")
    end
    return nil, status, detail
end

function M.compute_source_id(sample_rate, channels, bits, frame_count, pairs_list)
    local sorted = {}
    for i, p in ipairs(pairs_list) do sorted[i] = p end
    table.sort(sorted, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        return a[2] < b[2]
    end)
    local t = { fmt("%.0f|%.0f|%.0f|%s|", sample_rate, channels, bits,
        frame_count and num_text(frame_count) or "None") }
    for _, p in ipairs(sorted) do t[#t + 1] = fmt("%.0f:%.0f;", p[1], p[2]) end
    return M.sha256(table.concat(t)):sub(1, 16)
end

-- Kaster aldri. status: ok | no_cues | read_failed | not_found | unreadable | changed_during_read
function M.read_wav_cues(path)
    local m, status, detail = load_meta(path)
    if not m then return { status = status, path = path, detail = detail, cues = {} } end
    local ok, res = pcall(function()
        if not m.fmt or #m.fmt < 16 then error("fmt-chunk mangler eller har ugyldig sample rate") end
        local channels, rate, align, bits = u16(m.fmt, 3), u32(m.fmt, 5), u16(m.fmt, 13), u16(m.fmt, 15)
        if rate <= 0 or align <= 0 then error("fmt-chunk mangler eller har ugyldig sample rate") end
        if not m.data then error("data-chunk mangler") end
        local frames = (m.data - m.data % align) / align

        local labels = {}
        if m.adtl then
            local p = 5
            while p + 8 <= #m.adtl do
                local cid, n = m.adtl:sub(p, p + 3), u32(m.adtl, p + 4)
                if cid == "labl" and n >= 4 and p + 11 <= #m.adtl then
                    local id = u32(m.adtl, p + 8)
                    if labels[id] == nil then labels[id] = M.decode_label(m.adtl:sub(p + 12, p + 7 + n)) end
                end
                p = p + 8 + n + n % 2
            end
        end

        local cues, id_pairs = {}, {}
        if m.cue then
            if #m.cue < 4 then error("cue-chunk er for kort") end
            local count = u32(m.cue, 1)
            if #m.cue < 4 + count * 24 then error("cue-chunk er avkortet") end
            for i = 1, count do
                local o = 5 + (i - 1) * 24
                local id, offset = u32(m.cue, o), u32(m.cue, o + 20)
                local label = labels[id]
                local has = label ~= nil and label ~= ""
                cues[i] = { cue_id = id, sample_offset = offset, sample_rate = rate, index = i - 1,
                    label = has and label or ("Marker " .. i), label_source = has and "labl" or "fallback" }
                id_pairs[i] = { id, offset }
            end
        end
        return { status = #cues > 0 and "ok" or "no_cues", path = path, cues = cues, frame_count = frames,
            source_id = M.compute_source_id(rate, channels, bits, frames, id_pairs) }
    end)
    if ok then return res end
    return { status = "read_failed", path = path, detail = clean_error(res), cues = {} }
end

function M.result_summary(res)
    if res.status == "ok" then return tostring(#res.cues) end
    if res.status == "no_cues" then return "0" end
    return "feil"
end

-- Leser hver fil én gang per uendret fingeravtrykk.
function M.new_cache()
    local cache = { entries = {}, reads = 0 }
    function cache.get(path)
        local fp, status, detail = M.file_fingerprint(path)
        if not fp then return { status = status, path = path, detail = detail, cues = {} } end
        local entry = cache.entries[path]
        if entry and entry.fingerprint == fp then return entry end
        cache.reads = cache.reads + 1
        local res = M.read_wav_cues(path)
        if M.file_fingerprint(path) ~= fp then
            return { status = "changed_during_read", path = path, cues = {} }
        end
        res.fingerprint = fp
        cache.entries[path] = res
        return res
    end
    return cache
end

-- ---------------------------------------------------------------------------
-- Markør-tagger
-- ---------------------------------------------------------------------------

function M.make_tag(source_id, cue)
    return fmt("%s;src=%s;cue=%.0f;off=%.0f;sr=%.0f", M.TAG_PREFIX, source_id, cue.cue_id,
        cue.sample_offset, cue.sample_rate)
end

-- Normalisert nøkkel for en MarkerPull-tagg, eller nil for alt annet.
function M.parse_tag(data)
    if type(data) ~= "string" or data:sub(1, #M.TAG_PREFIX + 1) ~= M.TAG_PREFIX .. ";" then return nil end
    local f = {}
    for k, v in data:gmatch(";([^=;]*)=([^;]*)") do f[k] = v end
    local function int(s) return s and s:match("^%s*[%+%-]?%d+%s*$") and tonumber(s) or nil end
    local cue, off, sr = int(f.cue), int(f.off), int(f.sr)
    if not (f.src and cue and off and sr) then return nil end
    return fmt("%s;%.0f;%.0f;%.0f", f.src, cue, off, sr)
end

-- GetMarkers-resultat -> {[frame] = info}. nil betyr ugyldig eller ukjent svar.
function M.normalize_markers(raw)
    if type(raw) ~= "table" then return nil end
    local out, n = {}, 0
    for frame, info in pairs(raw) do
        -- Fusion kan legge interne felt som __flags i tabeller; de er ikke markører.
        if not (type(frame) == "string" and frame:sub(1, 2) == "__") then
            local f = tonumber(frame)
            if not is_number(f) or f ~= floor(f) then return nil end
            out[f] = type(info) == "table" and info or {}
            n = n + 1
        end
    end
    return out, n
end

function M.read_markers(obj)
    local ok, raw = call(obj, "GetMarkers")
    if not ok then return nil end
    return M.normalize_markers(raw)
end

local function index_tags(markers)
    local tags = {}
    for frame, info in pairs(markers) do
        local key = M.parse_tag(info.customData)
        if key then
            tags[key] = tags[key] or {}
            table.insert(tags[key], frame)
        end
    end
    for _, frames in pairs(tags) do table.sort(frames) end
    return tags
end

local function contains(list, v)
    for _, x in ipairs(list or {}) do if x == v then return true end end
    return false
end

-- ---------------------------------------------------------------------------
-- Kontekst (skrivefri skanning av Resolve)
-- ---------------------------------------------------------------------------

-- Målt i 21.2.0.6: GetSpeed() gir {Percentage = 100, ...}; GetProperty("Speed") gir false for lyd.
function M.read_speed(item)
    local ok, speed = call(item, "GetSpeed")
    local v = ok and type(speed) == "table" and speed.Percentage or nil
    return is_number(v) and v or nil
end

function M.snapshot_files(snap)
    local seen, files = {}, {}
    for _, t in ipairs(snap.targets) do
        if not seen[t.path] then
            seen[t.path] = true
            files[#files + 1] = t.path
        end
    end
    return files
end

function M.targets_for(snap, path)
    local out = {}
    for _, t in ipairs(snap.targets) do if t.path == path then out[#out + 1] = t end end
    return out
end

function M.scan_context(resolve)
    local snap = { ok = false, targets = {}, blocked_items = {} }
    local function stop(reason) snap.reason = reason; return snap end
    if not resolve then return stop("no_resolve") end
    snap.product = value(resolve, "GetProductName")
    snap.version = value(resolve, "GetVersionString")
    local pm = value(resolve, "GetProjectManager")
    if not pm then return stop("no_project_manager") end
    local project = value(pm, "GetCurrentProject")
    if not project then return stop("no_project") end
    snap.project = project
    snap.project_name = value(project, "GetName")
    snap.project_id = text_id(value(project, "GetUniqueId"))
    snap.project_fps_raw = value(project, "GetSetting", "timelineFrameRate")
    if not snap.project_id then return stop("project_id_unknown") end
    local timeline = value(project, "GetCurrentTimeline")
    if not timeline then return stop("no_timeline") end
    snap.timeline = timeline
    snap.timeline_name = value(timeline, "GetName")
    snap.timeline_id = text_id(value(timeline, "GetUniqueId"))
    snap.timeline_fps_raw = value(timeline, "GetSetting", "timelineFrameRate")
    snap.timeline_start = value(timeline, "GetStartFrame")
    if not snap.timeline_id then return stop("timeline_id_unknown") end

    local by_id = {}
    local tracks = value(timeline, "GetTrackCount", "audio")
    for track = 1, is_number(tracks) and tracks or 0 do
        local items = value(timeline, "GetItemListInTrack", "audio", track)
        for _, item in ipairs(type(items) == "table" and items or {}) do
            local mpi = value(item, "GetMediaPoolItem")
            local path = mpi and value(mpi, "GetClipProperty", "File Path")
            if type(path) == "string" and basename(path):lower():find(".%.wav$") then
                local id = text_id(value(mpi, "GetUniqueId"))
                if not id then
                    table.insert(snap.blocked_items, { basename(path), "target_id_unknown" })
                else
                    local target = by_id[id]
                    if not target then
                        target = { target_id = id, mpi = mpi, path = path, name = basename(path),
                            clip_fps_raw = value(mpi, "GetClipProperty", "FPS"), instances = {} }
                        by_id[id] = target
                        table.insert(snap.targets, target)
                    elseif M.path_key(target.path) ~= M.path_key(path) then
                        target.blocked = "target_ambiguous"
                    end
                    local instance_id = text_id(value(item, "GetUniqueId"))
                    local known = false
                    for _, i in ipairs(target.instances) do
                        if instance_id and i.instance_id == instance_id then known = true end
                    end
                    if not known then
                        table.insert(target.instances, {
                            item = item, instance_id = instance_id, track = track,
                            start = value(item, "GetStart"),
                            duration = value(item, "GetDuration"),
                            left_offset = value(item, "GetLeftOffset", true), -- med subframes
                            source_start = value(item, "GetSourceStartFrame"),
                            speed = M.read_speed(item),
                        })
                    end
                end
            end
        end
    end
    snap.ok = true
    if #snap.targets == 0 then snap.reason = "no_wav" end
    return snap
end

-- Billig kontekstsjekk før hvert skriv.
function M.current_ids(resolve)
    local project = value(value(resolve, "GetProjectManager"), "GetCurrentProject")
    local timeline = value(project, "GetCurrentTimeline")
    return text_id(value(project, "GetUniqueId")), text_id(value(timeline, "GetUniqueId"))
end

function M.get_profile(version)
    if not truthy(version) then return nil end
    return M.VERIFIED_PROFILES[trim(tostring(version))]
end

-- ---------------------------------------------------------------------------
-- Plan
-- ---------------------------------------------------------------------------

function M.pending_count(plan)
    local n = 0
    for _, t in ipairs(plan.targets) do
        if not t.blocked and not t.write_blocked then
            for _, c in ipairs(t.candidates) do if c.status == "pending" then n = n + 1 end end
        end
    end
    return n
end

function M.write_allowed(plan)
    return #plan.reasons == 0 and M.pending_count(plan) > 0
end

local function target_label(tp)
    if tp.kind == "mediapool" then return "Media Pool: " .. tp.name end
    return "Forekomst: " .. tp.name .. " (" .. tp.target_id .. ")"
end

-- Tekstlig signatur av alt forhåndsvisningen bygger på. `selected` er en liste med stier.
function M.context_signature(snap, selected, include_instances, fingerprints)
    local US, RS = "\31", "\30"
    local is_selected, files, targets = {}, {}, {}
    for _, p in ipairs(selected) do
        is_selected[p] = true
        files[#files + 1] = M.path_key(p) .. US .. tostring(fingerprints[p])
    end
    for _, t in ipairs(snap.targets) do
        if is_selected[t.path] then
            local inst = {}
            if include_instances then
                for _, i in ipairs(t.instances) do
                    inst[#inst + 1] = table.concat({ show(i.instance_id), show(i.track), show(i.start),
                        show(i.duration), show(i.left_offset), show(i.source_start), show(i.speed) }, US)
                end
                table.sort(inst)
            end
            targets[#targets + 1] = table.concat({ t.target_id, M.path_key(t.path), show(t.clip_fps_raw),
                tostring(t.blocked), table.concat(inst, RS) }, US)
        end
    end
    table.sort(files)
    table.sort(targets)
    return table.concat({ show(snap.project_id), show(snap.timeline_id), show(snap.version),
        show(snap.project_fps_raw), show(snap.timeline_fps_raw), show(snap.timeline_start),
        table.concat(targets, "\29"), table.concat(files, "\29"), tostring(include_instances and true or false),
    }, "\28")
end

-- `beyond(frame)` er sann når framen ligger etter den halvåpne øvre grensen.
local function classify(cands, markers, trust_tags, beyond, lower)
    local tags = trust_tags and index_tags(markers) or {}
    local groups, order = {}, {}
    for index, cand in ipairs(cands) do
        if cand.status == "pending" then
            local frames = tags[M.parse_tag(cand.tag)] or {}
            if cand.frame < lower or beyond(cand.frame) then
                cand.status = "out_of_bounds"
            elseif contains(frames, cand.frame) then
                cand.status = "already_imported"
                cand.existing_color = markers[cand.frame].color
            elseif #frames > 0 then
                cand.status = "tag_elsewhere"
                cand.existing_color = markers[frames[1]].color
                local t = {}
                for i, f in ipairs(frames) do t[i] = num_text(f) end
                cand.detail = "frame " .. table.concat(t, ", ")
            elseif markers[cand.frame] then
                cand.status = "occupied"
                cand.existing_color = markers[cand.frame].color
                local name = markers[cand.frame].name
                cand.detail = truthy(name) and ("eksisterende markør «" .. tostring(name) .. "»")
                    or "eksisterende markør"
            else
                if not groups[cand.frame] then
                    groups[cand.frame] = {}
                    order[#order + 1] = cand.frame
                end
                table.insert(groups[cand.frame], { cand = cand, index = index })
            end
        end
    end
    -- Flere ledige cues på samme frame: laveste sample offset, deretter cue-ID vinner.
    for _, frame in ipairs(order) do
        local group = groups[frame]
        if #group > 1 then
            table.sort(group, function(a, b)
                local x, y = a.cand.cue, b.cand.cue
                if x.sample_offset ~= y.sample_offset then return x.sample_offset < y.sample_offset end
                if x.cue_id ~= y.cue_id then return x.cue_id < y.cue_id end
                return a.index < b.index
            end)
            local winner = group[1].cand
            winner.detail = fmt("vinner over %d cue(s) på frame %s", #group - 1, num_text(frame))
            for i = 2, #group do
                group[i].cand.status = "collision"
                group[i].cand.detail = "tapte mot cue " .. num_text(winner.cue.cue_id) .. " («" .. winner.cue.label .. "»)"
            end
        end
    end
end

-- Krysskontroll av venstre trim (timeline-FPS) mot GetSourceStartFrame (klipp-FPS).
-- Resolve runder kildeframen ned (målt i 21.2.0.6), så inntil én frame lavere godtas, aldri høyere.
function M.source_start_matches(source_start, left, tl_fps, clip_fps_raw)
    if not is_number(source_start) then return true end
    local clip = M.parse_fps(clip_fps_raw) or tl_fps
    local n, d = left * clip.num * tl_fps.den, clip.den * tl_fps.num
    return n - d <= source_start * d and source_start * d <= n
end

local function make_candidates(result, fps)
    local out = {}
    for i, cue in ipairs(result.cues) do
        local tag = M.make_tag(result.source_id, cue)
        if result.frame_count and cue.sample_offset >= result.frame_count then
            out[i] = { cue = cue, tag = tag, status = "invalid_cue", detail = "etter siste sample" }
        else
            out[i] = { cue = cue, tag = tag, status = "pending",
                frame = M.cue_to_frame(cue.sample_offset, cue.sample_rate, fps) }
        end
    end
    return out
end

-- Skrivefri. `selected` er en mengde {[sti] = true}.
function M.build_plan(snap, cache, selected, include_instances)
    local plan = { targets = {}, file_results = {}, files = {}, reasons = {}, consumed = false,
        include_instances = include_instances and true or false, trust_tags = false }
    if not snap.ok then
        plan.reasons[1] = snap.reason or "no_resolve"
        return plan
    end
    local profile = M.get_profile(snap.version)
    for _, p in ipairs(M.snapshot_files(snap)) do
        if selected[p] then plan.files[#plan.files + 1] = p end
    end
    if #snap.targets == 0 then
        plan.reasons[1] = "no_wav"
    elseif #plan.files == 0 then
        plan.reasons[1] = "no_selection"
    end

    local fingerprints = {}
    for _, path in ipairs(plan.files) do
        local result = cache.get(path)
        plan.file_results[path] = result
        fingerprints[path] = result.fingerprint
    end

    local mp_profile = profile and profile.mediapool
    local inst_profile = profile and profile.instance
    if inst_profile and inst_profile.mapping ~= M.INSTANCE_MAPPING then
        inst_profile = nil -- ukjent mapping skal aldri åpne for skriving
    end
    plan.trust_tags = (profile and profile.custom_data_roundtrip) and true or false
    local project_fps, project_err, project_prov = M.parse_fps(snap.project_fps_raw)
    local tl_fps, tl_err, tl_prov = M.parse_fps(snap.timeline_fps_raw)

    local function add(kind, id, target)
        local tp = { kind = kind, target_id = id, name = target.name, path = target.path,
            existing_count = 0, candidates = {} }
        table.insert(plan.targets, tp)
        return tp
    end
    local function block(tp, reason, detail)
        tp.blocked, tp.blocked_detail = reason, detail
    end

    -- Returnerer sann når målet kan ha forekomster som skal vurderes.
    local function plan_mediapool(target, result)
        local tp = add("mediapool", target.target_id, target)
        if target.blocked then return block(tp, target.blocked) end
        if result.status ~= "ok" then return block(tp, result.status, result.detail) end
        local clip_fps, clip_err, clip_prov = M.parse_fps(target.clip_fps_raw)
        local source = mp_profile and mp_profile.fps_source or M.HYPOTHESIS_MEDIAPOOL_FPS_SOURCE
        local fps, err, prov
        if source == "clip" then
            fps, err, prov = clip_fps, clip_err, "klipp-FPS " .. clip_prov
        else
            fps, err, prov = project_fps, project_err, "prosjekt-FPS " .. project_prov
        end
        if not fps then return block(tp, err, prov) end
        if clip_fps and project_fps and not same_fps(clip_fps, project_fps) then
            return block(tp, "fps_conflict", "klipp " .. clip_prov .. ", prosjekt " .. project_prov)
        end
        tp.fps_provenance = prov .. (mp_profile and "" or " [hypotese]")
        if not mp_profile then tp.write_blocked = "mapping_unverified" end
        local markers, count = M.read_markers(target.mpi)
        if not markers then return block(tp, "marker_read_failed") end
        tp.existing_count = count
        tp.candidates = make_candidates(result, fps)
        local rate = result.cues[1].sample_rate
        classify(tp.candidates, markers, plan.trust_tags, function(frame)
            return result.frame_count ~= nil and frame * rate * fps.den >= result.frame_count * fps.num
        end, 0)
        return true
    end

    local function plan_instance(target, inst, result)
        local ip = add("instance", inst.instance_id or "?", target)
        if not inst.instance_id then return block(ip, "instance_id_unknown") end
        if not tl_fps then return block(ip, tl_err, "timeline-FPS " .. tl_prov) end
        local left = inst.left_offset
        if not is_number(left) then return block(ip, "trim_unknown") end
        local whole = floor(left + 0.5)
        if math.abs(left - whole) > 1e-3 then
            return block(ip, "subframe_trim", "left=" .. num_text(left))
        end
        left = whole
        if not M.source_start_matches(inst.source_start, left, tl_fps, target.clip_fps_raw) then
            return block(ip, "trim_conflict", "left=" .. num_text(left) .. ", source_start=" .. num_text(inst.source_start))
        end
        if inst.speed ~= 100 then return block(ip, "speed_unknown", "Speed=" .. show(inst.speed, true)) end
        local dur = inst.duration
        if not is_number(dur) or dur <= 0 then return block(ip, "trim_unknown", "duration=" .. show(dur)) end
        ip.fps_provenance = "timeline-FPS " .. tl_prov .. (inst_profile and "" or " [hypotese]")
        if not inst_profile then ip.write_blocked = "instance_mapping_unverified" end
        local markers, count = M.read_markers(inst.item)
        if not markers then return block(ip, "marker_read_failed") end
        ip.existing_count = count
        -- Målt: TimelineItem.AddMarker regner frame fra kildestart, ikke fra trimpunktet.
        -- Bare cues innenfor den synlige delen tas med.
        ip.candidates = make_candidates(result, tl_fps)
        classify(ip.candidates, markers, plan.trust_tags, function(frame) return frame >= left + dur end, left)
    end

    for _, path in ipairs(plan.files) do
        local result = plan.file_results[path]
        for _, target in ipairs(M.targets_for(snap, path)) do
            if plan_mediapool(target, result) and include_instances then
                for _, inst in ipairs(target.instances) do plan_instance(target, inst, result) end
            end
        end
    end
    plan.signature = M.context_signature(snap, plan.files, include_instances, fingerprints)
    return plan
end

-- ---------------------------------------------------------------------------
-- Utføring
-- ---------------------------------------------------------------------------

local function new_counts()
    local c = {}
    for _, k in ipairs(M.COUNTER_KEYS) do c[k] = 0 end
    return c
end

function M.report_totals(report)
    local total = new_counts()
    for _, entry in ipairs(report.targets) do
        for _, k in ipairs(M.COUNTER_KEYS) do total[k] = total[k] + entry.counts[k] end
    end
    return total
end

-- Utfør en forhåndsvist plan etter fersk kontekstkontroll. Bare `true` fra AddMarker
-- teller som opprettet. Ingen retry, ingen sletting.
function M.execute_plan(plan, resolve)
    local report = { targets = {}, calls = {} }
    if not plan or plan.consumed then
        report.refused = "preview_used"
        return report
    end
    plan.consumed = true -- ugyldiggjør før første arbeid
    if #plan.reasons > 0 then
        report.refused = plan.reasons[1]
        return report
    end
    if not M.write_allowed(plan) then
        report.refused = "nothing_pending"
        for i = #plan.targets, 1, -1 do report.refused = plan.targets[i].write_blocked or report.refused end
        return report
    end

    local fresh = M.scan_context(resolve)
    local fingerprints = {}
    for _, p in ipairs(plan.files) do fingerprints[p] = (M.file_fingerprint(p)) end
    if not fresh.ok or M.context_signature(fresh, plan.files, plan.include_instances, fingerprints) ~= plan.signature then
        report.refused = "stale_context"
        return report
    end

    local objects = { mediapool = {}, instance = {} }
    for _, t in ipairs(fresh.targets) do
        objects.mediapool[t.target_id] = t.mpi
        for _, i in ipairs(t.instances) do
            if i.instance_id then objects.instance[i.instance_id] = i.item end
        end
    end

    local stop_all = false
    for _, tp in ipairs(plan.targets) do
        local counts = new_counts()
        table.insert(report.targets, { target = tp, counts = counts })
        local obj = objects[tp.kind][tp.target_id]
        local stop_target -- status resten av målet får: "blocked" | "unprocessed"
        local stop_detail
        if tp.blocked or tp.write_blocked then
            stop_target = "blocked"
        elseif not stop_all and not M.read_markers(obj) then
            stop_target, stop_detail = "blocked", M.reason_text("marker_read_failed")
        end

        local function write(cand)
            local project_id, timeline_id = M.current_ids(resolve)
            if project_id ~= fresh.project_id or timeline_id ~= fresh.timeline_id then
                report.aborted = "stale_context"
                stop_all = true
                return "unprocessed"
            end
            -- Revalider rett før skriv
            local markers = M.read_markers(obj)
            if not markers then
                stop_target = "unprocessed"
                return "blocked", M.reason_text("marker_read_failed")
            end
            local frames = plan.trust_tags and index_tags(markers)[M.parse_tag(cand.tag)] or {}
            local existing = markers[frames[1]] or markers[cand.frame]
            if contains(frames, cand.frame) then existing = markers[cand.frame] end
            cand.existing_color = existing and existing.color
            if contains(frames, cand.frame) then return "already_imported", cand.detail end
            if #frames > 0 then return "tag_elsewhere", cand.detail end
            if existing then return "occupied", cand.detail end

            table.insert(report.calls, { tp.kind, tp.target_id, cand.frame })
            local ok, result = pcall(function()
                return (obj:AddMarker(cand.frame, M.COLOR_HEX[cand.color] and cand.color or M.DEFAULT_COLOR, cand.cue.label,
                    "MarkerPull cue " .. num_text(cand.cue.cue_id), 1, cand.tag))
            end)
            if ok and result == true then return "created", cand.detail end
            stop_target = "unprocessed" -- resten av dette målet behandles ikke
            if ok and result == false then return "rejected", "AddMarker returnerte False" end
            local after = M.read_markers(obj)
            local found = after and after[cand.frame] and after[cand.frame].customData == cand.tag
            return "uncertain", (ok and ("retur " .. show(result)) or "unntak") .. "; "
                .. (found and "markør funnet ved oppslag"
                    or (after and "ingen markør ved oppslag" or "oppslag feilet"))
        end

        for _, cand in ipairs(tp.candidates) do
            if cand.status == "pending" then
                if stop_target then
                    cand.status, cand.detail = stop_target, stop_detail or cand.detail
                elseif stop_all then
                    cand.status = "unprocessed"
                else
                    local detail
                    cand.status, detail = write(cand)
                    cand.detail = detail or cand.detail
                end
            end
            counts[cand.status] = counts[cand.status] + 1
        end
    end
    return report
end

function M.describe_report(report)
    if report.refused then return "Ingen markører skrevet: " .. M.reason_text(report.refused) end
    local t = M.report_totals(report)
    local lines = { fmt("Opprettet %d, allerede importert %d, opptatt/kollisjon %d, avvist/usikker %d, blokkert/ubehandlet %d.",
        t.created, t.already_imported, t.occupied + t.collision + t.tag_elsewhere, t.rejected + t.uncertain,
        t.blocked + t.unprocessed + t.out_of_bounds + t.invalid_cue) }
    if report.aborted then lines[#lines + 1] = "Avbrutt underveis: " .. M.reason_text(report.aborted) end
    for _, entry in ipairs(report.targets) do
        local parts = {}
        for _, k in ipairs(M.COUNTER_KEYS) do
            if entry.counts[k] > 0 then
                parts[#parts + 1] = M.CANDIDATE_STATES[k]:lower() .. " " .. entry.counts[k]
            end
        end
        lines[#lines + 1] = target_label(entry.target) .. ": "
            .. (#parts > 0 and table.concat(parts, ", ") or "ingen cues")
    end
    return table.concat(lines, "\n")
end

-- ---------------------------------------------------------------------------
-- Visningsdata for vinduet (rene funksjoner uten UI-kall)
-- ---------------------------------------------------------------------------
-- Tone velger farge. Statusordet vises alltid i tillegg.

M.STATE_TONES = {
    pending = "ok", created = "ok",
    already_imported = "muted", unprocessed = "muted",
    occupied = "warn", collision = "warn", tag_elsewhere = "warn", out_of_bounds = "warn",
    invalid_cue = "error", rejected = "error", uncertain = "error", blocked = "error",
}

function M.count_text(n)
    return n .. (n == 1 and " markør" or " markører")
end

function M.preview_groups(plan)
    local groups, instance_no = {}, {}
    for _, tp in ipairs(plan.targets) do
        local g = { rows = {}, candidates = tp.candidates }
        if tp.kind == "mediapool" then
            g.title = "Media Pool: " .. tp.name
        else
            instance_no[tp.path] = (instance_no[tp.path] or 0) + 1
            g.title = "Tidslinjeklipp " .. instance_no[tp.path] .. ": " .. tp.name
        end
        if tp.blocked then
            local empty = tp.blocked == "no_cues"
            g.status, g.tone = empty and "Ingen cues" or "Blokkert", empty and "muted" or "error"
            g.tooltip, g.note = tp.path, M.reason_text(tp.blocked, tp.blocked_detail)
        else
            g.tooltip = tp.path .. "\nFPS: " .. tp.fps_provenance .. "\nEksisterende markører: " .. tp.existing_count
            g.status = tp.write_blocked and "Sperret" or M.count_text(#tp.candidates)
            g.tone = tp.write_blocked and "warn" or "muted"
            g.note = tp.write_blocked and M.reason_text(tp.write_blocked) or nil
            for i, cand in ipairs(tp.candidates) do
                local status, tone = M.CANDIDATE_STATES[cand.status], M.STATE_TONES[cand.status]
                if tp.write_blocked and cand.status == "pending" then
                    status, tone = "Hypotese", "warn" -- beregnet, men kan ikke skrives
                end
                g.rows[i] = { cand.cue.label, M.format_seconds(cand.cue.sample_offset, cand.cue.sample_rate),
                    cand.frame and num_text(cand.frame) or "", status, tone, cand.detail or "" }
            end
        end
        groups[#groups + 1] = g
    end
    return groups
end

-- Fargen som hører til en rad: valgt farge for nye markører, markørens egen farge
-- for dem som finnes fra før, og nil når det ikke er noen markør å vise.
function M.shown_color(cand)
    if cand.status == "pending" or cand.status == "created" then return cand.color end
    return M.COLOR_HEX[cand.existing_color] and cand.existing_color or nil
end

-- (tekst, tone) for statuslinjen ved siden av importknappen.
function M.status_summary(plan)
    if #plan.reasons > 0 then
        local t = {}
        for i, r in ipairs(plan.reasons) do t[i] = M.reason_text(r) end
        return table.concat(t, " "), (#t == 1 and plan.reasons[1] == "no_selection") and "muted" or "error"
    end
    if M.write_allowed(plan) then
        return M.count_text(M.pending_count(plan)) .. " kan opprettes. Ingenting er skrevet ennå.", "ok"
    end
    local seen, reasons, all_imported, any = {}, {}, true, false
    for _, t in ipairs(plan.targets) do
        local r = t.write_blocked or t.blocked
        if r and not seen[r] then
            seen[r] = true
            reasons[#reasons + 1] = r
        end
        for _, c in ipairs(t.candidates) do
            any = true
            if c.status ~= "already_imported" then all_imported = false end
        end
    end
    if #reasons == 0 and any and all_imported then return "Alle markørene er allerede importert.", "muted" end
    table.sort(reasons)
    local lines, only_empty = { "Ingen nye markører kan opprettes." }, true
    for _, r in ipairs(reasons) do
        lines[#lines + 1] = M.reason_text(r)
        if r ~= "no_cues" then only_empty = false end
    end
    return table.concat(lines, " "), only_empty and "muted" or "warn"
end

local function fps_text(raw)
    local v = decimal(tostring(raw))
    return v and fmt("%g fps", v) or "ukjent fps"
end

-- (tekst, tone, problem) for statusmerket øverst. `problem` er nil når alt er klart.
function M.environment_badge(snap)
    if not snap.ok then
        local reason = snap.reason or "no_resolve"
        return (M.reason_text(reason):gsub("%.+$", "")), "error", reason
    end
    if not M.get_profile(snap.version) then
        return "Skriving sperret · Resolve " .. (truthy(snap.version) and tostring(snap.version) or "?"),
            "warn", "mapping_unverified"
    end
    return "Klar · Resolve " .. snap.version .. " · " .. fps_text(snap.timeline_fps_raw), "ok", nil
end

function M.runtime_text()
    return (jit and jit.version or _VERSION) .. ". Ingen ekstra installasjon kreves."
end

function M.environment_details(snap)
    return table.concat({
        "Resolve " .. (truthy(snap.version) and tostring(snap.version) or "?") .. ": markørplassering "
            .. (M.get_profile(snap.version) and "verifisert" or "ikke verifisert (skriving sperret)") .. ".",
        "FPS prosjekt/tidslinje: " .. raw_text(snap.project_fps_raw) .. "/" .. raw_text(snap.timeline_fps_raw),
        M.runtime_text(),
    }, "\n")
end

-- ---------------------------------------------------------------------------
-- UI (UIManager)
-- ---------------------------------------------------------------------------

local DIALOG_LOCK_KEY = "MarkerPull.DialogOpen"

M.TONE_HEX = { ok = "#55c79b", muted = "#8b8f99", warn = "#e0a84e", error = "#e8716d", text = "#e4e6eb" }

local function rgba(hex)
    return { R = tonumber(hex:sub(2, 3), 16) / 255, G = tonumber(hex:sub(4, 5), 16) / 255,
        B = tonumber(hex:sub(6, 7), 16) / 255, A = 1 }
end

M.TONE_RGBA, M.COLOR_RGBA = {}, {}
for tone, hex in pairs(M.TONE_HEX) do M.TONE_RGBA[tone] = rgba(hex) end
for name, hex in pairs(M.COLOR_HEX) do M.COLOR_RGBA[name] = rgba(hex) end

local CSS_WINDOW = "background-color: #16171b; color: #e4e6eb;"
local CSS_TREE = [[

QTreeView { background-color: #1e2025; color: #e4e6eb; border: 1px solid #2e3138;
            border-radius: 8px; padding: 4px; font-size: 13px; }
QTreeView::item { padding: 4px 2px; }
QTreeView::item:hover { background-color: #272a31; }
QTreeView::item:selected { background-color: #2b3a3a; color: #ffffff; }
QHeaderView { background-color: #1e2025; }
QHeaderView::section { background-color: #1e2025; color: #8b8f99; border: 0;
                       border-bottom: 1px solid #2e3138; padding: 5px 4px; }
]]
local CSS_BUTTON = [[

QPushButton { background-color: #2a2d34; color: #e4e6eb; border: 1px solid #3a3e47;
              border-radius: 8px; padding: 0 14px; min-height: 28px; font-size: 13px; }
QPushButton:hover { background-color: #343842; }
QPushButton:pressed { background-color: #202228; }
QPushButton:disabled { background-color: #1e2025; color: #5d616b; border-color: #2a2d34; }
]]
local CSS_PRIMARY = [[

QPushButton { background-color: #23806a; color: #ffffff; border: 1px solid #2f9d83;
              border-radius: 8px; padding: 0 20px; min-height: 34px; font-size: 14px; font-weight: 600; }
QPushButton:hover { background-color: #2a947b; }
QPushButton:pressed { background-color: #1b6655; }
QPushButton:disabled { background-color: #1e2025; color: #5d616b; border-color: #2a2d34; }
]]
local CSS_DETAILS = "background-color: #1e2025; color: #c3c6ce; border: 1px solid #2e3138; "
    .. "border-radius: 8px; padding: 6px; font-size: 12px;"
local CSS_HEADING = "color: #ffffff; font-size: 16px; font-weight: 600;"
local CSS_MUTED = "color: #8b8f99; font-size: 12px;"
local INSTANCES_HINT = "Uten dette valget vises markørene bare på klipp du legger på tidslinjen etterpå."

-- Fargelagt tekst for Label. Navn fra prosjektet må aldri tolkes som HTML.
local HTML_ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&#x27;" }
local function tone_html(text, tone, dot)
    local body = text:gsub("[&<>\"']", HTML_ESCAPES):gsub("\n", "<br>")
    return '<span style="color:' .. M.TONE_HEX[tone] .. '">' .. (dot and "● " or "") .. body .. "</span>"
end

-- Kolonner i forhåndsvisningen
local COL_NAME, COL_COLOR, COL_TIME, COL_FRAME, COL_STATUS = 0, 1, 2, 3, 4

local function swatch_css(name, active)
    return "QPushButton { background-color: " .. M.COLOR_HEX[name] .. "; border: 2px solid "
        .. (active and "#ffffff" or "#16171b") .. "; border-radius: 5px; padding: 0; min-width: 16px; min-height: 16px; }"
        .. " QPushButton:hover { border-color: " .. (active and "#ffffff" or "#8b8f99") .. "; }"
end

-- Knapper for alle markørfargene. ID-en er prefiks + fargenavn.
local function swatches(ui, prefix, first, last)
    local out = {}
    for i = first, last do
        local name = M.MARKER_COLORS[i][1]
        out[#out + 1] = ui:Button({ ID = prefix .. name, Text = "", Weight = 0, ToolTip = name,
            MinimumSize = { 20, 20 }, MaximumSize = { 20, 20 }, StyleSheet = swatch_css(name, false) })
    end
    return out
end

local function build_window(ui, disp)
    local right = { AlignRight = true, AlignVCenter = true }
    local left = { AlignLeft = true, AlignVCenter = true }
    local header = ui:HGroup({ Weight = 0, Spacing = 10 }, {
        ui:Label({ ID = "TitleLabel", Text = "MarkerPull", Weight = 0,
            StyleSheet = "color: #ffffff; font-size: 24px; font-weight: 600;" }),
        ui:Label({ ID = "ContextLabel", Text = "", Weight = 1, StyleSheet = CSS_MUTED, Alignment = left }),
        ui:Label({ ID = "EnvLabel", Text = "", Weight = 1, Alignment = right }),
        ui:Button({ ID = "DetailsBtn", Text = "Detaljer", Weight = 0, StyleSheet = CSS_BUTTON }),
    })
    local files = ui:VGroup({ Weight = 38, Spacing = 8 }, {
        ui:HGroup({ Weight = 0 }, {
            ui:Label({ ID = "FilesHeader", Text = "WAV-filer", Weight = 1, StyleSheet = CSS_HEADING }),
            ui:Label({ ID = "FilesCount", Text = "", Weight = 1, StyleSheet = CSS_MUTED, Alignment = right }),
        }),
        ui:Tree({ ID = "FileList", Weight = 1, RootIsDecorated = false, UniformRowHeights = true,
            SortingEnabled = false, StyleSheet = CSS_TREE, MinimumSize = { 280, 160 },
            Events = { ItemClicked = true } }),
        ui:HGroup({ Weight = 0, Spacing = 8 }, {
            ui:Button({ ID = "SelectAllBtn", Text = "Fjern alle", Weight = 1, StyleSheet = CSS_BUTTON }),
            ui:Button({ ID = "RefreshBtn", Text = "Oppdater", Weight = 1, StyleSheet = CSS_BUTTON,
                ToolTip = "Les tidslinjen på nytt og lag ny forhåndsvisning" }),
        }),
    })
    local color_buttons = swatches(ui, "All", 1, #M.MARKER_COLORS)
    table.insert(color_buttons, 1, ui:Label({ ID = "ColorLabel", Text = "Farge på alle", Weight = 1,
        StyleSheet = CSS_MUTED, Alignment = left }))
    local color_row = ui:HGroup({ ID = "ColorRow", Weight = 0, Spacing = 4 }, color_buttons)
    local preview = ui:VGroup({ Weight = 62, Spacing = 8 }, {
        ui:HGroup({ Weight = 0 }, {
            ui:Label({ ID = "PreviewHeader", Text = "Forhåndsvisning", Weight = 1, StyleSheet = CSS_HEADING }),
            ui:Label({ ID = "PreviewCount", Text = "", Weight = 1, StyleSheet = CSS_MUTED, Alignment = right }),
        }),
        color_row,
        ui:Tree({ ID = "PreviewList", Weight = 1, RootIsDecorated = true, UniformRowHeights = true,
            SortingEnabled = false, StyleSheet = CSS_TREE, MinimumSize = { 420, 160 },
            Events = { ItemClicked = true } }),
        ui:CheckBox({ ID = "InstancesChk", Weight = 0, Text = "Også klipp som allerede ligger på tidslinjen" }),
        ui:Label({ ID = "InstancesHint", Text = INSTANCES_HINT, Weight = 0, WordWrap = true, StyleSheet = CSS_MUTED }),
    })
    local footer = ui:HGroup({ Weight = 0, Spacing = 12 }, {
        ui:Label({ ID = "StatusText", Text = "", Weight = 1, WordWrap = true, MinimumSize = { 200, 40 },
            Alignment = left }),
        ui:Button({ ID = "ImportBtn", Text = "Importer", Weight = 0, StyleSheet = CSS_PRIMARY,
            MinimumSize = { 200, 38 } }),
    })
    local dlg = disp:AddWindow({ WindowTitle = "MarkerPull " .. M.VERSION, ID = "MarkerPullWin",
        Geometry = { 100, 100, 1000, 640 }, StyleSheet = CSS_WINDOW, Margin = 14 }, {
        ui:VGroup({ ID = "root", Spacing = 12, Weight = 1 }, {
            header,
            ui:HGroup({ Weight = 1, Spacing = 16 }, { files, preview }),
            ui:TextEdit({ ID = "DetailsText", Weight = 0, ReadOnly = true, Hidden = true,
                MinimumSize = { 200, 130 }, MaximumSize = { 16777215, 130 }, StyleSheet = CSS_DETAILS, Text = "" }),
            footer,
        }),
    })
    local itm = dlg:GetItems()

    local function setup_tree(tree, headers, widths)
        tree.ColumnCount = #headers
        local hdr = tree:NewItem()
        for i, h in ipairs(headers) do hdr.Text[i - 1] = h end
        tree:SetHeaderItem(hdr)
        for i, w in ipairs(widths) do tree.ColumnWidth[i - 1] = w end
    end
    setup_tree(itm.FileList, { "Valgt", "Fil", "Cues" }, { 62, 220, 50 })
    setup_tree(itm.PreviewList, { "Markør", "Farge", "Tid", "Frame", "Status" }, { 220, 50, 95, 65, 140 })
    return dlg, itm
end

function M.run_ui(resolve, fu, bmd_mod)
    local ui = fu.UIManager
    local disp = bmd_mod.UIDispatcher(ui)
    local cache = M.new_cache()
    local dlg, itm = build_window(ui, disp)
    local files_tree, preview_tree = itm.FileList, itm.PreviewList
    -- Tilstand. `selected` er en mengde og er fasit for avkrysningene.
    local busy_now, redraw, details_open = false, false, false
    local snap, plan, problem, report_text = nil, nil, nil, ""
    local files, rows, selected = {}, {}, {}
    -- {key, item, visible, id, items, painted, candidates} i samme rekkefølge som i treet
    local shown = {}
    local groups_built = 0
    -- Fargevalg varer så lenge vinduet er åpent: én felles farge og unntak per markør.
    local common_color, own_colors = M.DEFAULT_COLOR, {}
    local active_swatch = nil
    local picker, picker_target, picker_active = nil, nil, nil

    local function selected_count()
        local n = 0
        for _ in pairs(selected) do n = n + 1 end
        return n
    end

    local function select_all_files()
        selected = {}
        for _, p in ipairs(files) do selected[p] = true end
    end

    -- ---- visning ----

    local function set_status(text, tone)
        itm.StatusText.Text = tone_html(text, tone or "muted")
    end

    local function set_actions_enabled(enabled)
        itm.RefreshBtn.Enabled = enabled
        itm.SelectAllBtn.Enabled = enabled
        itm.InstancesChk.Enabled = enabled
        local ready = plan ~= nil and not plan.consumed and M.write_allowed(plan)
        itm.ImportBtn.Enabled = enabled and ready
        itm.ImportBtn.Text = ready and ("Importer " .. M.count_text(M.pending_count(plan))) or "Importer"
    end

    local function show_details(visible)
        if details_open == visible then return end
        details_open = visible
        itm.DetailsText.Hidden = not visible
        itm.DetailsBtn.Text = visible and "Skjul detaljer" or "Detaljer"
        dlg:RecalcLayout()
    end

    local function render_details()
        local text = M.environment_details(snap)
        itm.DetailsText.PlainText = report_text ~= "" and (report_text .. "\n\n" .. text) or text
    end

    local function render_header()
        itm.ContextLabel.Text = tone_html(snap.ok and (tostring(snap.project_name) .. "  ›  "
            .. tostring(snap.timeline_name)) or "", "muted")
        local badge, tone, new_problem = M.environment_badge(snap)
        itm.EnvLabel.Text = tone_html(badge, tone, true)
        render_details()
        -- Åpnes av seg selv én gang per problem, så brukeren kan lukke panelet igjen.
        if new_problem ~= problem then
            problem = new_problem
            if problem == "mapping_unverified" then show_details(true) end
        end
    end

    -- Tilstanden er fasit; Qt kan ha endret avkrysningen selv ved klikk.
    local function render_selection()
        for i, row in ipairs(rows) do
            row.CheckState[0] = selected[files[i]] and "Checked" or "Unchecked"
        end
        local total, chosen = #files, selected_count()
        itm.FilesCount.Text = total > 0 and (chosen .. " av " .. total .. " valgt") or ""
        itm.SelectAllBtn.Text = (total > 0 and chosen == total) and "Fjern alle" or "Velg alle"
    end

    local function render_files()
        files_tree:Clear()
        rows = {}
        local copies = {}
        for _, p in ipairs(files) do copies[basename(p)] = (copies[basename(p)] or 0) + 1 end
        for i, path in ipairs(files) do
            local row = files_tree:NewItem()
            local name = basename(path)
            if copies[name] > 1 then name = name .. "  (" .. basename(dirname(path)) .. ")" end
            local res = cache.get(path)
            row.Text[0] = tostring(i)
            row.Text[1] = name
            row.Text[2] = M.result_summary(res)
            local targets, instances = M.targets_for(snap, path), 0
            for _, t in ipairs(targets) do instances = instances + #t.instances end
            row.ToolTip[1] = path .. "\n" .. #targets .. " Media Pool-klipp, " .. instances .. " på tidslinjen"
            if res.status ~= "ok" then
                local color = M.TONE_RGBA[res.status == "no_cues" and "muted" or "error"]
                row.TextColor[1] = color
                row.TextColor[2] = color
                row.ToolTip[2] = M.reason_text(res.status, res.detail)
            end
            files_tree:AddTopLevelItem(row)
            rows[i] = row
        end
        render_selection()
    end

    local function clear_preview()
        preview_tree:Clear()
        shown = {}
        itm.PreviewCount.Text = ""
    end

    -- Lag radene for ett mål. Returnerer (overskrift, notatrad | nil, markørrader).
    local function build_group(group, id)
        local head = preview_tree:NewItem()
        local note
        if group.note then
            note = preview_tree:NewItem()
            note.Text[COL_NAME] = group.note
            note.TextColor[COL_NAME] = M.TONE_RGBA[group.tone]
            note.ToolTip[COL_NAME] = group.note
            head:AddChild(note)
        end
        local items = {}
        for i, r in ipairs(group.rows) do
            local item = preview_tree:NewItem()
            local text = item.Text
            if r[1] ~= "" then text[COL_NAME] = r[1] end
            text[COL_TIME] = r[2]
            if r[3] ~= "" then text[COL_FRAME] = r[3] end
            text[COL_STATUS] = "● " .. r[4]
            item.TextColor[COL_STATUS] = M.TONE_RGBA[r[5]]
            if r[6] ~= "" then item.ToolTip[COL_STATUS] = r[6] end
            item.WhatsThis[0] = id .. ":" .. i -- usynlig; kobler et klikk til riktig markør
            head:AddChild(item)
            items[i] = item
        end
        head.Text[COL_NAME] = group.title
        head.Text[COL_STATUS] = group.status
        head.TextColor[COL_STATUS] = M.TONE_RGBA[group.tone]
        head.ToolTip[COL_NAME] = group.tooltip
        return head, note, items
    end

    -- Oppdater bare fargerutene som faktisk er endret.
    local function paint_colors()
        for _, entry in ipairs(shown) do
            if entry.visible then
                for i, cand in ipairs(entry.candidates) do
                    local look = (M.shown_color(cand) or "") .. (cand.status == "pending" and "+" or "")
                    if entry.painted[i] ~= look then
                        local name, item = M.shown_color(cand), entry.items[i]
                        if name then
                            item.Text[COL_COLOR] = "■"
                            item.TextColor[COL_COLOR] = M.COLOR_RGBA[name]
                            item.ToolTip[COL_COLOR] = name .. (cand.status == "pending" and ". Klikk for å velge farge." or "")
                        elseif entry.painted[i] then
                            item.Text[COL_COLOR] = ""
                            item.ToolTip[COL_COLOR] = ""
                        end
                        entry.painted[i] = look
                    end
                end
            end
        end
    end

    local function color_key(tp, cand)
        return tp.kind .. "\31" .. tp.target_id .. "\31" .. cand.tag
    end

    -- Legg fargevalgene inn i planen, vis dem, og marker fellesfargen hvis alle er like.
    local function apply_colors(for_plan)
        local first, mixed = nil, false
        for _, tp in ipairs(for_plan.targets) do
            for _, cand in ipairs(tp.candidates) do
                if cand.status == "pending" then
                    cand.color = own_colors[color_key(tp, cand)] or common_color
                    first = first or cand.color
                    mixed = mixed or cand.color ~= first
                end
            end
        end
        paint_colors()
        local active = not mixed and (first or common_color) or nil
        if active ~= active_swatch then
            if active_swatch then itm["All" .. active_swatch].StyleSheet = swatch_css(active_swatch, false) end
            if active then itm["All" .. active].StyleSheet = swatch_css(active, true) end
            active_swatch = active
        end
    end

    -- Gjenbruk uendrede mål i stedet for full ombygging. Skjulte mål beholdes i treet.
    -- Returnerer false hvis treet ikke støtter innsetting på plass.
    local function sync_preview(wanted)
        local keys = {}
        for _, w in ipairs(wanted) do keys[w.key] = true end
        for _, entry in ipairs(shown) do
            if entry.visible and not keys[entry.key] then
                entry.item.Hidden = true
                entry.visible = false
            end
        end
        local position = 1
        for _, w in ipairs(wanted) do
            local index
            for i, e in ipairs(shown) do
                if e.key == w.key then index = i; break end
            end
            if not index then
                groups_built = groups_built + 1
                local head, note, items = build_group(w.group, groups_built)
                if position > #shown then
                    preview_tree:AddTopLevelItem(head)
                elseif not pcall(function() preview_tree:InsertTopLevelItem(position - 1, head) end) then
                    return false
                end
                head.Expanded = true
                -- Bare utseende: lar årsaksteksten gå over alle kolonnene.
                if note then pcall(function() note.FirstColumnSpanned = true end) end
                table.insert(shown, position, { key = w.key, item = head, visible = true,
                    id = groups_built, items = items, painted = {} })
                index = position
            elseif not shown[index].visible then
                shown[index].item.Hidden = false
                shown[index].visible = true
            end
            shown[index].candidates = w.group.candidates
            position = index + 1
        end
        return true
    end

    local function render_preview(for_plan)
        local wanted, copies = {}, {}
        for i, group in ipairs(M.preview_groups(for_plan)) do
            local parts = { group.title, group.status, group.tone, group.tooltip, group.note or "" }
            for _, r in ipairs(group.rows) do parts[#parts + 1] = table.concat(r, "\31") end
            local key = table.concat(parts, "\30")
            copies[key] = (copies[key] or 0) + 1
            wanted[i] = { key = key .. "\29" .. copies[key], group = group }
        end
        if not sync_preview(wanted) then
            preview_tree:Clear()
            shown = {}
            sync_preview(wanted)
        end
    end

    -- ---- arbeid ----

    -- Skrivefri. Bygger plan fra den ferske skanningen i `snap`.
    local function make_preview()
        local new_plan = M.build_plan(snap, cache, selected, truthy(itm.InstancesChk.Checked))
        render_preview(new_plan)
        apply_colors(new_plan)
        plan = new_plan
        itm.PreviewCount.Text = M.write_allowed(plan) and (M.pending_count(plan) .. " klare") or ""
        set_status(M.status_summary(plan))
    end

    -- Alle handlinger går gjennom denne: sperre mot reentrans, og alltid frigjøring.
    local function busy(fn)
        return function(ev)
            if busy_now then
                redraw = true
                return
            end
            busy_now = true
            local ok, err = pcall(function()
                set_actions_enabled(false)
                fn(ev)
            end)
            if not ok then
                plan = nil
                print("[MarkerPull] Uventet feil: " .. tostring(err))
                pcall(function()
                    clear_preview()
                    set_status("Uventet feil: " .. tostring(err), "error")
                end)
            end
            if redraw then
                redraw = false
                pcall(render_selection)
            end
            busy_now = false
            set_actions_enabled(true)
        end
    end

    local function current_files()
        return snap.ok and M.snapshot_files(snap) or {}
    end

    local function files_changed(new)
        if #new ~= #files then return true end
        for i, p in ipairs(new) do if p ~= files[i] then return true end end
        return false
    end

    local function do_refresh()
        plan = nil
        clear_preview()
        report_text = ""
        snap = M.scan_context(resolve)
        local new = current_files()
        if files_changed(new) then
            files = new
            select_all_files()
        end
        render_header()
        render_files()
        make_preview()
    end

    -- Ny forhåndsvisning etter endret utvalg, alltid fra en fersk skanning.
    local function update_preview()
        plan = nil
        report_text = ""
        snap = M.scan_context(resolve)
        render_header()
        if files_changed(M.snapshot_files(snap)) then
            clear_preview()
            set_status("Tidslinjen er endret. Trykk Oppdater.", "warn")
            return
        end
        make_preview()
    end

    local function on_file_clicked(ev)
        local ok, index = pcall(function() return tonumber(tostring(ev.item.Text[0])) end)
        local path = ok and index and files[index]
        if not path then
            render_selection()
            plan = nil
            set_status("Fant ikke filen i listen. Trykk Oppdater.", "warn")
            return
        end
        selected[path] = not selected[path] or nil
        render_selection()
        update_preview()
    end

    local function do_select_all()
        if selected_count() == #files then selected = {} else select_all_files() end
        render_selection()
        update_preview()
    end

    local function do_import()
        local current = plan
        plan = nil -- ugyldiggjør før bruk; et køet klikk finner ingen plan
        if not current then
            set_status(M.reason_text("preview_used") .. " Trykk Oppdater.", "warn")
            return
        end
        local report = M.execute_plan(current, resolve)
        report_text = M.describe_report(report)
        render_details()
        if report.refused then
            clear_preview()
            set_status(report_text .. " Trykk Oppdater.", "warn")
            return
        end
        render_preview(current) -- viser utfallet per markør
        paint_colors()
        local totals = M.report_totals(report)
        local trouble = report.aborted ~= nil or totals.rejected + totals.uncertain + totals.unprocessed > 0
        set_status(report_text:match("^[^\n]*") .. "\nTrykk Oppdater før en ny import.", trouble and "warn" or "ok")
        itm.PreviewCount.Text = totals.created .. " opprettet"
        if trouble then show_details(true) end
    end

    -- ---- farger ----

    -- Gjelder nye markører. Farger på markører som finnes i Resolve endres aldri.
    local function choose_common_color(name)
        common_color, own_colors = name, {}
        if plan then apply_colors(plan) end
        if not plan or M.pending_count(plan) == 0 then
            set_status("Fargen gjelder nye markører. Markører som allerede finnes, endres ikke.", "muted")
            if active_swatch ~= name then
                if active_swatch then itm["All" .. active_swatch].StyleSheet = swatch_css(active_swatch, false) end
                itm["All" .. name].StyleSheet = swatch_css(name, true)
                active_swatch = name
            end
        end
    end

    -- Finn (mål, kandidat) i gjeldende plan. nil når raden ikke er en ny markør.
    local function pending_candidate(row_id)
        local id, index = tostring(row_id):match("^(%d+):(%d+)$")
        if not plan or not id then return nil end
        for _, entry in ipairs(shown) do
            if entry.visible and entry.id == tonumber(id) then
                local cand = entry.candidates[tonumber(index)]
                if not cand or cand.status ~= "pending" then return nil end
                for _, tp in ipairs(plan.targets) do
                    if tp.candidates == entry.candidates then return tp, cand end
                end
            end
        end
        return nil
    end

    local function choose_own_color(name)
        local tp, cand = pending_candidate(picker_target)
        picker_target = nil
        if not cand then return end
        own_colors[color_key(tp, cand)] = name
        apply_colors(plan)
    end

    local function close_picker()
        if picker then pcall(function() picker:Hide() end) end
    end

    local function build_picker()
        local n = #M.MARKER_COLORS
        picker = disp:AddWindow({ ID = "ColorWin", WindowTitle = "Farge", Geometry = { 0, 0, 212, 64 },
            WindowFlags = { Popup = true, FramelessWindowHint = true },
            StyleSheet = CSS_WINDOW, Margin = 8 }, {
            ui:VGroup({ Spacing = 4 }, {
                ui:HGroup({ Weight = 0, Spacing = 4 }, swatches(ui, "One", 1, n / 2)),
                ui:HGroup({ Weight = 0, Spacing = 4 }, swatches(ui, "One", n / 2 + 1, n)),
            }),
        })
        for _, c in ipairs(M.MARKER_COLORS) do
            local pick = busy(function() choose_own_color(c[1]) end)
            picker.On["One" .. c[1]].Clicked = function(ev)
                close_picker()
                pick(ev)
            end
        end
    end

    -- Rett under fargeruten som ble klikket. Uten posisjon brukes vinduets øvre del.
    local function picker_position(item)
        local win = dlg.Geometry
        local x, y = win[1] + win[3] / 2, win[2] + 160
        pcall(function()
            local origin, row = preview_tree:MapToGlobal({ 0, 0 }), preview_tree:VisualItemRect(item)
            local top = origin[2] + 32 + row[2] -- 32: kolonneoverskriften
            local below = top + row[4]
            -- Nederst i vinduet åpnes paletten over raden i stedet.
            if below + 70 > win[2] + win[4] then below = top - 66 end
            x, y = origin[1] + preview_tree.ColumnWidth[COL_NAME], below
        end)
        return { floor(x), floor(y) }
    end

    local function on_preview_clicked(ev)
        if busy_now or ev.column ~= COL_COLOR then return end
        local row_id = ev.item.WhatsThis[0]
        local _, cand = pending_candidate(row_id)
        if not cand then return end
        if not picker then build_picker() end
        picker_target = row_id
        if picker_active ~= cand.color then
            local buttons = picker:GetItems()
            if picker_active then buttons["One" .. picker_active].StyleSheet = swatch_css(picker_active, false) end
            buttons["One" .. cand.color].StyleSheet = swatch_css(cand.color, true)
            picker_active = cand.color
        end
        picker:Move(picker_position(ev.item))
        picker:Show()
    end

    for _, c in ipairs(M.MARKER_COLORS) do
        dlg.On["All" .. c[1]].Clicked = busy(function() choose_common_color(c[1]) end)
    end
    dlg.On.PreviewList.ItemClicked = on_preview_clicked

    dlg.On.MarkerPullWin.Close = function() disp:ExitLoop() end
    dlg.On.RefreshBtn.Clicked = busy(do_refresh)
    dlg.On.SelectAllBtn.Clicked = busy(do_select_all)
    dlg.On.ImportBtn.Clicked = busy(do_import)
    dlg.On.InstancesChk.Clicked = busy(update_preview)
    dlg.On.FileList.ItemClicked = busy(on_file_clicked)
    dlg.On.DetailsBtn.Clicked = function() show_details(not details_open) end

    busy(do_refresh)()
    dlg:RecalcLayout()
    dlg:Show()
    disp:RunLoop()
    close_picker()
    dlg:Hide()
end

function M.show_message(fu, bmd_mod, message, title, ask)
    local ui = fu.UIManager
    local disp = bmd_mod.UIDispatcher(ui)
    local answer = false
    local buttons = {}
    if ask then
        buttons[1] = ui:Button({ ID = "CancelBtn", Text = "Avbryt", Weight = 0, StyleSheet = CSS_BUTTON })
    end
    buttons[#buttons + 1] = ui:Button({ ID = "OkBtn", Text = ask and "Åpne likevel" or "OK", Weight = 0,
        StyleSheet = CSS_BUTTON })
    local dlg = disp:AddWindow({ WindowTitle = title or "MarkerPull", ID = "MsgWin",
        Geometry = { 120, 120, 440, 140 }, StyleSheet = CSS_WINDOW, Margin = 14 }, {
        ui:VGroup({ Spacing = 8 }, {
            ui:Label({ Text = message, WordWrap = true }),
            ui:HGroup({ Weight = 0 }, buttons),
        }),
    })
    dlg.On.MsgWin.Close = function() disp:ExitLoop() end
    dlg.On.OkBtn.Clicked = function()
        answer = true
        disp:ExitLoop()
    end
    if ask then dlg.On.CancelBtn.Clicked = function() disp:ExitLoop() end end
    dlg:Show()
    disp:RunLoop()
    dlg:Hide()
    return answer
end

-- ---------------------------------------------------------------------------
-- Oppstart
-- ---------------------------------------------------------------------------

-- Lua-verten kan tilby Resolve på flere måter avhengig av hvor scriptet startes.
-- Navnene slås opp direkte, ikke via _G: Resolve gir hvert script sitt eget miljø.
local function find_resolve()
    local ways = {
        function() return resolve end,
        function() return Resolve() end,
        function() return bmd.scriptapp("Resolve") end,
        function() return (app or fu or fusion):GetResolve() end,
    }
    for _, way in ipairs(ways) do
        local ok, r = pcall(way)
        if ok and r then return r end
    end
    return nil
end

function M.run_in_resolve(fu, bmd_mod, resolve)
    print("[MarkerPull] " .. M.VERSION .. " runtime: " .. M.runtime_text())
    if not resolve then
        M.show_message(fu, bmd_mod, M.reason_text("no_resolve"), "MarkerPull: feil")
        return
    end
    -- Sperre mot samtidige dialoger der verten tillater det (Fusion GetData/SetData).
    local lock_ok, existing = call(fu, "GetData", DIALOG_LOCK_KEY)
    if lock_ok and truthy(existing) then
        if not M.show_message(fu, bmd_mod, "Et annet MarkerPull-vindu ser ut til å være åpent. "
            .. "Hvis det ble lukket uventet kan du åpne likevel.", "MarkerPull", true) then
            return
        end
    end
    call(fu, "SetData", DIALOG_LOCK_KEY, tostring(os.time()))
    local ok, err = pcall(M.run_ui, resolve, fu, bmd_mod)
    call(fu, "SetData", DIALOG_LOCK_KEY, nil)
    if not ok then error(err, 0) end
end

local function print_wav(path, cache)
    local res = cache.get(path)
    print("  - " .. basename(path) .. "  (" .. path .. ")  status=" .. res.status
        .. (res.detail and ("  " .. res.detail) or ""))
    for _, c in ipairs(res.cues) do
        print(fmt("      cue id=%.0f off=%.0f sr=%.0f t=%s label='%s' (%s)", c.cue_id, c.sample_offset,
            c.sample_rate, M.format_seconds(c.sample_offset, c.sample_rate), c.label, c.label_source))
    end
end

function M.cli_main(args, resolve_fn)
    print("[MarkerPull] " .. M.VERSION .. " runtime: " .. M.runtime_text())
    local cache = M.new_cache()
    if args[1] == "--read-wav" then
        for i = 2, #args do print_wav(args[i], cache) end
        return 0
    end
    if args[1] and args[1] ~= "--diagnose" then
        print("Bruk: MarkerPull.lua [--diagnose | --read-wav FIL ...]")
        return 2
    end
    local snap = M.scan_context(resolve_fn())
    if not snap.ok then
        print("[MarkerPull] " .. M.reason_text(snap.reason))
        return 1
    end
    print("[MarkerPull] Prosjekt: " .. tostring(snap.project_name) .. "   Tidslinje: " .. tostring(snap.timeline_name))
    print("[MarkerPull] " .. M.environment_details(snap))
    local selected = {}
    for _, p in ipairs(M.snapshot_files(snap)) do
        print_wav(p, cache)
        selected[p] = true
    end
    for _, g in ipairs(M.preview_groups(M.build_plan(snap, cache, selected, true))) do
        print("    " .. g.title .. " | " .. g.status .. (g.note and (" | " .. g.note) or ""))
        for _, r in ipairs(g.rows) do
            print("        " .. table.concat({ r[1], r[2], r[3], r[4] .. (r[6] ~= "" and (" (" .. r[6] .. ")") or "") }, " | "))
        end
    end
    print("[MarkerPull] Diagnostikk er skrivefri. Ingen markører er endret.")
    return 0
end

if MARKERPULL_TEST or os.getenv("MARKERPULL_TEST") == "1" then return M end

do
    local args = arg or {}
    local host = fusion or fu
    local app_resolve
    if not host and not args[1] then
        -- Startet utenfor menyen uten argumenter: bruk Fusion fra en åpen Resolve hvis den finnes.
        app_resolve = find_resolve()
        host = value(app_resolve, "Fusion")
    end
    if host then
        local ok, err = pcall(M.run_in_resolve, host, bmd, app_resolve or find_resolve())
        if not ok then
            print("[MarkerPull] FEIL: " .. tostring(err))
            pcall(M.show_message, host, bmd, "Uventet feil: " .. tostring(err), "MarkerPull: feil")
        end
    else
        M.cli_main(args, find_resolve)
    end
end
]=]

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
