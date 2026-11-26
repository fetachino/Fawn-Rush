--!nonstrict
-- Honest shop. Only configured offers are drawn; each card renders its server-owned disclosure verbatim.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIConfig = require(Shared.Config.UIConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)

local Theme = require(script.Parent.Parent.Theme)
local Components = require(script.Parent.Parent.Components)

local Shop = {}
local TABS = { "Acorns", "Passes", "Extras" }

local function tabForOffer(offer): string
	if offer.gamepassId ~= nil then return "Passes" end
	if offer.kind == "acorns" then return "Acorns" end
	return "Extras"
end

local function priceLine(offer): string
	local line = ("R$ %d"):format(offer.robux)
	if offer.kind == "acorns" and offer.acorns and offer.robux > 0 then
		line ..= ("  ·  %d acorns  ·  %.2f per Robux"):format(offer.acorns, offer.acorns / offer.robux)
	end
	return line
end

function Shop.create(parent: Instance, callbacks): any
	local frame = Instance.new("Frame")
	frame.Name = "ShopScreen"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.colors.bgDeep
	frame.Visible = false
	frame.Parent = parent

	local title = Components.label({ parent = frame, name = "Title", text = "SHOP", font = Theme.fonts.black, textSize = Theme.type.h1, color = Theme.colors.gold, position = UDim2.fromScale(0.5, 0.12), anchor = Vector2.new(0.5, 0.5), size = UDim2.fromScale(0.6, 0) })
	local back = Components.button({ parent = frame, name = "Back", text = "BACK", size = UDim2.fromOffset(116, 52), position = UDim2.fromScale(0.08, 0.10), anchor = Vector2.new(0, 0.5), onClick = callbacks.onBack })
	local tabs = {}
	local selectedTab = TABS[1]
	local body = Components.panel({ name = "ShopBody", parent = frame, size = UDim2.fromScale(0.9, 0.58), position = UDim2.fromScale(0.5, 0.51), anchor = Vector2.new(0.5, 0.5), color = Theme.colors.surface1, stroke = true })
	local message = Components.label({ name = "EmptyState", parent = body, text = "", font = Theme.fonts.bold, textSize = Theme.type.h2, color = Theme.colors.inkHigh, wrapped = true, position = UDim2.fromScale(0.5, 0.42), anchor = Vector2.new(0.5, 0.5), size = UDim2.new(0.84, 0, 0, 100) })
	local note = Components.label({ name = "ShopNote", parent = body, text = "Prices are set by Roblox and the server. Acorn amounts are fixed and shown before purchase.", font = Theme.fonts.medium, textSize = Theme.type.small, color = Theme.colors.inkMid, wrapped = true, position = UDim2.fromScale(0.5, 0.92), anchor = Vector2.new(0.5, 1), size = UDim2.new(0.88, 0, 0, 40) })
	local tabRow = Instance.new("Frame")
	tabRow.Name = "ShopTabs"
	tabRow.BackgroundTransparency = 1
	tabRow.Size = UDim2.new(0.82, 0, 0, 60)
	tabRow.Position = UDim2.fromScale(0.5, 0.14)
	tabRow.AnchorPoint = Vector2.new(0.5, 0.5)
	tabRow.Parent = body

	local list = Instance.new("ScrollingFrame")
	list.Name = "Offers"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(14, 56)
	list.Size = UDim2.new(1, -28, 1, -104)
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 4
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = body
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list

	local function clearRows()
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end

	local function addRow(offer, index: number)
		local row = Instance.new("Frame")
		row.Name = "Offer_" .. offer.id
		row.Size = UDim2.new(1, -6, 0, 92)
		row.BackgroundColor3 = Theme.colors.surface2
		row.BackgroundTransparency = 0.15
		row.BorderSizePixel = 0
		row.LayoutOrder = index
		row.Parent = list
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, Theme.radius.md)
		local name = Components.label({ parent = row, name = "Name", text = offer.name, font = Theme.fonts.bold, textSize = Theme.type.body, color = Theme.colors.inkHigh, position = UDim2.fromOffset(12, 8), size = UDim2.new(1, -120, 0, 22) })
		local price = Components.label({ parent = row, name = "Price", text = priceLine(offer), font = Theme.fonts.bold, textSize = Theme.type.small, color = Theme.colors.gold, position = UDim2.fromOffset(12, 30), size = UDim2.new(1, -120, 0, 18) })
		local disclosure = Components.label({ parent = row, name = "Disclosure", text = offer.disclosure, font = Theme.fonts.medium, textSize = Theme.type.tiny, color = Theme.colors.inkMid, wrapped = true, position = UDim2.fromOffset(12, 50), size = UDim2.new(1, -120, 0, 34) })
		local buy = Components.button({
			parent = row, name = "Buy", text = "BUY", variant = "primary",
			size = UDim2.fromOffset(88, 38), position = UDim2.new(1, -12, 0.5, 0), anchor = Vector2.new(1, 0.5),
			onClick = function()
				if callbacks.onPurchase then
					callbacks.onPurchase(offer)
				end
			end,
		})
		_ = name
		_ = price
		_ = disclosure
		_ = buy
	end

	local function refresh()
		clearRows()
		local shown = 0
		for _, offer in ipairs(MonetizationConfig.visible()) do
			if tabForOffer(offer) == selectedTab then
				shown += 1
				addRow(offer, shown)
			end
		end
		message.Visible = shown == 0
		message.Text = selectedTab == "Acorns" and "No acorn packs are configured."
			or selectedTab == "Passes" and "No passes are configured."
			or "No extra products are configured."
		listLayout:ApplyLayout()
		list.CanvasSize = UDim2.fromOffset(0, math.max(0, shown * 100 - 8))
		for name, handle in pairs(tabs) do
			handle.setSelected(name == selectedTab)
		end
	end

	local function setTab(tabName: string)
		selectedTab = tabName
		refresh()
	end

	for index, tabName in ipairs(TABS) do
		tabs[tabName] = Components.button({
			parent = tabRow,
			name = tabName .. "Tab",
			text = tabName,
			size = UDim2.fromScale(0.32, 1),
			position = UDim2.fromScale((index - 1) * 0.34, 0),
			anchor = Vector2.new(0, 0),
			onClick = function() setTab(tabName) end,
		})
	end

	local function layout(viewport: Vector2, insets)
		local metrics = UIConfig.safeFrameMetrics(viewport, insets)
		local compact = metrics.compact
		local portrait = metrics.portrait
		title.Position = UDim2.fromScale(0.5, compact and 0.18 or (portrait and 0.15 or 0.12))
		title.Size = UDim2.fromScale(portrait and 0.78 or 0.62, 0)
		title.TextSize = Theme.resolveTextSize(compact and Theme.type.h2 or Theme.type.h1)
		title:SetAttribute("ThemeBaseTextSize", compact and Theme.type.h2 or Theme.type.h1)
		back.instance.Position = UDim2.fromScale(0.04, 0.07)
		back.instance.Size = UDim2.fromOffset(compact and 96 or 116, compact and 44 or 52)
		body.Size = UDim2.fromScale(portrait and 0.94 or 0.90, compact and 0.68 or 0.62)
		body.Position = UDim2.fromScale(0.5, compact and 0.60 or (portrait and 0.55 or 0.53))
		tabRow.Size = UDim2.new(0.88, 0, 0, compact and 52 or 60)
		tabRow.Position = UDim2.fromScale(0.5, 0.15)
		message.Position = UDim2.fromScale(0.5, 0.42)
		message.Size = UDim2.new(0.88, 0, 0, compact and 84 or 100)
		note.Position = UDim2.fromScale(0.5, 0.94)
		note.Size = UDim2.new(0.88, 0, 0, compact and 56 or 44)
		list.Size = UDim2.new(1, -28, 1, -104)
	end

	local api = { instance = frame }
	function api.show()
		frame.Visible = true
		refresh()
	end
	function api.hide()
		frame.Visible = false
	end
	function api.layout(viewport: Vector2, insets)
		layout(viewport, insets)
	end
	function api.setTab(tabName: string)
		if table.find(TABS, tabName) then
			setTab(tabName)
		end
	end
	function api.refresh()
		refresh()
	end
	layout(Vector2.new(1280, 720))
	refresh()
	return api
end

return Shop