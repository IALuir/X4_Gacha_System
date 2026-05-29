local menu = {
	name = "GachaMenu",
}

local config = {
	mainLayer = 5,
	mode = "wish",
	textPage = 11451401,
	layout = {
		widthFactor = 0.88,
		heightFactor = 0.76,
		poolWidth = 190,
		poolButtonHeightFactor = 9 / 16,
		poolButtonGap = 42,
		gap = 24,
		topInset = 8,
		bottomInset = 10,
		drawButtonHeight = 56,
		drawButtonsWidthFactor = 0.64,
		drawButtonsGap = 60,
		posterTopBarHeight = 48,
		resourceCapsuleWidth = 170,
		resourceCapsuleGap = 12,
		posterInfoHeight = 118,
	},
}

local function init()
	Menus = Menus or {}
	table.insert(Menus, menu)
	if Helper then
		Helper.registerMenu(menu)
	end
end

function menu.cleanup()
	unregisterForEvent("inputModeChanged", getElement("Scene.UIContract"), menu.onInputModeChanged)
	if UnregisterEvent then
		UnregisterEvent("GS.Gacha.CurrencySync", menu.onCurrency)
		UnregisterEvent("GS.Gacha.DrawResult", menu.onDrawResult)
	end
	menu.frame = nil
	menu.table_toplevel = nil
	menu.table_pool = nil
	menu.table_main = nil
end

function menu.onShowMenu(state)
	Helper.setTabScrollCallback(menu, menu.onTabScroll)
	registerForEvent("inputModeChanged", getElement("Scene.UIContract"), menu.onInputModeChanged)
	if RegisterEvent then
		RegisterEvent("GS.Gacha.CurrencySync", menu.onCurrency)
		RegisterEvent("GS.Gacha.DrawResult", menu.onDrawResult)
	end

	local pools = menu.getPools()
	if #pools > 0 then
		menu.selectedPool = menu.selectedPool or pools[1].id
	else
		menu.selectedPool = nil
	end
	menu.lastDrawResult = menu.lastDrawResult or nil
	menu.showResultPopup = menu.showResultPopup or false
	menu.mode = menu.mode or "wish"
	menu.currencyByKey = menu.currencyByKey or {}
	local initialKey = menu.getSelectedPoolCurrencyKey()
	if menu.currencyAmount == nil then
		menu.currencyAmount = menu.getCurrencyAmount(initialKey)
	end
	menu.queryAllPoolCurrencies()
	menu.queryCurrencyKey(initialKey, menu.getCurrencyDefaultAmount(initialKey))
	menu.display()
end

function menu.createTopLevel(frame)
	menu.topLevelOffsetY = Helper.createTopLevelTab(menu, "gacha", frame, "", nil, true)
end

function menu.getPoolData(poolid)
	local pools = menu.getPools()
	for _, pool in ipairs(pools) do
		if pool.id == poolid then
			return pool
		end
	end
	return pools[1]
end

function menu.getText(id)
	return ReadText(config.textPage, id)
end

function menu.getPools()
	if type(GachaPoolConfig) == "table" and type(GachaPoolConfig.pools) == "table" then
		return GachaPoolConfig.pools
	end
	return {}
end

function menu.getCurrencyLabel(key, fallbackTextId)
	if type(GachaPoolConfig) == "table" and type(GachaPoolConfig.currency) == "table" then
		local entry = GachaPoolConfig.currency[key]
		if type(entry) == "table" then
			if type(entry.label) == "string" and entry.label ~= "" then
				return entry.label
			end
			if type(entry.textid) == "number" then
				return menu.getText(entry.textid)
			end
		end
	end
	return menu.getText(fallbackTextId)
end

function menu.getActiveCurrencyKey()
	if type(GachaPoolConfig) == "table" and type(GachaPoolConfig.activeCurrency) == "string" and GachaPoolConfig.activeCurrency ~= "" then
		return GachaPoolConfig.activeCurrency
	end
	return "primary"
end

