# Dalington Jobs

### Trucker • Courier • Taxi

A complete, standalone-friendly civilian jobs system for FiveM, developed by **Dalington Script**.

Dalington Jobs introduces three interactive civilian careers, featuring configurable job centers, delivery routes, vehicle selection, server-validated payouts, and individual progression systems.

Designed with performance, flexibility, and ease of configuration in mind, the resource supports multiple popular FiveM frameworks without requiring additional database dependencies.

---

## Overview

Dalington Jobs provides a complete civilian employment experience, allowing players to clock in, complete assignments, earn money, and progress through individual job levels.

Whether players prefer transporting freight, delivering parcels, or working as a taxi driver, each career offers its own progression system and configurable gameplay.

### Supported Frameworks

- ESX
- QBCore
- Qbox
- Standalone

**Dependencies:** None required.

**Database:** Not required.

---

## Features

- **Three Civilian Careers** – Trucker, Courier, and Taxi.
- **Multiple Job Centers** – Configurable clock-in locations with map blips.
- **Vehicle Selection** – Different vehicles with level-based unlocks.
- **Dynamic Routes** – Configurable routes, destinations, and assignments.
- **Progression System** – Independent XP and levels for each career.
- **Level-Based Rewards** – Earn additional money as you progress.
- **Server-Side Payout Validation** – Rewards are calculated and validated server-side.
- **Framework Detection** – Automatically detects supported frameworks.
- **Standalone Support** – Includes a built-in wallet system.
- **Vehicle Integration** – Supports popular fuel and vehicle-key resources.
- **Persistent Progression** – Player levels and statistics are saved using resource key-value storage.
- **Lightweight Design** – No mandatory database or additional resource dependencies.

---

## Available Jobs

| Career | Description |
|:---|:---|
| 🚛 Trucker | Transport freight between designated locations. Select your truck, collect your cargo, and deliver it to the destination. |
| 📦 Courier | Complete parcel deliveries using a delivery van. Visit each designated drop-off location and hand over the packages. |
| 🚕 Taxi | Pick up randomly dispatched passengers, transport them to their destinations, and earn money based on distance travelled and tips. |

### Job Progression

Each career has its own independent progression system.

- Earn XP by completing assignments.
- Unlock better vehicles and longer routes.
- Receive additional pay as your level increases.
- Progress independently across all three careers.

Players can reopen the job menu using **F7** or `/jobmenu` while on shift.

Use `/clockout` to leave your current job.

---

## Installation

1. Download the resource.
2. Extract the `dalington_jobs` folder into your server's `resources` directory.
3. Open your `server.cfg`.
4. Add the following line after your framework:

```cfg
ensure dalington_jobs
```

5. Restart your server.

Once installed, visit one of the available job locations and press **E** to access the employment menu.

### Default Job Locations

- Downtown Job Center
- Freight Yard
- Cab Co.

Framework detection is automatic. You can manually specify your framework through `Config.Framework` in `config.lua`.

---

## Configuration

All resource settings are managed through:

```lua
config.lua
```

The configuration is designed to make customization straightforward without requiring changes to the core resource files.

| Configuration | Description |
|:---|:---|
| `Config.Framework` | Select automatic framework detection or manually specify a framework. |
| `Config.Locations` | Configure job centers, coordinates, blips, and vehicle spawn positions. |
| `Config.Jobs` | Customize careers, vehicles, routes, rewards, and XP. |
| `Config.Levels` | Configure progression requirements and level-based pay bonuses. |
| `Config.MoneyAccount` | Select whether payments go to cash or bank. |
| `Config.SetFrameworkJob` | Enable or disable framework job assignment when clocking in. |
| `Config.ServerTolerance` | Adjust server-side objective validation tolerance. |
| `Config.MaxTravelSpeed` | Configure maximum permitted travel speed for objective validation. |

### Adding Job Locations

Use the following in-game command to retrieve your current coordinates:

```text
/jobcoords
```

The command prints your position as a `vec4`, which can be added to `Config.Locations`.

You can also configure exact vehicle spawn positions:

