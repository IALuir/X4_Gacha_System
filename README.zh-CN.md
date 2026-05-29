# 抽卡系统（X4 Foundations）

`gacha_system` 是一个可复用的 X4 抽卡框架 MOD。

它提供了：
- 顶部导航里的抽卡菜单（至少存在一个卡池时才显示）。
- 供其他 MOD 在运行时注册卡池的 API。
- 多货币系统与货币增减 API。
- 按权重抽取并自动发放蓝图奖励的流程。

这个 MOD 的定位是 **基础 API MOD**，其他 MOD 可以依赖它来创建自己的卡池与货币。

## 功能概览

- 运行时注册自定义卡池。
- 运行时注册自定义货币（key、显示名、默认值）。
- 每个卡池可绑定独立货币与抽卡成本。
- 支持单抽/十连与结果展示。
- 无卡池时自动回退，避免菜单异常。

## 开发者接入教程

### 1. 添加 UI 依赖

在你的 `ui.xml` 中，确保你的 Lua 与 `gs_ui` 处于同一个 `menus` 环境：

```xml
<addon name="your_mod_ui" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="../../core/addon.xsd">
  <environment type="menus">
    <file name="ui/your_gacha.lua" />
    <dependency name="gs_ui" />
  </environment>
</addon>
```

`gs_ui` 会提供全局 `GachaAPI`。

### 2. 用 Lua 注册货币和卡池

最小示例：

```lua
local my_gacha = {}

local function register()
  if type(GachaAPI) ~= "table" then
    return
  end

  if type(GachaAPI.RegisterCurrencies) == "function" then
    GachaAPI.RegisterCurrencies({
      my_token = { label = "我的代币", amount = 1000 },
    })
  end

  local pools = {
    {
      id = "my_pool",
      name = "我的第一个卡池",
      leftIcon = "left_my_pool",
      rightPosterIcon = "poster_my_pool",
      description = "示例卡池",
      currencyKey = "my_token",
      drawCost1 = 1,
      drawCost10 = 10,
      guarantee = {
        tenPullMinRarity = 4, -- 0=关闭十连保底；>0=启用
        pityRarity = 5,       -- 0=关闭大保底（需配合 pityThreshold > 0）
        pityThreshold = 90,   -- 0=关闭大保底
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

### 3. 运行时调整货币（可选）

可用接口：
- `GachaAPI.SetCurrency(key, value)`
- `GachaAPI.AddCurrency(key, delta)`

示例：

```lua
GachaAPI.AddCurrency("my_token", 50)
GachaAPI.SetCurrency("my_token", 200)
```

## API 说明

### 卡池相关

- `GachaAPI.RegisterPool(pool)` -> `boolean`
- `GachaAPI.RegisterPools(pools)` -> `number`
- `GachaAPI.GetPools()` -> `table`

`pool` 常用字段：
- `id`：字符串，必填，唯一
- `name`：卡池名
- `leftIcon`：左侧按钮图标
- `rightPosterIcon`：右侧海报图标
- `description`：描述
- `currencyKey`：货币 key（不填则使用当前激活货币）
- `drawCost1`：单抽花费（默认 10）
- `drawCost10`：十连花费（默认 100）
- `guarantee`：保底配置（可选，每个池子独立）
- `items`：物品数组

`guarantee` 常用字段：
- `tenPullMinRarity`：数字，默认 0；`> 0` 时启用十连保底，保证十连至少 1 个结果稀有度 `>= tenPullMinRarity`
- `pityRarity`：数字，默认 0；大保底目标稀有度
- `pityThreshold`：数字，默认 0；大保底阈值；仅当 `pityRarity > 0` 且 `pityThreshold > 0` 时启用大保底

`item` 常用字段：
- `ware`：物品/蓝图 id（必填）
- `rarity`：稀有度
- `type`：类型
- `probability`：权重
- `icon`：结果页图标

### 货币相关

- `GachaAPI.RegisterCurrency(key, entry)` -> `boolean`
- `GachaAPI.RegisterCurrencies(entries)` -> `number`
- `GachaAPI.SetActiveCurrency(key)` -> `boolean`
- `GachaAPI.GetCurrency()` -> `currencyTable, activeKey`
- `GachaAPI.SetCurrency(key, value)` -> `boolean`
- `GachaAPI.AddCurrency(key, delta)` -> `boolean`

`entry` 常用字段：
- `label`：显示文本
- `textid`：文本页 id（作为兜底）
- `amount`：默认金额（首次查询该货币时使用）

## 实践建议

- 发布后尽量不要更改 `id` 和 `currencyKey`，避免兼容问题。
- `probability/weight` 建议全部为正数。
- 建议在 `Register_OnLoad_Init` 中注册，减少加载顺序导致的失败。
- 卡池使用自定义货币时，先注册货币再注册卡池。
- 未配置 `guarantee` 或 `guarantee` 字段缺失时，按 `0` 处理（关闭），兼容旧配置。
- 十连保底触发时，系统会替换本次十连中第 1 个低稀有结果。
- 若保底候选为空，会降级为普通抽卡并记录日志，不会中断流程。

## 兼容性

- 游戏：X4 Foundations
- 类型：供其他 MOD 依赖的基础/API MOD
