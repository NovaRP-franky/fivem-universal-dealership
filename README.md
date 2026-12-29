# Universal Dealership (FiveM)

A framework-agnostic car dealership for FiveM with an in-game vehicle manager.
Works with **QBox**, **QBCore**, **ESX**, or **standalone** (auto-detected).

## Features
- Walk up to the dealership blip, press **E**, browse by category, **buy** or **test drive**.
- Admins add / edit / remove cars **in-game** with `/dealeradmin` (no file editing, no restart).
- Catalog saved to `data/vehicles.json`; changes sync live to all players.
- Server-side pricing and money checks, automatic refund if saving the vehicle fails.
- Purchased cars are saved to your framework's owned-vehicles table.

## Requirements
- A FiveM server (FXServer) with game build supporting `cerulean` manifests / Lua 5.4.
- **[oxmysql](https://github.com/overextended/oxmysql)** for QBCore, QBox and ESX (running, with a working database connection).
- Standalone mode needs no database (see below).

## Installation
1. Copy the `universal_dealership` folder into your server's `resources` folder
   (e.g. `resources/[local]/universal_dealership`).
2. Make sure `oxmysql` starts **before** this resource. Add to `server.cfg`:
   ```cfg
   ensure oxmysql
   # ...your framework (qb-core / qbx_core / es_extended) here...
   ensure universal_dealership
   ```
3. Give yourself admin access to the in-game manager. Add to `server.cfg`:
   ```cfg
   add_ace group.admin udealer.admin allow
   add_principal identifier.license:YOUR_LICENSE_HERE group.admin
   ```
   (If you already have an admin group, just add the `add_ace` line for it.
   The permission name is set by `Config.AdminAce`.)
4. Restart the server (or run `refresh` then `ensure universal_dealership` in the console).
5. Join the game, go to the blip near **Premium Deluxe Motorsport** (Los Santos, Pillbox/Legion area) and press **E**.

### Standalone (no framework / no database)
No changes needed. If no framework is detected, players get a starting balance
(`Config.StandaloneStartingBalance`) and owned cars are
stored in server key-value storage. Other scripts can read a player's cars with:
```lua
local cars = exports.universal_dealership:GetOwnedVehicles(source)
```

## Database tables
Nothing to import manually. The script creates its own table on first start (`install.sql` is included if you'd rather run it yourself in HeidiSQL/phpMyAdmin) and uses the
tables your framework already has:

| Table | Purpose |
|---|---|
| `udealer_vehicles` | The dealership catalog (created automatically; model, label, category, price). On first run it's filled from `data/vehicles.json` or the starter list in `config.lua`. |
| `player_vehicles` (QBCore / QBox) | Purchased cars: license, citizenid, vehicle, hash, mods, plate, garage, state |
| `owned_vehicles` (ESX) | Purchased cars: owner, plate, vehicle, stored |

The MySQL connection is whatever `oxmysql` is configured with (`mysql_connection_string` in `server.cfg`).
Set `Config.Database.enabled = false` to keep the catalog in `data/vehicles.json` instead; this is also the
automatic fallback if `oxmysql` isn't running (the console prints which one was used).
If your server uses a customized schema, edit `Bridge.saveVehicle` in `server.lua`.
QB cars are saved to the garage `pillboxgarage`, change it there to match your garage script.

## Using the in-game manager
1. Type `/dealeradmin` (or click **⚙ Manage** in the shop if you're an admin).
2. Fill in **spawn name**, **display name**, **category**, **price** and click **Add vehicle**.
   - Tip: sit in any vehicle and click **Use vehicle I'm in** to auto-fill the spawn name.
   - Add-on cars work too, as long as the vehicle resource is started on the server.
3. Click **Edit** on a row to change it, or **Remove** to delete it.

Spawn names that don't exist in the game are rejected.

## Branding (name and logo)
Edit `Config.Branding` in `config.lua`:
```lua
Config.Branding = {
    name = 'My Motors',
    logo = 'img/logo.png',   -- file in html/img/, or a URL like 'https://i.imgur.com/xxxx.png'
    accent = '#ff7a1a',
    accent2 = '#ffb347',
}
```
To use your own logo file, drop it in `html/img/` (square PNG works best) and restart the resource.
If the logo is empty or fails to load, the `icon` emoji is shown instead.

## Configuration (`config.lua`)
| Option | Description |
|---|---|
| `Config.Framework` | `'auto'`, `'qbox'`, `'qb'`, `'esx'` or `'standalone'` |
| `Config.Account` | `'cash'` or `'bank'` – account charged for purchases |
| `Config.StandaloneStartingBalance` | Starting money in standalone mode |
| `Config.AdminAce` / `Config.AdminCommand` | Permission and command for the manager |
| `Config.Branding` | `name` (shop title + map blip), `logo` (`'img/logo.png'` or a URL), `icon` (emoji if no logo), `accent` / `accent2` UI colors |
| `Config.Dealership` | Interaction `coords`, vehicle `spawn` point, blip style |
| `Config.TestDrive` | Enable/disable, `seconds`, spawn point |
| `Config.Vehicles` | Starter catalog, only used before `data/vehicles.json` exists |

To move the dealership, stand where you want it, copy your coordinates, and update
`Config.Dealership.coords` and `.spawn` (spawn should be a clear spot, with heading as the 4th value).

## Developer API
```lua
-- Server: add or update a car from another script / console
exports.universal_dealership:AddVehicle('adder', 'Truffade Adder', 'Super', 1000000)

-- Client: fired after a successful purchase (give keys, set fuel, etc.)
AddEventHandler('udealer:purchased', function(vehicle, plate, model)
    -- e.g. TriggerEvent('vehiclekeys:client:SetOwner', plate)
end)
```

## Auto-updates
The resource checks GitHub for a newer version 15 seconds after start and then every 6 hours
(`Config.Updater`). If the `version` in the repo's `fxmanifest.lua` is higher than the installed one, it
downloads the new files and restarts itself (or tells you to, if `autoRestart = false`).

- Your `config.lua`, `data/` and `html/img/` (logo) are **never** overwritten.
- All files are downloaded before any are written, so a failed download can't leave a broken half-update.
- Force a check from the server console with `dealerupdate`.
- Disable with `Config.Updater.enabled = false`.
- Needs outbound HTTPS access to `github.com` / `raw.githubusercontent.com`.

**Publishing an update (maintainer):** edit the files, bump `version` in `fxmanifest.lua`, then
`git add -A; git commit -m "..."; git push`. Servers pick it up on their next check.
New config options must have a default in code (`Config.X or default`) because servers keep their old `config.lua`.

## Resetting the catalog
Delete the rows in `udealer_vehicles` (`DELETE FROM udealer_vehicles;`) and restart the resource to re-import the list from `data/vehicles.json`. Delete that file too to reload the starter list from `config.lua`.

## Troubleshooting
- **Nothing happens at the dealership** – check the console for errors and that the resource is started (`ensure universal_dealership`); you must be within ~2 m of the marker.
- **`/dealeradmin` does nothing / "Unknown command"** – the server script failed to load; check the server console for red errors and that the folder name is `universal_dealership` with `fxmanifest.lua` directly inside it.
- **`/dealeradmin` shows "No permission"** – the notification prints the exact `add_ace identifier.license:... udealer.admin allow` line to put in `server.cfg`, then restart the server (ace changes need a restart or `exec`).
- **oxmysql errors** – make sure `oxmysql` is started before this resource (only needed for QBCore/QBox/ESX).
- **Car doesn't appear in garage** – your garage script may use a different table/columns or garage name; adjust `Bridge.saveVehicle`.
- **"Could not load vehicle model"** – the spawn name is wrong or the add-on vehicle resource isn't started.
- **Wrong framework detected** – set `Config.Framework` explicitly and make sure the framework starts before this resource.