function menu.getCurrencyAmount(key)
	if type(menu.currencyByKey) == "table" and menu.currencyByKey[key] ~= nil then
		return tonumber(menu.currencyByKey[key]) or 0
	end
	if key == menu.getActiveCurrencyKey() and menu.currencyAmount ~= nil then
		return menu.currencyAmount
	end
	if type(GachaPoolConfig) == "table" and type(GachaPoolConfig.currency) == "table" then
		local entry = GachaPoolConfig.currency[key]
		if type(entry) == "table" then
			return tonumber(entry.amount) or 0
		end
	end
	return 0
end

function menu.getSelectedPoolCurrencyKey()
	local pool = menu.getPoolData(menu.selectedPool)
	if pool and type(pool.currencyKey) == "string" and pool.currencyKey ~= "" then
		return pool.currencyKey
	end
	return menu.getActiveCurrencyKey()
end

function menu.getCurrencyDefaultAmount(currencyKey)
	if type(GachaPoolConfig) == "table" and type(GachaPoolConfig.currency) == "table" then
		local entry = GachaPoolConfig.currency[currencyKey]
		if type(entry) == "table" then
			return tonumber(entry.amount) or 100
		end
	end
	return 100
end

function menu.queryCurrencyKey(currencyKey, defaultAmount)
	if not AddUITriggeredEvent then
		return
	end
	if type(currencyKey) ~= "string" or currencyKey == "" then
		currencyKey = "primary"
	end
	defaultAmount = tonumber(defaultAmount) or menu.getCurrencyDefaultAmount(currencyKey)
	AddUITriggeredEvent("GS_GachaMenu", "GS_SetQueryDefault", defaultAmount)
	AddUITriggeredEvent("GS_GachaMenu", "GS_QueryCurrency", currencyKey)
end

function menu.queryAllPoolCurrencies()
	local seen = {}
	for _, pool in ipairs(menu.getPools()) do
		local key = "primary"
		if type(pool.currencyKey) == "string" and pool.currencyKey ~= "" then
			key = pool.currencyKey
		end
		if not seen[key] then
			seen[key] = true
			menu.queryCurrencyKey(key, menu.getCurrencyDefaultAmount(key))
		end
	end
end

function menu.getPoolDrawCost(pool, drawCount)
	local count = (tonumber(drawCount) or 1) >= 10 and 10 or 1
	if count == 10 then
		return tonumber(pool and pool.drawCost10) or 100
	end
	return tonumber(pool and pool.drawCost1) or 10
end

function menu.getWareDisplayName(item)
	if not item then
		return "Unknown"
	end
	local wareId = item.ware
	if wareId and GetWareData then
		local ok, wareName = pcall(GetWareData, wareId, "name")
		if ok and type(wareName) == "string" and wareName ~= "" then
			return wareName
		end
	end
	if type(item.name) == "string" and item.name ~= "" then
		return item.name
	end
	return wareId or "Unknown"
end

function menu.getRarityForWare(poolid, ware)
	local pool = menu.getPoolData(poolid)
	if not pool or type(pool.items) ~= "table" then
		return 1
	end
	for _, item in ipairs(pool.items) do
		if item.ware == ware then
			return tonumber(item.rarity) or 1
		end
	end
	return 1
end

function menu.getPoolItemByWare(poolid, ware)
	local pool = menu.getPoolData(poolid)
	if not pool or type(pool.items) ~= "table" then
		return nil
	end
	for _, item in ipairs(pool.items) do
		if item.ware == ware then
			return item
		end
	end
	return nil
end

function menu.getRarityColor(rarity)
	local r = tonumber(rarity) or 1
	if r >= 6 then
		return { r = 255, g = 46, b = 46, a = 100 } -- red
	elseif r >= 5 then
		return { r = 255, g = 219, b = 31, a = 100 } -- gold
	elseif r >= 4 then
		return { r = 199, g = 102, b = 255, a = 100 } -- purple
	elseif r >= 3 then
		return { r = 46, g = 158, b = 255, a = 100 } -- blue
	elseif r >= 2 then
		return { r = 46, g = 224, b = 82, a = 100 } -- green
	end
	return { r = 250, g = 250, b = 250, a = 100 } -- white
