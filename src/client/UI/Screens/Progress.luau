--!nonstrict
-- Tasks and rewards: missions, achievements and the seven-day daily schedule. Read-only projection of
-- ProfileSync; claims are requests to the server, never local grants.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIConfig = require(Shared.Config.UIConfig)
local RewardViewRules = require(Shared.Progression.RewardViewRules)
local ProfileViewRules = require(Shared.Progression.ProfileViewRules)

local Theme = require(script.Parent.Parent.Theme)
local Components = require(script.Parent.Parent.Components)

local ProgressScreen = {}

local TABS = {
	{ id = "missions", label = "MISSIONS" },
	{ id = "achievements", label = "ACHIEVEMENTS" },
	{ id = "daily", label = "DAILY" },
}

local function clearChildren(parent)
	for _, child in ipairs(parent:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") or child:IsA("TextButton") then
			child:Destroy()
		end
	end
end

local function addRow(content, order: number, row)
	local item = Instance.new("Frame")
	item.Name = row.kind .. "_" .. tostring(row.id or row.slot)
	item.LayoutOrder = order
	item.Size = UDim2.new(1, -8, 0, 76)
	item.BackgroundColor3 = row.state == "ready" and Theme.colors.surface3 or Theme.colors.surface2
	item.BorderSizePixel = 0
	item.Parent = content
	Instance.new("UICorner", item).CornerRadius = UDim.new(0, Theme.radius.sm)

	local title = Components.label({
		name = "Title", parent = item, text = row.title, font = Theme.fonts.bold,
		textSize = Theme.type.body, color = Theme.colors.inkHigh, alignX = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(14, 7), size = UDim2.new(1, -180, 0, 22),
	})
	title.TextTruncate = Enum.TextTruncate.AtEnd
	Components.label({
		name = "Detail", parent = item, text = row.detail, font = Theme.fonts.medium,
		textSize = Theme.type.small, color = Theme.colors.inkLow, alignX = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(14, 29), size = UDim2.new(1, -180, 0, 18),
	})
	local stateText = row.state == "ready" and "READY"
		or row.state == "claimed" and "CLAIMED"
		or row.state == "today" and "TODAY"
		or row.state == "locked" and "LOCKED"
		or row.state == "upcoming" and "UPCOMING"
		or ("%d%%"):format(math.floor((row.ratio or 0) * 100))
	local stateColor = row.state == "ready" and Theme.colors.gold
		or row.state == "claimed" and Theme.colors.success
		or row.state == "today" and Theme.colors.gold
		or Theme.colors.inkLow
	Components.label({
		name = "State", parent = item, text = stateText, font = Theme.fonts.bold,
		textSize = Theme.type.small, color = stateColor, alignX = Enum.TextXAlignment.Right,
		position = UDim2.new(1, -112, 0, 8), size = UDim2.fromOffset(98, 20),
	})
	local reward = Components.label({
		name = "Reward", parent = item, text = row.reward, font = Theme.fonts.medium,
		textSize = Theme.type.small, color = Theme.colors.inkMid, alignX = Enum.TextXAlignment.Right,
		position = UDim2.new(1, -132, 0, 30), size = UDim2.fromOffset(118, 18),
	})
	reward.TextTruncate = Enum.TextTruncate.AtEnd
	if row.ratio then
		local track = Instance.new("Frame")
		track.Name = "Progress"
		track.Position = UDim2.fromOffset(14, 58)
		track.Size = UDim2.new(1, -32, 0, 5)
		track.BackgroundColor3 = Theme.colors.surface1
		track.BorderSizePixel = 0
		track.Parent = item
		Instance.new("UICorner", track).CornerRadius = UDim.new(0, 3)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(math.clamp(row.ratio, 0, 1), 1)
		fill.BackgroundColor3 = row.state == "claimed" and Theme.colors.success or Theme.colors.gold
		fill.BorderSizePixel = 0
		fill.Parent = track
		Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 3)
	end
	return item
