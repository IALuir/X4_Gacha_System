# Gacha System (X4 Foundations)

<p>
  <a href="./README.zh-CN.md"><img alt="简体中文" src="https://img.shields.io/badge/Language-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-red" /></a>
</p>

`gacha_system` is a reusable gacha framework mod for X4 Foundations.

It provides:
- A built-in gacha menu in the top navigation (shown only when at least one pool exists).
- Runtime pool registration API for other mods.
- Multi-currency support and currency update API.
- Weighted draw logic and automatic blueprint rewards.

This mod is designed as a **base API mod**. Other mods can depend on it to create their own banners/pools and currencies.

## Features

- Register custom pools at runtime from Lua.
- Register custom currencies (key, label, default amount).
- Bind each pool to a currency with independent draw costs.
- Draw 1 / draw 10 flow with result callback UI.
- Fallback handling when no pools are registered.

## Integration For Mod Developers

### 1. Add UI dependency

In your mod's `ui.xml`, load your Lua and depend on `gs_ui` in the same `menus` environment:

```xml
<addon name="your_mod_ui" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="../../core/addon.xsd">
  <environment type="menus">
    <file name="ui/your_gacha.lua" />
    <dependency name="gs_ui" />
  </environment>
</addon>
```

`gs_ui` exposes global `GachaAPI`.

### 2. Register currencies and pools (Lua)

Minimal example:

```lua
local my_gacha = {}

local function register()
  if type(GachaAPI) ~= "table" then
    return
  end

  if type(GachaAPI.RegisterCurrencies) == "function" then
    GachaAPI.RegisterCurrencies({
      my_token = { label = "My Token", amount = 1000 },
    })
  end

  local pools = {
    {
      id = "my_pool",
      name = "My First Pool",
      leftIcon = "left_my_pool",
      rightPosterIcon = "poster_my_pool",
      description = "Example pool",
      currencyKey = "my_token",
      drawCost1 = 1,
      drawCost10 = 10,
      guarantee = {
        tenPullMinRarity = 4, -- 0 disables ten-pull guarantee
        pityRarity = 5,       -- 0 disables pity (must combine with pityThreshold > 0)
        pityThreshold = 90,   -- 0 disables pity
      },
      items = {
        { ware = "ship_arg_s_fighter_01_a", rarity = 5, type = "ship", probability = 0.02, icon = "ship_ship_arg_s_fighter_01_a_macro" },
        { ware = "engine_arg_s_allround_01_mk1", rarity = 1, type = "equipment", probability = 0.98, icon = "upgrade_engine_arg_s_allround_01_mk1_macro" },
      },
    },
  }

  if type(GachaAPI.RegisterPools) == "function" then
    GachaAPI.RegisterPools(pools)
  end
end

function my_gacha.init()
  register()
end

if Register_OnLoad_Init then
  Register_OnLoad_Init(my_gacha.init, "MY_Gacha_Init")
else
  my_gacha.init()
end

return my_gacha
```

### 3. Update currency at runtime (optional)

Use API:
- `GachaAPI.SetCurrency(key, value)`
- `GachaAPI.AddCurrency(key, delta)`

Example:

```lua
GachaAPI.AddCurrency("my_token", 50)
GachaAPI.SetCurrency("my_token", 200)
```

## API Reference

### Pools

- `GachaAPI.RegisterPool(pool)` -> `boolean`
- `GachaAPI.RegisterPools(pools)` -> `number`
- `GachaAPI.GetPools()` -> `table`

Pool fields:
- `id` (string, required, unique)
- `name` (string)
- `leftIcon` (string)
- `rightPosterIcon` (string)
- `description` (string)
- `currencyKey` (string, default uses active currency)
- `drawCost1` (number, default 10)
- `drawCost10` (number, default 100)
- `guarantee` (table, optional, per-pool guarantee settings)
- `items` (array)

`guarantee` fields:
- `tenPullMinRarity` (number, default 0): enabled when `> 0`; draw-10 guarantees at least one result with rarity `>= tenPullMinRarity`
- `pityRarity` (number, default 0): pity target rarity
- `pityThreshold` (number, default 0): pity threshold count; pity is enabled only when both `pityRarity > 0` and `pityThreshold > 0`

Item fields:
- `ware` (string, required)
- `rarity` (number)
- `type` (string)
- `probability` or `weight` (number, used as draw weight)
- `icon` (string, used in result card)

### Currency

- `GachaAPI.RegisterCurrency(key, entry)` -> `boolean`
- `GachaAPI.RegisterCurrencies(entries)` -> `number`
- `GachaAPI.SetActiveCurrency(key)` -> `boolean`
- `GachaAPI.GetCurrency()` -> `currencyTable, activeKey`
- `GachaAPI.SetCurrency(key, value)` -> `boolean`
- `GachaAPI.AddCurrency(key, delta)` -> `boolean`

Currency entry fields:
- `label` (string, UI label)
- `textid` (number, text fallback)
- `amount` (number, default value used when queried first time)

## Notes and Best Practices

- Keep `id` and `currencyKey` stable after release to preserve compatibility.
- Ensure item `probability/weight` values are positive.
- Register content in `Register_OnLoad_Init` to avoid load-order race conditions.
- If your pool uses a custom currency, register that currency before pool registration.
- Missing `guarantee` or missing guarantee fields are treated as `0` (disabled), for backward compatibility.
- On ten-pull guarantee trigger, the system replaces the first low-rarity result in that 10-draw.
- If guarantee candidate sets are empty, draw falls back to normal behavior and logs a debug line.

## Compatibility

- Game: X4 Foundations
- Type: Base/API mod for other mods