```lua
spawns = {
    vec4(x, y, z, heading)
}
```

If no custom spawn positions are provided, vehicles will attempt to spawn on the nearest road.

### Adding Custom Jobs

The resource supports adding additional route-based careers through the configuration.

For example, you can expand the system with:

- Garbage Collection
- Bus Transportation
- Additional Delivery Services
- Other Route-Based Civilian Jobs

New route-based careers can use:

```lua
kind = 'route'
```

---

## Standalone Support

Dalington Jobs includes a built-in wallet system for servers that do not use ESX, QBCore, or Qbox.

Players can check their available balance using:

```text
/balance
```

For custom economy integrations, the resource triggers the following server event whenever a payout is issued:

```lua
AddEventHandler('dalington_jobs:payout', function(src, amount, reason)
    -- Integrate your own economy system here.
end)
```

This allows server owners to connect their preferred economy without modifying the core job functionality.

---

## Vehicle Integration

Dalington Jobs includes compatibility with several popular FiveM vehicle systems.

### Fuel Systems
- ox_fuel
- LegacyFuel
- cdn-fuel

### Vehicle Keys
- qb-vehiclekeys
- qbx_vehiclekeys
- qs-vehiclekeys
- wasabi_carlock

Custom vehicle integrations can be configured through:

```lua
Config.OnVehicleSpawned
```

Refer to `config.lua` for the available integration options.

---

## Server Exports

The resource provides server-side exports for external scripts and integrations.

### Check Player Employment

```lua
exports.dalington_jobs:IsOnShift(source)
```

Returns whether the player is currently working.

### Retrieve Job Level

```lua
exports.dalington_jobs:GetJobLevel(source, 'taxi')
```

Returns the player's current level for the specified career.

### Add Job XP

```lua
exports.dalington_jobs:AddXP(source, 'taxi', 100)
```

Adds 100 XP to the player's Taxi career.

**Available job identifiers:**
- `trucker`
- `courier`
- `taxi`

---

## Security & Anti-Cheat

Player rewards are calculated and validated on the server.

When a player reports completing an objective, the server performs additional checks to help prevent unauthorized payouts.

Validation includes:

- Checking the player's physical proximity to the objective.
- Verifying that the reported objective is reachable.
- Checking whether sufficient travel time has elapsed.
- Rejecting objectives completed under unrealistic travel conditions.

**Important:** OneSync is required for server-side player position validation. OneSync is enabled by default on modern FiveM servers.

Validation settings can be adjusted through:

```lua
Config.ServerTolerance
Config.MaxTravelSpeed
```

---

## Data Persistence

Player progression and statistics are stored using FiveM's resource key-value storage system.

Player records are identified using:

| Framework | Player Identifier |
|:---|:---|
| ESX | Player Identifier |
| QBCore | Citizen ID |
| Qbox | Citizen ID |
| Standalone | Rockstar License |

**Important:** Keep the resource folder named `dalington_jobs`.

Changing the resource folder name can affect access to previously stored progression data because the key-value storage is associated with the resource name.

---

## Troubleshooting

| Issue | Possible Solution |
|:---|:---|
| Vehicle spawns in an unwanted location | Configure an exact vehicle spawn using `spawns` in `Config.Locations`. |
| You are not at the objective | Check the objective coordinates and increase the configured radius if necessary. |
| Notifications are not displaying correctly | Set `Config.Notify = 'native'` to use GTA's native notification feed. |
| Framework is not detected | Check that your framework starts before `dalington_jobs` or configure `Config.Framework` manually. |
| Player progression is not loading | Ensure the resource folder name remains `dalington_jobs`. |

---

## Support & Contact

For installation assistance, bug reports, suggestions, or custom development requests, contact Dalington Script.

**Developer:** Dalington Script

**Discord:** [Contact Dalington Script](https://discord.com/users/930243127812431873)
**Manual** dalingtonscript

---

## Credits

Developed and maintained by **Dalington Script**.

Please retain the original developer credits within the resource files.

© Dalington Script. All rights reserved.
