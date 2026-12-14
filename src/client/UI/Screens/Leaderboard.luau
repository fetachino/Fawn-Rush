--!nonstrict
-- Global and weekly best-row boards. The server owns every row; this screen only renders the reply.

local Theme = require(script.Parent.Parent.Theme)
local Components = require(script.Parent.Parent.Components)

local Leaderboard = {}
local SCOPES = { "global", "weekly" }
local TAB_LABELS = { global = "GLOBAL", weekly = "WEEKLY" }

local function formatNumber(value: number): string
	local text = ("%d"):format(math.max(0, math.floor(value)))
	local reversed = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if reversed:sub(1, 1) == "," then return reversed:sub(2) end
	return reversed
end

function Leaderboard.create(parent: Instance, callbacks): any
	local frame = Instance.new("Frame")
	frame.Name = "LeaderboardScreen"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.colors.bgDeep
	frame.Visible = false
	frame.Parent = parent

	local title = Components.label({ parent = frame, name = "Title", text = "LEADERBOARD", font = Theme.fonts.black, textSize = Theme.type.h1, color = Theme.colors.gold, position = UDim2.fromScale(0.5, 0.07), anchor = Vector2.new(0.5, 0.5), size = UDim2.fromScale(0.6, 0) })
	local back = Components.button({ parent = frame, name = "Back", text = "BACK", size = UDim2.fromOffset(116, 52), position = UDim2.fromScale(0.08, 0.07), anchor = Vector2.new(0, 0.5), onClick = callbacks.onBack })
	local subtitle = Components.label({ parent = frame, name = "Subtitle", text = "Best rows, all time", font = Theme.fonts.medium, textSize = Theme.type.small, color = Theme.colors.inkMid, position = UDim2.fromScale(0.5, 0.115), anchor = Vector2.new(0.5, 0.5), size = UDim2.fromScale(0.7, 0) })

	local tabRow = Instance.new("Frame")
	tabRow.Name = "ScopeTabs"
	tabRow.BackgroundTransparency = 1
	tabRow.Size = UDim2.fromScale(0.52, 0.065)
	tabRow.Position = UDim2.fromScale(0.5, 0.17)
	tabRow.AnchorPoint = Vector2.new(0.5, 0.5)
	tabRow.Parent = frame

	local tabs = {}
	local selectedScope = "global"

	local body = Components.panel({ name = "BoardBody", parent = frame, size = UDim2.fromScale(0.9, 0.60), position = UDim2.fromScale(0.5, 0.51), anchor = Vector2.new(0.5, 0.5), color = Theme.colors.surface1, stroke = true })
	Components.label({ parent = body, name = "Header", text = "RANK        RUNNER                                BEST ROWS", font = Theme.fonts.bold, textSize = Theme.type.tiny, color = Theme.colors.inkMid, position = UDim2.fromOffset(14, 10), size = UDim2.new(1, -28, 0, 18), alignX = Enum.TextXAlignment.Left })

	local list = Instance.new("ScrollingFrame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(10, 36)
	list.Size = UDim2.new(1, -20, 1, -58)
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 4
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = body
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list

	local empty = Components.label({ parent = body, name = "Empty", text = "No runs on this board yet.", font = Theme.fonts.bold, textSize = Theme.type.body, color = Theme.colors.inkMid, wrapped = true, position = UDim2.fromScale(0.5, 0.48), anchor = Vector2.new(0.5, 0.5), size = UDim2.new(0.8, 0, 0, 56) })
	local note = Components.label({ parent = body, name = "BoardNote", text = "", font = Theme.fonts.medium, textSize = Theme.type.tiny, color = Theme.colors.inkMid, wrapped = true, position = UDim2.new(0.5, 0, 1, -8), anchor = Vector2.new(0.5, 1), size = UDim2.new(0.92, 0, 0, 16) })

	local personal = Components.panel({ name = "PersonalBest", parent = frame, size = UDim2.fromScale(0.62, 0.065), position = UDim2.fromScale(0.5, 0.865), anchor = Vector2.new(0.5, 0.5), color = Theme.colors.surface2, stroke = true })
	local personalLabel = Components.label({ parent = personal, name = "PersonalText", text = "YOUR BEST   0 rows", font = Theme.fonts.bold, textSize = Theme.type.small, color = Theme.colors.gold, position = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), size = UDim2.fromScale(0.94, 0) })

	local function clearRows()
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end

	local function applyTabs()
		for scope, handle in pairs(tabs) do
			handle.setSelected(scope == selectedScope)
		end
		subtitle.Text = selectedScope == "global" and "Best rows, all time" or "Best rows this week · resets Monday 00:00 UTC"
	end

	local function setNote(meta)
		if type(meta) ~= "table" then
			note.Text = ""
			return
		end
		if meta.persistent == false then
			note.Text = "Session board · DataStore is unavailable in this place."
		elseif meta.stale then
			note.Text = "Showing the last saved board; live refresh is delayed."
		elseif selectedScope == "weekly" then
			note.Text = "Resets Monday 00:00 UTC."
		else
			note.Text = "Global best rows, all time."
		end
	end

	local function setEntries(entries, meta)
		clearRows()
		local shown = 0
		if type(entries) == "table" then
			for index, entry in ipairs(entries) do
				if shown >= 10 then break end
				if type(entry) ~= "table" then continue end
				shown += 1
				local row = Instance.new("Frame")
				row.Name = "Rank_" .. tostring(index)
				row.Size = UDim2.new(1, -4, 0, 34)
				row.BackgroundColor3 = entry.isSelf and Theme.colors.surface3 or Theme.colors.surface2
				row.BackgroundTransparency = 0.25
				row.BorderSizePixel = 0
				row.LayoutOrder = index
				row.Parent = list
				Instance.new("UICorner", row).CornerRadius = UDim.new(0, Theme.radius.sm)
				local rankValue = tonumber(entry.rank) or index
				Components.label({ parent = row, name = "Rank", text = "#" .. tostring(rankValue), font = Theme.fonts.black, textSize = Theme.type.small, color = rankValue <= 3 and Theme.colors.gold or Theme.colors.inkMid, position = UDim2.fromOffset(10, 0), size = UDim2.fromScale(0.13, 1), alignX = Enum.TextXAlignment.Left })
				Components.label({ parent = row, name = "Runner", text = type(entry.name) == "string" and entry.name or "Runner", font = Theme.fonts.bold, textSize = Theme.type.small, color = Theme.colors.inkHigh, position = UDim2.fromScale(0.16, 0), size = UDim2.new(0.62, -10, 1, 0), alignX = Enum.TextXAlignment.Left })
				Components.label({ parent = row, name = "Rows", text = formatNumber(tonumber(entry.rows) or 0), font = Theme.fonts.bold, textSize = Theme.type.small, color = entry.isSelf and Theme.colors.gold or Theme.colors.inkHigh, position = UDim2.fromScale(0.8, 0), size = UDim2.new(0.18, -10, 1, 0), alignX = Enum.TextXAlignment.Right })
			end
		end
		empty.Visible = shown == 0
		empty.Text = type(meta) == "table" and meta.error and "The board is unavailable right now. Try again." or "No runs on this board yet."
		listLayout:ApplyLayout()
		list.CanvasSize = UDim2.fromOffset(0, math.max(0, shown * 38))
		setNote(meta)
	end

	for _, scope in ipairs(SCOPES) do
		local handle = Components.button({
			parent = tabRow, name = TAB_LABELS[scope], text = TAB_LABELS[scope],
			size = UDim2.fromScale(0.5, 1), position = UDim2.fromScale(scope == "global" and 0 or 0.5, 0),
			onClick = function()
				if selectedScope == scope then return end
				selectedScope = scope
				applyTabs()
				clearRows()
				empty.Visible = true
				empty.Text = "Loading board…"
				setNote(nil)
				if callbacks.onScope then
					callbacks.onScope(scope)
				end
			end,
		})
		tabs[scope] = handle
	end
	applyTabs()

	local screen = { instance = frame }

	function screen.show()
		frame.Visible = true
		applyTabs()
	end
	function screen.hide()
		frame.Visible = false
	end
	function screen.visible(): boolean
		return frame.Visible
	end
	function screen.setScope(scope: string)
		if TAB_LABELS[scope] then
			selectedScope = scope
			applyTabs()
		end
	end
	function screen.selectedScope(): string
		return selectedScope
	end
	function screen.setEntries(entries, meta)
		setEntries(entries, meta)
	end
	function screen.setProfile(profile)
		local best = profile and profile.stats and tonumber(profile.stats.bestDistance)
		if best then
			personalLabel.Text = "YOUR BEST   " .. formatNumber(best) .. " rows"
		else
			personalLabel.Text = "YOUR BEST   —"
		end
	end
	function screen.setLoading(loading: boolean)
		if loading then
			clearRows()
			empty.Visible = true
			empty.Text = "Loading board…"
			note.Text = ""
		end
	end
	function screen.layout(viewport: Vector2, _insets)
		local narrow = viewport.X < 700
		title.TextSize = Theme.resolveTextSize(narrow and Theme.type.h2 or Theme.type.h1)
		body.Size = narrow and UDim2.fromScale(0.94, 0.62) or UDim2.fromScale(0.9, 0.60)
		personal.Size = narrow and UDim2.fromScale(0.80, 0.065) or UDim2.fromScale(0.62, 0.065)
		back.instance.Size = narrow and UDim2.fromOffset(92, 44) or UDim2.fromOffset(116, 52)
	end

	return screen
end

return Leaderboard