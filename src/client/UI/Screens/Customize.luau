--!nonstrict
-- Ownership-driven cosmetic inventory. Equipping is free after unlock; meshes are pending art, so
-- cards present name, rarity, price and fit warnings without inventing asset ids.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIConfig = require(Shared.Config.UIConfig)
local CosmeticConfig = require(Shared.Config.CosmeticConfig)
local CosmeticRules = require(Shared.Progression.CosmeticRules)
local AnimalConfig = require(Shared.Config.AnimalConfig)

local Theme = require(script.Parent.Parent.Theme)
local Components = require(script.Parent.Parent.Components)

local Customize = {}

function Customize.create(parent: Instance, callbacks): any
	local frame = Instance.new("Frame")
	frame.Name = "CustomizeScreen"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.colors.bgDeep
	frame.Visible = false
	frame.Parent = parent

	local title = Components.label({ parent = frame, name = "Title", text = "CUSTOMISE", font = Theme.fonts.black, textSize = Theme.type.h1, color = Theme.colors.gold, position = UDim2.fromScale(0.5, 0.10), anchor = Vector2.new(0.5, 0.5), size = UDim2.new(0.6, 0, 0, 44) })
	local back = Components.button({ parent = frame, name = "Back", text = "BACK", size = UDim2.fromOffset(104, 46), position = UDim2.fromScale(0.05, 0.10), anchor = Vector2.new(0, 0.5), onClick = callbacks.onBack, textSize = Theme.type.body })
	local balance = Components.label({ parent = frame, name = "Balance", text = "", font = Theme.fonts.bold, textSize = Theme.type.body, color = Theme.colors.gold, position = UDim2.fromScale(0.95, 0.10), anchor = Vector2.new(1, 0.5), size = UDim2.new(0.32, 0, 0, 24), alignX = Enum.TextXAlignment.Right })
	local tabs = Instance.new("Frame")
	tabs.Name = "SlotTabs"
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.new(0.05, 0, 0, 84)
	tabs.Size = UDim2.new(0.90, 0, 0, 88)
	tabs.Parent = frame
	local panel = Components.panel({ name = "Items", parent = frame, size = UDim2.fromScale(0.90, 0.50), position = UDim2.fromScale(0.05, 0), color = Theme.colors.surface1, stroke = true })
	local summary = Components.label({ parent = panel, name = "Summary", text = "", font = Theme.fonts.medium, textSize = Theme.type.small, color = Theme.colors.inkMid, position = UDim2.fromOffset(14, 10), size = UDim2.new(1, -110, 0, 20), alignX = Enum.TextXAlignment.Left })
	local status = Components.label({ parent = frame, name = "Status", text = "", font = Theme.fonts.medium, textSize = Theme.type.small, color = Theme.colors.gold, position = UDim2.new(0.5, 0, 1, -44), anchor = Vector2.new(0.5, 0), size = UDim2.new(0.88, 0, 0, 36), wrapped = true })

	local snapshot = nil
	local selectedSlot = "Hat"
	local busy = false
	local confirmId = nil
	local setStatus, refresh, choose

	local unequip = Components.button({ parent = panel, name = "Unequip", text = "UNEQUIP", size = UDim2.fromOffset(96, 30), position = UDim2.new(1, -14, 0, 8), anchor = Vector2.new(1, 0), textSize = Theme.type.tiny, onClick = function()
		if busy then return end
		local selected = snapshot and CosmeticRules.selectedFor(snapshot, selectedSlot) or nil
		if selected then
			callbacks.onEquip(selectedSlot, nil)
		end
	end })
	local slotButtons = {}
	for index, slot in ipairs(CosmeticConfig.SLOTS) do
		local button = Components.button({
			parent = tabs, name = "Slot_" .. slot.id, text = slot.label,
			size = UDim2.fromOffset(86, 38), textSize = Theme.type.tiny,
			onClick = function()
				if busy then return end
				selectedSlot = slot.id
				confirmId = nil
				setStatus(nil)
				refresh()
			end,
		})
		slotButtons[index] = button
	end

	local grid = Instance.new("Frame")
	grid.Name = "ItemGrid"
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromOffset(12, 38)
	grid.Size = UDim2.new(1, -24, 1, -48)
	grid.Parent = panel
	local itemButtons = {}
	for index = 1, 6 do
		local button = Components.button({
			parent = grid, name = "Item_" .. index, text = "",
			size = UDim2.fromScale(0.49, 0.30), textSize = Theme.type.tiny, wrapped = true,
			onClick = function() choose(index) end,
		})
		itemButtons[index] = button
	end

	function setStatus(message: string?, isError: boolean?)
		status.Text = message or ""
		status.TextColor3 = isError and Theme.colors.danger or Theme.colors.gold
	end

	local function itemCardText(item, owned, selected, warning): string
		local stateText
		if selected then
			stateText = "EQUIPPED"
		elseif owned then
			stateText = "TAP TO EQUIP"
		elseif confirmId == item.id then
			stateText = ("CONFIRM · %d"):format(item.price)
		else
			stateText = ("UNLOCK · %d"):format(item.price)
		end
		local text = item.name .. "\n" .. item.rarity .. " · " .. stateText
		if warning then
			text ..= "\n" .. warning
		end
		return text
	end

	function refresh()
		local owned = snapshot and snapshot.cosmetics and snapshot.cosmetics.owned or {}
		local selected = snapshot and CosmeticRules.selectedFor(snapshot, selectedSlot) or nil
		local animalId = snapshot and snapshot.animals and snapshot.animals.selected or "deer"
		local animal = AnimalConfig.animals[animalId]
		balance.Text = snapshot and snapshot.currencies and (("%d acorns"):format(snapshot.currencies.acorns or 0)) or ""
		summary.Text = (animal and animal.name or "Animal") .. " · " .. selectedSlot
		local items = CosmeticConfig.forSlot(selectedSlot)
		for index, button in ipairs(itemButtons) do
			local item = items[index]
			button.instance.Visible = item ~= nil
			if item then
				local isOwned = owned[item.id] == true
				local isSelected = selected == item.id
				local warning = CosmeticRules.warningFor(animalId, item.id)
				button.setText(itemCardText(item, isOwned, isSelected, warning))
				button.setSelected(isSelected)
				button.setEnabled(not busy)
			end
		end
		unequip.setEnabled(not busy and selected ~= nil)
		for _, button in ipairs(slotButtons) do
			button.setEnabled(not busy)
		end
		for _, button in ipairs(slotButtons) do
			button.setSelected(false)
		end
		local activeIndex = 1
		for index, slot in ipairs(CosmeticConfig.SLOTS) do
			if slot.id == selectedSlot then
				activeIndex = index
				break
			end
		end
		if slotButtons[activeIndex] then
			slotButtons[activeIndex].setSelected(true)
		end
	end

	function choose(index: number)
		if busy or not snapshot then return end
		local item = CosmeticConfig.forSlot(selectedSlot)[index]
		if not item then return end
		local owned = CosmeticRules.owned(snapshot, item.id)
		if owned then
			local selected = CosmeticRules.selectedFor(snapshot, selectedSlot)
			confirmId = nil
			setStatus(nil)
			local nextItem = item.id
			if selected == item.id then
				nextItem = nil
			end
			callbacks.onEquip(selectedSlot, nextItem)
			return
		end
		if confirmId ~= item.id then
			confirmId = item.id
			local warning = CosmeticRules.warningFor(snapshot.animals and snapshot.animals.selected or "deer", item.id)
			setStatus((warning and (warning .. " · ") or "") .. ("Tap again to unlock for %d acorns."):format(item.price))
			refresh()
			return
		end
		confirmId = nil
		callbacks.onBuy(item.id)
	end

	local function layout(viewport: Vector2, insets)
		local metrics = UIConfig.safeFrameMetrics(viewport, insets)
		local compact = metrics.compact
		local portrait = metrics.portrait
		title.Position = UDim2.fromScale(0.5, compact and 0.07 or 0.08)
		title.Size = UDim2.new(portrait and 0.60 or 0.50, 0, 0, compact and 36 or 44)
		title.TextSize = Theme.resolveTextSize(compact and Theme.type.h2 or Theme.type.h1)
		title:SetAttribute("ThemeBaseTextSize", compact and Theme.type.h2 or Theme.type.h1)
		back.instance.Position = UDim2.fromScale(0.04, compact and 0.07 or 0.08)
		back.instance.Size = UDim2.fromOffset(compact and 88 or 104, compact and 40 or 46)
		balance.Position = UDim2.fromScale(0.96, compact and 0.07 or 0.08)
		balance.Size = UDim2.new(compact and 0.34 or 0.30, 0, 0, 22)
		tabs.Position = UDim2.new(0.04, 0, 0, compact and 66 or 76)
		tabs.Size = UDim2.new(0.92, 0, 0, compact and 78 or 86)
		local tabWidth = (0.92 * viewport.X - 8 * 6) / 5
		for index, button in ipairs(slotButtons) do
			local column = (index - 1) % 5
			local row = math.floor((index - 1) / 5)
			button.instance.Position = UDim2.fromOffset(column * (tabWidth + 8), row * (compact and 38 or 42))
			button.instance.Size = UDim2.fromOffset(math.max(52, tabWidth), compact and 34 or 38)
		end
		panel.Position = UDim2.new(0.04, 0, 0, compact and 154 or 170)
		panel.Size = UDim2.new(0.92, 0, 1, -(compact and 208 or 226))
		status.Position = UDim2.new(0.5, 0, 1, compact and -48 or -54)
		status.Size = UDim2.new(0.90, 0, 0, compact and 40 or 44)
		local gridHeight = panel.AbsoluteSize.Y - 48
		local rowHeight = math.clamp((gridHeight - 16) / 3, 58, 92)
		local gridWidth = grid.AbsoluteSize.X > 0 and grid.AbsoluteSize.X or math.max(180, viewport.X * 0.92 - 24)
		for index, button in ipairs(itemButtons) do
			local column = (index - 1) % 2
			local row = math.floor((index - 1) / 2)
			button.instance.Position = UDim2.fromOffset(column * (gridWidth * 0.49 + 6), row * (rowHeight + 6))
			button.instance.Size = UDim2.new(0.49, 0, 0, rowHeight)
		end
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
	function api.setProfile(nextSnapshot)
		snapshot = type(nextSnapshot) == "table" and nextSnapshot or nil
		refresh()
	end
	function api.setBusy(value: boolean)
		busy = value == true
		refresh()
	end
	function api.setStatus(message: string?, isError: boolean?)
		setStatus(message, isError)
	end
	function api.setSlot(slot: string)
		if CosmeticConfig.SLOT_IDS[slot] then
			selectedSlot = slot
			confirmId = nil
			refresh()
		end
	end
	function api.selectedSlot(): string
		return selectedSlot
	end
	function api.choose(index: number)
		choose(index)
	end
	layout(Vector2.new(1280, 720))
	return api
end

return Customize