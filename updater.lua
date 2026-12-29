-- Auto-updater: checks GitHub for a newer version and downloads the changed files.
-- Never touches config.lua, data/ or html/img/ (your settings, catalog and logo).

local cfg = Config.Updater or {}
if cfg.enabled == false then return end

local REPO = cfg.repo or 'NovaRP-franky/fivem-universal-dealership'
local BRANCH = cfg.branch or 'main'
local EVERY = (cfg.checkEveryMinutes or 360) * 60 * 1000
local AUTO_RESTART = cfg.autoRestart ~= false
local RES = GetCurrentResourceName()
local RAW = ('https://raw.githubusercontent.com/%s/%s/'):format(REPO, BRANCH)

local PROTECTED = { 'config.lua', 'data/', 'html/img/', '.git', '.github/' }

local function protected(path)
    for _, p in ipairs(PROTECTED) do
        if path == p or path:sub(1, #p) == p then return true end
    end
    return false
end

local function log(msg) print(('[universal_dealership] updater: %s'):format(msg)) end

local function get(url)
    local p = promise.new()
    PerformHttpRequest(url, function(code, body)
        p:resolve({ code = code, body = body })
    end, 'GET', '', { ['User-Agent'] = 'universal_dealership-updater' })
    return Citizen.Await(p)
end

local function parseVersion(v)
    local a, b, c = tostring(v or ''):match('(%d+)%.?(%d*)%.?(%d*)')
    return { tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0 }
end

local function isNewer(remote, current)
    local r, c = parseVersion(remote), parseVersion(current)
    for i = 1, 3 do
        if r[i] ~= c[i] then return r[i] > c[i] end
    end
    return false
end

local checking = false

local function check()
    if checking then return end
    checking = true
    local ok, err = pcall(function()
        local current = GetResourceMetadata(RES, 'version', 0) or '0.0.0'
        local manifest = get(RAW .. 'fxmanifest.lua')
        if manifest.code ~= 200 then return log(('could not reach GitHub (HTTP %s)'):format(manifest.code)) end

        local remote = manifest.body:match("version%s+['\"]([^'\"]+)['\"]")
        if not remote or not isNewer(remote, current) then
            return log(('up to date (v%s)'):format(current))
        end
        log(('new version found: v%s (installed v%s), downloading...'):format(remote, current))

        local tree = get(('https://api.github.com/repos/%s/git/trees/%s?recursive=1'):format(REPO, BRANCH))
        if tree.code ~= 200 then return log(('could not list files (HTTP %s)'):format(tree.code)) end
        local list = json.decode(tree.body)

        -- download everything first so a failed download never leaves a half-updated resource
        local downloads = {}
        for _, item in ipairs(list.tree or {}) do
            if item.type == 'blob' and not protected(item.path) then
                local file = get(RAW .. item.path)
                if file.code ~= 200 then
                    return log(('download failed for %s (HTTP %s), update cancelled'):format(item.path, file.code))
                end
                downloads[#downloads + 1] = { path = item.path, body = file.body }
            end
        end

        for _, f in ipairs(downloads) do
            if not SaveResourceFile(RES, f.path, f.body, #f.body) then
                return log(('could not write %s, update stopped'):format(f.path))
            end
        end
        log(('updated to v%s (%d files)'):format(remote, #downloads))

        if AUTO_RESTART then
            log('restarting resource in 10 seconds...')
            SetTimeout(10000, function() ExecuteCommand(('ensure %s'):format(RES)) end)
        else
            log('restart the resource to apply the update: ensure ' .. RES)
        end
    end)
    if not ok then log('error: ' .. tostring(err)) end
    checking = false
end

CreateThread(function()
    Wait(15000) -- let the server finish starting
    while true do
        check()
        Wait(EVERY)
    end
end)

RegisterCommand('dealerupdate', function(src)
    if src ~= 0 then return end -- console only
    check()
end, true)
