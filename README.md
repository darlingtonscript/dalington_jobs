# Dalington Jobs: Trucker, Courier and Taxi

Made by **Dalington Script** · Discord: https://discord.com/users/930243127812431873

Clock-in points, routes, server-validated payouts and per-job XP levels.
Works on **ESX, QBCore, Qbox and standalone**. No database or other dependency is required.

## Install

1. Drop the `dalington_jobs` folder into your `resources` folder.
2. Add `ensure dalington_jobs` to `server.cfg`, **after** your framework (`es_extended`, `qb-core` or `qbx_core`).
3. Restart the server and walk to a blip on the map (Downtown Job Center, Freight Yard, Cab Co.) and press **E**.

The framework is detected automatically. To force one, set `Config.Framework` in `config.lua`.

## How it plays

| Job | What you do |
|---|---|
| Trucker | Pick a rig, pick a route, load at the pickup marker, haul it to the drop-off, unload. Phantom/Hauler spawn with a trailer already attached. |
| Courier | Drive a van through a list of drop-offs, press **E** at each one to hand over the parcel. |
| Taxi | Random passengers are dispatched to you. Stop at the pick-up, they climb in, drive them to the destination, get paid by distance plus tips. |

* Each job has its own **level**. XP is earned per completed task. Every level adds a pay bonus (`Config.Levels.PayBonusPerLevel`).
* Better vehicles and longer routes unlock at higher levels (`minLevel` on each vehicle and route).
* **F7** (or `/jobmenu`) re-opens the menu while on shift to pick the next route or clock out. `/clockout` also works.

## Configuring

Everything is in `config.lua`:

* `Config.Locations`: clock-in points. Use **`/jobcoords`** in-game to print your position as a `vec4`.
  Leave out `spawns` and the vehicle spawns on the nearest road; add `spawns = { vec4(...) }` for exact parking spots.
* `Config.Jobs`: vehicles, routes, steps, pay ranges, XP. Add as many routes as you want. You can also add new jobs
  of `kind = 'route'` (garbage, bus, ...) and list them in a location's `jobs`.
* `Config.Levels`: XP curve and pay bonus.
* `Config.MoneyAccount`: pay into `cash` or `bank`.
* `Config.SetFrameworkJob`: also set the framework job on clock-in (give each job a `frameworkJob = { name, grade }`).

## Standalone servers

Without a framework, money goes into a built-in wallet (`/balance` shows it) and the server event
`dalington_jobs:payout` fires with `(source, amount, reason)` so you can plug in your own economy:

```lua
AddEventHandler('dalington_jobs:payout', function(src, amount, reason)
    -- give the player `amount` in your own system
end)
```

## Vehicle keys and fuel

On spawn the script sets fuel (ox_fuel, LegacyFuel, cdn-fuel) and fires the common key events
(qb-vehiclekeys / qbx_vehiclekeys / qs-vehiclekeys / wasabi_carlock). For anything else, uncomment
`Config.OnVehicleSpawned` in `config.lua`.

## Exports (server)

```lua
exports.dalington_jobs:IsOnShift(source)            -- boolean
exports.dalington_jobs:GetJobLevel(source, 'taxi')  -- number
exports.dalington_jobs:AddXP(source, 'taxi', 100)   -- boolean
```

## Anti-cheat

Payouts are decided on the server only. When the client reports an objective the server checks that the player is
physically there (needs OneSync, which is the default on modern servers) and that they could have travelled there in
the time that passed. Tune with `Config.ServerTolerance` and `Config.MaxTravelSpeed`.

## Data

Levels and stats are stored with the server's resource key-value store, keyed by the character (ESX identifier,
QBCore/Qbox citizenid, or Rockstar license on standalone). Keep the resource folder name the same, because the
key-value data is stored under the resource name.

## Troubleshooting

* **Vehicle spawns inside something**: add an exact `spawns = { vec4(...) }` to that location.
* **"You are not at the objective"**: the marker coordinate is not reachable or `radius` is too small for that spot.
* **No notifications in your framework's style**: set `Config.Notify = 'native'` to use the GTA feed.

## Credits and support

Developed by **Dalington Script**.
Questions, bug reports or custom work: https://discord.com/users/930243127812431873

Please keep the credit in the script files.