end

function menu.display()
	Helper.removeAllWidgetScripts(menu)

	menu.frame = Helper.createFrameHandle(menu, {
		standardButtons = { back = true, close = true, help = true },
		width = Helper.viewWidth,
		height = Helper.viewHeight,
		x = 0,
		y = 0,
		layer = config.mainLayer,
	})
	menu.frame:setBackground("solid", { color = Color["frame_background_semitransparent"] })

	menu.createTopLevel(menu.frame)

	if menu.mode == "result" then
		menu.displayResultPage()
		menu.frame:display()
		return
	end

	local panelWidth = math.floor(Helper.viewWidth * config.layout.widthFactor)
	local panelHeight = math.floor((Helper.viewHeight - menu.topLevelOffsetY - 2 * Helper.frameBorder) * config.layout.heightFactor)
	local panelX = math.floor((Helper.viewWidth - panelWidth) / 2)
	local panelY = menu.topLevelOffsetY + config.layout.topInset
	local pools = menu.getPools()

	local sidebarWidth = Helper.scaleX(config.layout.poolWidth)
	local gap = Helper.scaleX(config.layout.gap)
	local mainX = panelX + sidebarWidth + gap
	local mainWidth = panelWidth - sidebarWidth - gap
	local drawButtonHeight = Helper.scaleY(config.layout.drawButtonHeight)
	local fontScale = math.max(0.9, math.min(1.6, Helper.scaleY(100) / 100))
	local titleFontSize = math.floor(16 * fontScale)
	local bodyFontSize = math.floor(13 * fontScale)
	local buttonFontSize = math.floor(12 * fontScale)
	local viewportBottom = Helper.viewHeight - Helper.scaleY(12)
	local reservedBottom = drawButtonHeight + Helper.borderSize + Helper.scaleY(12)
	local maxContentHeight = math.floor(viewportBottom - panelY - reservedBottom)
	local contentHeight = math.floor(math.min(Helper.viewHeight * 0.80, maxContentHeight))
	contentHeight = math.max(120, contentHeight)
	contentHeight = math.min(contentHeight, maxContentHeight)
	local drawY = panelY + contentHeight + Helper.borderSize
	local poolVisibleHeight = contentHeight
	if (mainWidth <= 50) or (contentHeight <= 50) then
		local errTable = menu.frame:addTable(1, { tabOrder = 1, width = Helper.viewWidth * 0.6, x = Helper.viewWidth * 0.2, y = Helper.viewHeight * 0.45 })
		local row = errTable:addRow(false, { fixed = true })
		row[1]:createText("Gacha layout size invalid", { color = Color["text_error"], halign = "center", fontsize = bodyFontSize })
		menu.frame:display()
		return
	end

	menu.table_pool = menu.frame:addTable(1, {
		tabOrder = 1,
		width = sidebarWidth,
		x = panelX,
		y = panelY,
		maxVisibleHeight = poolVisibleHeight,
		reserveScrollBar = false,
		scaling = false,
		borderEnabled = false,
	})

	local poolCount = math.max(#pools, 1)
	local poolGap = math.max(2, math.min(Helper.scaleY(config.layout.poolButtonGap), 10))
	local idealPoolButtonHeight = sidebarWidth * config.layout.poolButtonHeightFactor
	local maxPoolButtonHeightBySpace = math.floor((poolVisibleHeight - (poolCount - 1) * poolGap) / poolCount)
	local poolButtonHeight = math.max(24, math.min(idealPoolButtonHeight, maxPoolButtonHeightBySpace))
	local selectedPoolRowIndex = nil

	for i, pool in ipairs(pools) do
		local poolid = pool.id
		local selected = menu.selectedPool == pool.id
		local row = menu.table_pool:addRow(poolid, { fixed = true })
		row[1]:createButton({
			width = sidebarWidth,
			height = poolButtonHeight,
			bgColor = selected and Color["icon_normal"] or Color["row_title_background"],
			highlightColor = Color["button_highlight_hidden"],
			mouseOverText = pool.name or pool.id,
		}):setIcon(pool.leftIcon or "tlt_help")
		row[1].handlers.onClick = function() return menu.selectPool(poolid) end
		if selected then
			selectedPoolRowIndex = row.index
		end
		if i < #pools then
			menu.table_pool:addEmptyRow(poolGap)
		end
	end
	if selectedPoolRowIndex and menu.table_pool.setSelectedRow then
		menu.table_pool:setSelectedRow(selectedPoolRowIndex)
	end
	if #pools == 0 then
		local row = menu.table_pool:addRow(false, { fixed = true })
		row[1]:createText("No pools configured", { color = Color["text_error"], fontsize = bodyFontSize })
	end

	local selectedPoolData = menu.getPoolData(menu.selectedPool)
	if not selectedPoolData then
		menu.frame:display()
		return
	end

	local posterTopBarHeight = Helper.scaleY(config.layout.posterTopBarHeight)
	local resourceCapsuleWidth = Helper.scaleX(config.layout.resourceCapsuleWidth)
	local resourceCapsuleGap = Helper.scaleX(config.layout.resourceCapsuleGap)
	local edgePadding = panelX
	local posterX = mainX
	local posterHeight = poolVisibleHeight
	local posterWidth = Helper.viewWidth - edgePadding - posterX
	posterHeight = math.max(120, posterHeight)
	posterWidth = math.max(240, posterWidth - Helper.borderSize * 2)
	local posterY = panelY
	local posterInfoHeight = math.max(Helper.scaleY(88), Helper.scaleY(config.layout.posterInfoHeight))
	local posterVisualHeight = math.max(64, posterHeight - posterTopBarHeight - posterInfoHeight - Helper.borderSize)

	local rightMain = menu.frame:addTable(3, {
		tabOrder = 2,
		width = posterWidth,
		x = posterX,
		y = posterY,
		maxVisibleHeight = posterHeight,
		reserveScrollBar = false,
		scaling = false,
		borderEnabled = false,
	})
	local resourceAreaWidth = resourceCapsuleWidth
	local titleAreaWidth = math.max(120, posterWidth - resourceAreaWidth - Helper.scaleX(24))
	rightMain:setColWidth(1, titleAreaWidth, false)
	rightMain:setColWidth(2, Helper.scaleX(12), false)
	rightMain:setColWidth(3, resourceCapsuleWidth, false)

	local topRow = rightMain:addRow(false, { fixed = true })
	topRow[1]:createText((selectedPoolData.name or selectedPoolData.id), {
		color = Helper.headerRow1Properties.color,
		halign = Helper.headerRow1Properties.halign,
		font = Helper.headerRow1Properties.font,
		fontsize = titleFontSize,
	})
	local selectedCurrencyKey = menu.getSelectedPoolCurrencyKey()
	topRow[3]:createButton({
		active = false,
		height = math.floor(Helper.scaleY(config.layout.posterTopBarHeight - 8)),
		bgColor = Color["button_background_solid"],
	}):setText(string.format("%s  %d", menu.getCurrencyLabel(selectedCurrencyKey, 4), menu.getCurrencyAmount(selectedCurrencyKey)), { halign = "center", fontsize = bodyFontSize })

	local posterRow = rightMain:addRow(false, { fixed = true })
	posterRow[1]:setColSpan(3):createIcon(selectedPoolData.rightPosterIcon or "solid", {
		scaling = false,
		width = math.max(64, posterWidth - Helper.borderSize * 6),
		height = posterVisualHeight,
		color = Color["icon_normal"],
	})

	local poolInfoRow = rightMain:addRow(false, { fixed = true })
	local infoTextLines = {}
	table.insert(infoTextLines, selectedPoolData.description or "")
	poolInfoRow[1]:setColSpan(3):createText(table.concat(infoTextLines, "\n"), {
		color = Color["text_normal"],
		fontsize = bodyFontSize,
		halign = "left",
	})

	local drawButtonsWidth = math.floor(mainWidth * config.layout.drawButtonsWidthFactor)
	local drawGap = Helper.scaleX(config.layout.drawButtonsGap)
	local drawColWidth = (drawButtonsWidth - drawGap - 2 * Helper.borderSize) / 2
	local currentCurrency = tonumber(menu.getCurrencyAmount(selectedCurrencyKey)) or 0
	local selectedPool = menu.getPoolData(menu.selectedPool)
	local hasPoolItems = selectedPool and type(selectedPool.items) == "table" and #selectedPool.items > 0
	local drawCost1 = menu.getPoolDrawCost(selectedPool, 1)
	local drawCost10 = menu.getPoolDrawCost(selectedPool, 10)
	local canDraw1 = hasPoolItems and (currentCurrency >= drawCost1)
	local canDraw10 = hasPoolItems and (currentCurrency >= drawCost10)
	local drawTable = menu.frame:addTable(3, {
		tabOrder = 4,
		width = drawButtonsWidth,
		x = panelX + panelWidth - drawButtonsWidth,
		y = drawY,
		reserveScrollBar = false,
		scaling = false,
		borderEnabled = false,
	})
	drawTable:setColWidth(1, drawColWidth, false)
	drawTable:setColWidth(2, drawGap, false)
	drawTable:setColWidth(3, drawColWidth, false)

	local drawRow = drawTable:addRow(true, { fixed = true })
	drawRow[1]:createButton({
		active = canDraw1,
		height = drawButtonHeight,
		highlightColor = Color["button_highlight_default"],
	}):setText(menu.getText(2), { halign = "center", fontsize = buttonFontSize })
	drawRow[1].handlers.onClick = function() return menu.requestDraw(1) end
	drawRow[3]:createButton({
		active = canDraw10,
		height = drawButtonHeight,
		highlightColor = Color["button_highlight_default"],
	}):setText(menu.getText(3), { halign = "center", fontsize = buttonFontSize })
	drawRow[3].handlers.onClick = function() return menu.requestDraw(10) end

	menu.frame:display()
end

function menu.displayResultPage()
	local result = menu.lastDrawResult or { text = "", items = {} }
	local panelWidth = math.floor(Helper.viewWidth * 0.90)
	local panelHeight = math.floor(Helper.viewHeight * 0.78)
	local panelX = math.floor((Helper.viewWidth - panelWidth) / 2)
	local panelY = menu.topLevelOffsetY + Helper.scaleY(14)

	local panel = menu.frame:addTable(1, {
		tabOrder = 20,
		width = panelWidth,
		x = panelX,
		y = panelY,
		maxVisibleHeight = panelHeight,
		reserveScrollBar = false,
		scaling = false,
		borderEnabled = true,
	})

	local title = panel:addRow(false, { fixed = true })
	title[1]:createText(menu.getText(5), {
		color = Helper.headerRow1Properties.color,
		halign = "center",
		font = Helper.headerRow1Properties.font,
		fontsize = 16,
	})

	local hasItems = type(result.items) == "table" and #result.items > 0
	if not hasItems then
		local summary = panel:addRow(false, { fixed = true })
		summary[1]:createText(result.text or "", {
			color = Color["text_normal"],
			halign = "left",
			fontsize = 12,
			wordwrap = true,
		})
	end

	if hasItems then
		local isSingle = (#result.items == 1)
		local cardsPerRow = isSingle and 1 or 5
		local cardsAreaWidth = panelWidth - Helper.scaleX(26)
		local cardGap = Helper.scaleX(8)
		local cardRowGap = Helper.scaleY(14)
		local cardTextHeight = Helper.scaleY(26)
		local contentTop = panelY + Helper.scaleY(74)
		local contentBottom = panelY + panelHeight - Helper.scaleY(64)
		local contentHeight = math.max(80, contentBottom - contentTop)
		local rowCount = math.ceil(#result.items / cardsPerRow)
		local cardSize = isSingle and math.min(Helper.scaleX(420), cardsAreaWidth) or math.floor((cardsAreaWidth - (cardsPerRow - 1) * cardGap) / cardsPerRow)
		cardSize = math.max(64, cardSize)
		if not isSingle then
			local maxByGrid = math.floor((cardsAreaWidth - 5 * cardGap) / 6)
			if maxByGrid > 0 then
				cardSize = math.min(cardSize, maxByGrid)
			end
		end
		local rowHeight = cardSize + cardTextHeight
		local totalCardsHeight = rowCount * rowHeight + math.max(0, rowCount - 1) * cardRowGap
		local cardsY = contentTop + math.max(0, math.floor((contentHeight - totalCardsHeight) / 2))

		-- Stagger layout for 10-draw:
		-- row 1: 5 cards
		-- row 2: shifted right by 1 card
		local staggerShift = isSingle and 0 or (cardSize + cardGap)
		local gridWidth = isSingle and cardSize or (6 * cardSize + 5 * cardGap)
		local baseX = panelX + math.max(0, math.floor((panelWidth - gridWidth) / 2))

		local idx = 1
		for rowIndex = 1, rowCount do
			local colsThisRow = math.min(cardsPerRow, #result.items - idx + 1)
			if colsThisRow <= 0 then
				break
			end
			local isShiftedRow = (not isSingle) and (rowIndex % 2 == 0)
			local rowShiftX = isShiftedRow and staggerShift or 0
			local rowWidth = colsThisRow * cardSize + (colsThisRow - 1) * cardGap
			local rowX = baseX + rowShiftX
			local minX = panelX + Helper.scaleX(6)
			local maxX = panelX + panelWidth - rowWidth - Helper.scaleX(6)
			rowX = math.max(minX, math.min(rowX, maxX))
			local rowY = cardsY + (rowIndex - 1) * (rowHeight + cardRowGap)

			local cards = menu.frame:addTable(colsThisRow, {
				tabOrder = 21,
				width = rowWidth,
				x = rowX,
				y = rowY,
				maxVisibleHeight = rowHeight + Helper.scaleY(4),
				reserveScrollBar = false,
				scaling = false,
				borderEnabled = false,
			})
			for c = 1, colsThisRow do
				cards:setColWidth(c, cardSize, false)
			end

			local cardRow = cards:addRow(false, { fixed = true })
			local textRow = cards:addRow(false, { fixed = true })
			for col = 1, colsThisRow do
				local entry = result.items[idx]
				local iconName = (entry and entry.icon) or "tlt_help"
				cardRow[col]:createIcon(iconName, {
					width = cardSize,
					height = cardSize,
					scaling = false,
					color = Color["icon_normal"],
				})
				textRow[col]:createText((entry and entry.name) or "", {
					color = menu.getRarityColor(entry and entry.rarity),
					halign = "center",
					fontsize = 13,
				})
				idx = idx + 1
			end
		end
	end

	local bottom = menu.frame:addTable(1, {
		tabOrder = 23,
		width = Helper.scaleX(240),
		x = panelX + panelWidth - Helper.scaleX(240),
		y = panelY + panelHeight - Helper.scaleY(48),
		reserveScrollBar = false,
		scaling = false,
		borderEnabled = false,
	})
	local backRow = bottom:addRow(true, { fixed = true })
	backRow[1]:createButton({
		height = Helper.scaleY(40),
		highlightColor = Color["button_highlight_default"],
	}):setText(menu.getText(11), { halign = "center", fontsize = 12 })
	backRow[1].handlers.onClick = function()
		menu.mode = "wish"
		menu.showResultPopup = false
		PlaySound("ui_positive_select")
		menu.display()
	end
end

function menu.requestDraw(drawCount)
	if menu.drawInProgress then
		return
	end
	menu.drawInProgress = true

	drawCount = tonumber(drawCount) or 1
	drawCount = (drawCount >= 10) and 10 or 1

	local poolid = menu.selectedPool or ""
	if poolid == "" then
		menu.drawInProgress = false
		return
	end
	PlaySound("ui_positive_select")
	menu.pendingDrawPoolId = poolid

	local selectedPool = menu.getPoolData(poolid)
	local currencyKey = menu.getSelectedPoolCurrencyKey()
	local totalCost = menu.getPoolDrawCost(selectedPool, drawCount)
	local currentCurrency = tonumber(menu.getCurrencyAmount(currencyKey)) or 0
	if currentCurrency < totalCost then
		menu.drawInProgress = false
		menu.onDrawResult(nil, string.format("fail|not_enough_currency|%s|%d|", poolid, currentCurrency))
		return
	end

	local pool = selectedPool
	if not pool or type(pool.items) ~= "table" or #pool.items == 0 then
		menu.drawInProgress = false
		menu.onDrawResult(nil, string.format("fail|empty_pool|%s|%d|", poolid, currentCurrency))
		return
	end

	if AddUITriggeredEvent then
		local guarantee = (type(pool.guarantee) == "table") and pool.guarantee or {}
		local tenPullMinRarity = tonumber(guarantee.tenPullMinRarity) or 0
		local pityRarity = tonumber(guarantee.pityRarity) or 0
		local pityThreshold = tonumber(guarantee.pityThreshold) or 0
		if tenPullMinRarity < 0 then tenPullMinRarity = 0 end
		if pityRarity < 0 then pityRarity = 0 end
		if pityThreshold < 0 then pityThreshold = 0 end

		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawPoolId", poolid)
		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawCurrencyKey", currencyKey)
		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawDefault", menu.getCurrencyDefaultAmount(currencyKey))
		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawCost", totalCost)
		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawCount", drawCount)
		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawTenPullMinRarity", tenPullMinRarity)
		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawPityRarity", pityRarity)
		AddUITriggeredEvent("GS_GachaMenu", "GS_SetDrawPityThreshold", pityThreshold)
		AddUITriggeredEvent("GS_GachaMenu", "GS_ResetDrawItems")
		for _, item in ipairs(pool.items) do
			local ware = tostring(item.ware or "")
			if ware ~= "" then
				local weight = tonumber(item.probability) or tonumber(item.weight) or 0
				local rarity = tonumber(item.rarity) or 1
				if weight <= 0 then
					weight = 1
				end
				if rarity < 0 then
					rarity = 0
				end
				-- DebugError(string.format("Gacha send item: ware=%s weight=%s", ware, tostring(weight)))
				AddUITriggeredEvent("GS_GachaMenu", "GS_AddDrawItemCode", ware)
				AddUITriggeredEvent("GS_GachaMenu", "GS_AddDrawItemWeight", weight)
				AddUITriggeredEvent("GS_GachaMenu", "GS_AddDrawItemRarity", rarity)
			end
		end
		AddUITriggeredEvent("GS_GachaMenu", "GS_DrawRequest")
	else
		menu.drawInProgress = false
		menu.onDrawResult(nil, string.format("fail|ui_event_missing|%s|%d|", poolid, currentCurrency))
		return
	end
end

function menu.onCurrency(...)
	local argc = select("#", ...)
	local parsed = nil
	for i = 1, argc do
		local v = select(i, ...)
		local s = tostring(v)
		if type(v) == "number" then
			parsed = tonumber(v)
		elseif string.match(s, "^%s*-?%d+%s*$") then
			parsed = tonumber(s)
		end
	end
	local key, amount = nil, nil
	for i = 1, argc do
		local v = select(i, ...)
		if type(v) == "string" and string.find(v, "|", 1, true) then
			local k, n = string.match(v, "^([^|]+)|(-?%d+)$")
			if k and n then
				key = k
				amount = tonumber(n)
				break
			end
		end
	end
	if key and amount ~= nil then
		menu.currencyByKey = menu.currencyByKey or {}
		menu.currencyByKey[key] = amount
		if key == menu.getSelectedPoolCurrencyKey() then
			menu.currencyAmount = amount
		end
		menu.currencySyncLoaded = true
	elseif parsed ~= nil then
		menu.currencyAmount = parsed
		local selectedKey = menu.getSelectedPoolCurrencyKey()
		menu.currencyByKey = menu.currencyByKey or {}
		menu.currencyByKey[selectedKey] = parsed
		menu.currencySyncLoaded = true
	end
	if menu.frame then
		menu.display()
	end
end

function menu.onDrawResult(_, payload)
	menu.drawInProgress = false
	local text = tostring(payload or "")
	local parts = {}
	for p in string.gmatch(text, "([^|]+)") do
		table.insert(parts, p)
	end
	local ok = parts[1] == "ok"
	local newCurrency = tonumber(parts[4]) or menu.currencyAmount or 0
	menu.currencyAmount = newCurrency

	if ok then
		local rewardsRaw = parts[5] or ""
		local rewardItems = {}
		local poolid = menu.pendingDrawPoolId or menu.selectedPool
		for entry in string.gmatch(rewardsRaw, "([^,]+)") do
			local ware, amount = string.match(entry, "([^:]+):(%d+)")
			if ware and amount then
				local n = tonumber(amount) or 0
				local rarity = menu.getRarityForWare(poolid, ware)
				local poolItem = menu.getPoolItemByWare(poolid, ware)
				local name = ware
				if GetWareData then
					local status, wareName = pcall(GetWareData, ware, "name")
					if status and type(wareName) == "string" and wareName ~= "" then
						name = wareName
					end
				end
				table.insert(rewardItems, {
					name = name,
					amount = n,
					rarity = rarity,
					icon = (poolItem and poolItem.icon) or "tlt_help",
				})
			end
		end
		table.sort(rewardItems, function(a, b)
			if (a.rarity or 0) == (b.rarity or 0) then
				return tostring(a.name) < tostring(b.name)
			end
			return (a.rarity or 0) > (b.rarity or 0)
		end)
		if #rewardItems == 0 then
			table.insert(rewardItems, {
				name = menu.getText(5),
				amount = 0,
				rarity = 1,
				icon = "tlt_help",
			})
		end
		local summary = ""
		if #rewardItems > 0 then
			local counts = {}
			for _, it in ipairs(rewardItems) do
				counts[it.name] = (counts[it.name] or 0) + (it.amount or 0)
			end
			local parts2 = {}
			for n, c in pairs(counts) do
				table.insert(parts2, string.format("%s x%s", n, tostring(c)))
			end
			table.sort(parts2)
			summary = table.concat(parts2, ", ")
		end
		local header = string.format("%s (%s)", menu.getText(5), tostring(parts[3] or "1"))
		menu.lastDrawResult = {
			text = (summary ~= "") and (header .. ": " .. summary) or header,
			items = rewardItems,
		}
	else
		local reason = parts[2] or "failed"
		menu.lastDrawResult = { text = string.format("%s: %s", menu.getText(6), reason), items = {} }
	end
	menu.showResultPopup = true
	menu.mode = "result"
	menu.display()
end

function menu.selectPool(poolid)
	if menu.selectedPool == poolid then
		return
	end
	menu.selectedPool = poolid
	PlaySound("ui_positive_select")
	local currencyKey = menu.getSelectedPoolCurrencyKey()
	menu.currencyAmount = menu.getCurrencyAmount(currencyKey)
	menu.queryCurrencyKey(currencyKey, menu.getCurrencyDefaultAmount(currencyKey))
	menu.display()
end

function menu.onTabScroll(direction)
	if direction == "right" then
		Helper.scrollTopLevel(menu, "gacha", 1)
	elseif direction == "left" then
		Helper.scrollTopLevel(menu, "gacha", -1)
	end
end

function menu.onInputModeChanged(_, mode)
	menu.display()
end

function menu.onUpdate()
	if menu.frame then
		menu.frame:update()
	end
end

function menu.onCloseElement(dueToClose)
	Helper.closeMenu(menu, dueToClose)
	menu.cleanup()
end

init()

