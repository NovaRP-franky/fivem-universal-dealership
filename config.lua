Config = {}

-- 'auto' detects qbx_core, qb-core, es_extended, otherwise standalone.
-- Or force one of: 'qbox', 'qb', 'esx', 'standalone'
Config.Framework = 'auto'

-- Which account to charge: 'cash' or 'bank' (standalone uses its own balance)
Config.Account = 'bank'
Config.StandaloneStartingBalance = 100000

-- Auto-updater: checks the GitHub repo for a newer version (on start and every few hours),
-- downloads new files and restarts the resource. Your config.lua, data/ and html/img/ are never overwritten.
Config.Updater = {
    enabled = true,
    repo = 'NovaRP-franky/fivem-universal-dealership',
    branch = 'main',
    checkEveryMinutes = 360,
    autoRestart = true,
}

-- Store the vehicle catalog in MySQL (needs oxmysql). The table is created
-- automatically. If oxmysql is missing, data/vehicles.json is used instead.
Config.Database = {
    enabled = true,
    table = 'udealer_vehicles',
}

-- Who can use the in-game vehicle manager (/dealeradmin).
-- Grant with:  add_ace group.admin udealer.admin allow   (server.cfg)
Config.AdminAce = 'udealer.admin'
Config.AdminCommand = 'dealeradmin'
-- Extra admins by identifier (works without touching server.cfg), e.g. { 'license:abc123...', 'fivem:1234567' }
Config.AdminIdentifiers = {}

-- Branding: shown in the shop UI and on the map blip.
Config.Branding = {
    name = 'Premium Deluxe Motorsport',
    -- Logo: put your image in html/img/ and set e.g. 'img/logo.png',
    -- or use a direct image URL ('https://...'). Leave '' to show the emoji below.
    logo = '',
    icon = '🏎',               -- shown when no logo is set
    accent = '#4f8cff',        -- UI colors (any CSS color)
    accent2 = '#7b5cff',
}

Config.Dealership = {
    coords = vec3(-56.79, -1097.0, 26.42),    -- where players press E
    spawn = vec4(-47.5, -1097.5, 26.4, 70.0), -- purchased vehicle spawn
    blip = { sprite = 225, color = 3, scale = 0.8 },
}

Config.TestDrive = {
    enabled = true,
    seconds = 60,
    spawn = vec4(-47.5, -1097.5, 26.4, 70.0),
}

-- Starter catalog, only used the first time (before data/vehicles.json exists).
-- After that, add/edit/remove cars in-game with /dealeradmin.
Config.Vehicles = {
    { category = 'Compacts', model = 'blista',    label = 'Dinka Blista',        price = 15000 },
    { category = 'Sedans',   model = 'schafter2', label = 'Benefactor Schafter', price = 45000 },
    { category = 'Sports',   model = 'jester',    label = 'Dinka Jester',        price = 120000 },
    { category = 'Super',    model = 'adder',     label = 'Truffade Adder',      price = 1000000 },
    { category = 'SUVs',     model = 'baller',    label = 'Gallivanter Baller',  price = 90000 },
    { category = 'Muscle',   model = 'dominator', label = 'Vapid Dominator',     price = 65000 },
    { category = 'Bikes',    model = 'bati',      label = 'Pegassi Bati 801',    price = 25000 },
}
