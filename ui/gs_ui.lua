local inserted = false
local retryScheduled = false

local function isRealPool(pool)
	if type(pool) ~= "table" then
		return false
	end
	if type(pool.id) ~= "string" or pool.id == "" then
		return false
	end
	if pool.id == "fallback" then
		return false
	end
	return true
end

local function hasAnyPool()
	if type(GachaAPI) == "table" and type(GachaAPI.GetPools) == "function" then
		local pools = GachaAPI.GetPools()
		if type(pools) == "table" then
			for _, pool in ipairs(pools) do
				if isRealPool(pool) then
					return true
				end
			end
		end
		return false
	end
	if type(GachaPoolConfig) == "table" and type(GachaPoolConfig.pools) == "table" then
		for _, pool in ipairs(GachaPoolConfig.pools) do
			if isRealPool(pool) then
				return true
			end
		end
		return false
	end
	return false
end

local function findGachaTopMenuIndex()
	if not Helper or not Helper.topLevelMenus then
		return nil
	end
	for i, entry in ipairs(Helper.topLevelMenus) do
		if entry.id == "gacha" then
			return i
		end
	end
	return nil
end

local function removeGachaTopMenu()
	local idx = findGachaTopMenuIndex()
	if idx then
		table.remove(Helper.topLevelMenus, idx)
	end
	inserted = false
end

local function insertGachaTopMenu()
	if not Helper or not Helper.topLevelMenus then
		return
	end
	if not hasAnyPool() then
		removeGachaTopMenu()
		return
	end

	local existingIndex = findGachaTopMenuIndex()
	if existingIndex then
		inserted = true
		return
	end

	local gachaEntry = {
		id = "gacha",
		name = ReadText(11451401, 1),
		icon = "tlt_terraforming",
		shortcut = "",
		menu = "GachaMenu",
		helpOverlayID = "toplevel_gacha",
		helpOverlayText = ReadText(11451401, 1),
		param = { 0, 0 },
		canopenencyclopedia = true,
	}

	local encyclopediaIndex = nil
	for i, entry in ipairs(Helper.topLevelMenus) do
		if entry.id == "encyclopedia" then
			encyclopediaIndex = i
			break
		end
	end

	if encyclopediaIndex then
		table.insert(Helper.topLevelMenus, encyclopediaIndex + 1, gachaEntry)
	else
		table.insert(Helper.topLevelMenus, gachaEntry)
	end

	inserted = true
end

local function requestRetryInsert()
	if retryScheduled then
		return
	end
	if not Helper or type(Helper.addDelayedOneTimeCallbackOnUpdate) ~= "function" then
		return
	end
	retryScheduled = true
	Helper.addDelayedOneTimeCallbackOnUpdate(0.5, function()
		retryScheduled = false
		insertGachaTopMenu()
		if (not inserted) and hasAnyPool() then
			requestRetryInsert()
		end
	end, true)
end

function GS_UpdateGachaTopMenu()
	insertGachaTopMenu()
	if (not inserted) and hasAnyPool() then
		requestRetryInsert()
	end
end

local function init()
	insertGachaTopMenu()
	if (not inserted) and hasAnyPool() then
		requestRetryInsert()
	end
	if Helper and Helper.addDelayedOneTimeCallbackOnUpdate then
		Helper.addDelayedOneTimeCallbackOnUpdate(insertGachaTopMenu, true, getElapsedTime() + 1)
		Helper.addDelayedOneTimeCallbackOnUpdate(insertGachaTopMenu, true, getElapsedTime() + 3)
	end
end

init()
