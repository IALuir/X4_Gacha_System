local defaultPools = {}
local externalPoolsById = {}

local defaultCurrency = {
	primary = {},
}
local externalCurrencyByKey = {}

GachaPoolConfig = {
	currency = {},
	activeCurrency = "primary",
	pools = {},
}

local function normalizePool(pool)
	if type(pool) ~= "table" then
		return nil
	end
	if type(pool.id) ~= "string" or pool.id == "" then
		return nil
	end
	if type(pool.items) ~= "table" then
		pool.items = {}
	end
	return pool
end

local function appendPool(dest, pool)
	local p = normalizePool(pool)
	if p then
		table.insert(dest, p)
	end
end

local function rebuildFinalPools()
	local final = {}
	local indexById = {}

	for _, pool in ipairs(defaultPools) do
		local p = normalizePool(pool)
		if p then
			indexById[p.id] = #final + 1
			table.insert(final, p)
		end
	end

	for id, pool in pairs(externalPoolsById) do
		local p = normalizePool(pool)
		if p then
			local idx = indexById[id]
			if idx then
				final[idx] = p
			else
				indexById[id] = #final + 1
				table.insert(final, p)
			end
		end
	end

	if #final == 0 then
		appendPool(final, {
			id = "fallback",
			name = "Fallback Pool",
			leftIcon = "tlt_help",
			rightPosterIcon = "solid",
			description = "No pools were registered.",
			items = {
				{ ware = "flares", rarity = 1, type = "fallback", probability = 1.0, icon = "tlt_help" },
			},
		})
	end

	GachaPoolConfig.pools = final
end

local function rebuildCurrency()
	local final = {}
	for key, entry in pairs(defaultCurrency) do
		final[key] = entry
	end
	for key, entry in pairs(externalCurrencyByKey) do
		final[key] = entry
	end

	if not final[GachaPoolConfig.activeCurrency] then
		GachaPoolConfig.activeCurrency = "primary"
	end
	if not final[GachaPoolConfig.activeCurrency] then
		for key, _ in pairs(final) do
			GachaPoolConfig.activeCurrency = key
			break
		end
	end

	GachaPoolConfig.currency = final
end

local function refreshGachaMenuIfOpen()
	if not Helper or not Helper.getMenu then
		return
	end
	local ok, gachaMenu = pcall(Helper.getMenu, "GachaMenu")
	if not ok or type(gachaMenu) ~= "table" then
		return
	end
	if gachaMenu.frame and gachaMenu.display then
		gachaMenu.display()
	end
end

local function refreshGachaTopMenuVisibility()
	if type(GS_UpdateGachaTopMenu) == "function" then
		GS_UpdateGachaTopMenu()
	end
end

GachaAPI = GachaAPI or {}

function GachaAPI.RegisterPool(pool)
	local p = normalizePool(pool)
	if not p then
		return false
	end
	externalPoolsById[p.id] = p
	rebuildFinalPools()
	refreshGachaTopMenuVisibility()
	refreshGachaMenuIfOpen()
	return true
end

function GachaAPI.RegisterPools(pools)
	if type(pools) ~= "table" then
		return 0
	end
	local count = 0
	for _, pool in ipairs(pools) do
		local p = normalizePool(pool)
		if p then
			externalPoolsById[p.id] = p
			count = count + 1
		end
	end
	if count > 0 then
		rebuildFinalPools()
		refreshGachaTopMenuVisibility()
		refreshGachaMenuIfOpen()
	end
	return count
end

function GachaAPI.GetPools()
	return GachaPoolConfig.pools
end

function GachaAPI.RegisterCurrency(key, entry)
	if type(key) ~= "string" or key == "" or type(entry) ~= "table" then
		return false
	end
	externalCurrencyByKey[key] = entry
	rebuildCurrency()
	refreshGachaMenuIfOpen()
	return true
end

function GachaAPI.RegisterCurrencies(entries)
	if type(entries) ~= "table" then
		return 0
	end
	local count = 0
	for key, entry in pairs(entries) do
		if type(key) == "string" and key ~= "" and type(entry) == "table" then
			externalCurrencyByKey[key] = entry
			count = count + 1
		end
	end
	if count > 0 then
		rebuildCurrency()
		refreshGachaMenuIfOpen()
	end
	return count
end

function GachaAPI.SetActiveCurrency(key)
	if type(key) ~= "string" or key == "" then
		return false
	end
	if not GachaPoolConfig.currency[key] then
		return false
	end
	GachaPoolConfig.activeCurrency = key
	refreshGachaMenuIfOpen()
	return true
end

function GachaAPI.GetCurrency()
	return GachaPoolConfig.currency, GachaPoolConfig.activeCurrency
end

function GachaAPI.SetCurrency(key, value)
	if type(key) ~= "string" or key == "" then
		return false
	end
	local amount = tonumber(value)
	if not amount then
		return false
	end
	amount = math.max(0, math.floor(amount))
	if AddUITriggeredEvent then
		AddUITriggeredEvent("GS_GachaMenu", "GS_ExtSetCurrencyKey", key)
		AddUITriggeredEvent("GS_GachaMenu", "GS_ExtSetCurrencyValue", amount)
		AddUITriggeredEvent("GS_GachaMenu", "GS_ExtSetCurrency")
		return true
	end
	return false
end

function GachaAPI.AddCurrency(key, delta)
	if type(key) ~= "string" or key == "" then
		return false
	end
	local n = tonumber(delta)
	if not n then
		return false
	end
	n = math.floor(n)
	if AddUITriggeredEvent then
		AddUITriggeredEvent("GS_GachaMenu", "GS_ExtSetCurrencyKey", key)
		AddUITriggeredEvent("GS_GachaMenu", "GS_ExtSetCurrencyDelta", n)
		AddUITriggeredEvent("GS_GachaMenu", "GS_ExtAddCurrency")
		return true
	end
	return false
end

rebuildFinalPools()
rebuildCurrency()
refreshGachaTopMenuVisibility()

GachaShared = GachaShared or {}
GachaShared.currency = GachaShared.currency or {}
GachaShared.currency.primary = GachaShared.currency.primary or {}
GachaShared.currency.primary.label = GachaPoolConfig.currency.primary.label
GachaShared.currency.primary.textid = GachaPoolConfig.currency.primary.textid
GachaShared.currency.primary.amount = GachaPoolConfig.currency.primary.amount
GachaShared.registerPool = GachaAPI.RegisterPool
GachaShared.registerPools = GachaAPI.RegisterPools
GachaShared.registerCurrency = GachaAPI.RegisterCurrency
GachaShared.registerCurrencies = GachaAPI.RegisterCurrencies
GachaShared.setActiveCurrency = GachaAPI.SetActiveCurrency
GachaShared.setCurrency = GachaAPI.SetCurrency
GachaShared.addCurrency = GachaAPI.AddCurrency