end

function ProgressScreen.create(parent: Instance, callbacks): any
	local frame = Instance.new("Frame")
	frame.Name = "ProgressScreen"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.colors.bgDeep
	frame.Visible = false
	frame.Parent = parent

	local title = Components.label({
		name = "Title", parent = frame, text = "TASKS & REWARDS", font = Theme.fonts.black,
		textSize = Theme.type.h1, color = Theme.colors.gold,
		position = UDim2.fromScale(0.5, 0.08), anchor = Vector2.new(0.5, 0.5), size = UDim2.new(0.92, 0, 0, 42),
	})
	local back = Components.button({
		name = "Back", parent = frame, text = "BACK", size = UDim2.fromOffset(104, 46),
		position = UDim2.fromScale(0.04, 0.075), anchor = Vector2.new(0, 0.5), onClick = callbacks.onBack,
	})
	local balance = Components.label({
		name = "Balance", parent = frame, text = "", font = Theme.fonts.bold,
		textSize = Theme.type.small, color = Theme.colors.inkHigh, alignX = Enum.TextXAlignment.Right,
		position = UDim2.fromScale(0.96, 0.075), anchor = Vector2.new(1, 0.5), size = UDim2.new(0.34, 0, 0, 24),
	})

	local activeTab = "missions"
	local snapshot = nil
	local busy = nil
	local tabReady = { missions = 0, achievements = 0, daily = false }
	local selectTab
	local tabButtons = {}
	for index, tab in ipairs(TABS) do
		local button = Components.button({
			name = tab.id .. "Tab", parent = frame, text = tab.label, textSize = Theme.type.tiny,
			size = UDim2.new(0.30, 0, 0, 46),
			position = UDim2.fromScale(0.04 + (index - 1) * 0.32, 0.17),
			anchor = Vector2.new(0, 0.5),
			onClick = function() selectTab(tab.id) end,
		})
		tabButtons[tab.id] = button
	end

	local claim = Components.button({
		name = "ClaimButton", parent = frame, text = "NO CLAIMS", variant = "primary",
		size = UDim2.fromOffset(220, 48), position = UDim2.fromScale(0.5, 0.235),
		anchor = Vector2.new(0.5, 0.5), onClick = function()
			if activeTab == "missions" then
				callbacks.onClaimMissions()
			elseif activeTab == "achievements" then
				callbacks.onClaimAchievements()
			else
				callbacks.onClaimDaily()
			end
		end,
	})
	claim.setEnabled(false)
	local status = Components.label({
		name = "Status", parent = frame, text = "", font = Theme.fonts.medium,
		textSize = Theme.type.small, color = Theme.colors.inkLow,
		position = UDim2.fromScale(0.5, 0.285), anchor = Vector2.new(0.5, 0.5), size = UDim2.new(0.9, 0, 0, 22),
	})

	local content = Instance.new("ScrollingFrame")
	content.Name = "RewardList"
	content.Size = UDim2.fromScale(0.94, 0.62)
	content.Position = UDim2.fromScale(0.5, 0.63)
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 6
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.ScrollingDirection = Enum.ScrollingDirection.Y
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.Parent = frame
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = content

	local function rowForTab(id)
		if id == "missions" then
			local rows = {}
			for _, row in ipairs(RewardViewRules.missionRows(snapshot, "daily")) do
				table.insert(rows, row)
			end
			for _, row in ipairs(RewardViewRules.missionRows(snapshot, "weekly")) do
				table.insert(rows, row)
			end
			return rows
		elseif id == "achievements" then
			return RewardViewRules.achievementRows(snapshot)
		end
		return RewardViewRules.dailySlots(snapshot)
	end

	local function updateClaim()
		local action = activeTab == "missions" and "claim_missions"
			or activeTab == "achievements" and "claim_achievements"
			or "claim_daily"
		if busy == action then
			claim.setText("CLAIMING…")
			claim.setEnabled(false)
			return
		end
		if activeTab == "daily" then
			if tabReady.daily then
				claim.setText("CLAIM DAILY")
				claim.setEnabled(true)
			else
				claim.setText(snapshot and snapshot.dailyReward and snapshot.dailyReward.claimedToday and "CLAIMED TODAY" or "NO DAILY REWARD")
				claim.setEnabled(false)
			end
			return
		end
		local count = tabReady[activeTab] or 0
		claim.setText(count > 0 and ("CLAIM ALL  ·  %d"):format(count) or "NO CLAIMS READY")
		claim.setEnabled(count > 0)
	end

	local function render()
		clearChildren(content)
		local rows = rowForTab(activeTab)
		for index, row in ipairs(rows) do
			addRow(content, index, row)
		end
		updateClaim()
	end

	selectTab = function(id: string)
		if not tabButtons[id] then return end
		activeTab = id
		for tabId, button in pairs(tabButtons) do
			button.setSelected(tabId == id)
		end
		render()
	end

	local api = { instance = frame }
	function api.setProfile(value)
		snapshot = type(value) == "table" and value or nil
		local summary = RewardViewRules.summary(snapshot)
		tabReady.missions = summary.missions
		tabReady.achievements = summary.achievements
		tabReady.daily = summary.daily > 0
		if snapshot then
			balance.Text = ("%s acorns"):format(ProfileViewRules.formatCount(snapshot.currencies and snapshot.currencies.acorns or 0))
		else
			balance.Text = ""
		end
		for _, tab in ipairs(TABS) do
			local count = tabReady[tab.id]
			local suffix = count == true and "" or (type(count) == "number" and count > 0 and (" · %d"):format(count) or "")
			tabButtons[tab.id].setText(tab.label .. suffix)
		end
		render()
	end
	function api.setBusy(action: string?, value: boolean)
		busy = value and action or nil
		updateClaim()
	end
	function api.setStatus(text: string?, isError: boolean?)
		status.Text = text or ""
		status.TextColor3 = isError and Theme.colors.danger or Theme.colors.inkLow
	end
	function api.setTab(id: string)
		selectTab(id)
	end
	function api.show()
		frame.Visible = true
		selectTab(activeTab)
	end
	function api.hide()
		frame.Visible = false
	end
	function api.layout(viewport: Vector2, insets)
		local metrics = UIConfig.safeFrameMetrics(viewport, insets)
		local compact = metrics.compact
		title.Position = UDim2.fromScale(0.5, compact and 0.10 or 0.08)
		title.TextSize = Theme.resolveTextSize(compact and Theme.type.h2 or Theme.type.h1)
		title:SetAttribute("ThemeBaseTextSize", compact and Theme.type.h2 or Theme.type.h1)
		back.instance.Position = UDim2.fromScale(0.04, compact and 0.095 or 0.075)
		back.instance.Size = UDim2.fromOffset(compact and 88 or 104, compact and 42 or 46)
		balance.Position = UDim2.fromScale(0.96, compact and 0.095 or 0.075)
		for index in ipairs(TABS) do
			local button = tabButtons[TABS[index].id]
			button.instance.Position = UDim2.fromScale(0.04 + (index - 1) * 0.32, compact and 0.19 or 0.17)
			button.instance.Size = UDim2.new(0.30, 0, 0, compact and 42 or 46)
		end
		claim.instance.Position = UDim2.fromScale(0.5, compact and 0.255 or 0.235)
		claim.instance.Size = UDim2.fromOffset(compact and 190 or 220, compact and 44 or 48)
		status.Position = UDim2.fromScale(0.5, compact and 0.305 or 0.285)
		content.Position = UDim2.fromScale(0.5, compact and 0.635 or 0.63)
		content.Size = UDim2.fromScale(0.94, 0.62)
	end

	selectTab("missions")
	api.layout(Vector2.new(1280, 720))
	_ = title
	_ = balance
	return api
end

return ProgressScreen