--!nonstrict
-- Run summary. Retry is the primary action and the card remains responsive on narrow screens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIConfig = require(Shared.Config.UIConfig)
local ResultsViewRules = require(Shared.Progression.ResultsViewRules)

local Theme = require(script.Parent.Parent.Theme)
local Components = require(script.Parent.Parent.Components)

local ResultsScreen = {}

local function statRow(parent: Instance, y: number, caption: string, valueColor: Color3?): (TextLabel, TextLabel)
	local captionLabel = Components.label({
		name = caption .. "Caption", parent = parent, text = caption, font = Theme.fonts.medium,
		textSize = Theme.type.body, color = Theme.colors.inkMid, alignX = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(26, y), size = UDim2.new(0.5, -26, 0, 24),
	})
	local valueLabel = Components.label({
		name = caption .. "Value", parent = parent, text = "0", font = Theme.fonts.bold,
		textSize = Theme.type.h3, color = valueColor or Theme.colors.inkHigh,
		alignX = Enum.TextXAlignment.Right, position = UDim2.new(0.5, 0, 0, y), size = UDim2.new(0.5, -26, 0, 24),
	})
	return captionLabel, valueLabel
end

function ResultsScreen.create(parent: Instance, callbacks): any
	local scrim = Instance.new("Frame")
	scrim.Name = "ResultsScreen"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = Theme.colors.scrim
	scrim.BackgroundTransparency = 0.28
	scrim.BorderSizePixel = 0
	scrim.Visible = false
	scrim.Parent = parent

	local panel = Components.panel({
		name = "Card", parent = scrim, size = UDim2.new(0.88, 0, 0.82, 0),
		position = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5),
		color = Theme.colors.bgBase, radius = Theme.radius.lg, stroke = true, strokeColor = Theme.colors.lineSoft,
	})
	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(290, 360)
	constraint.MaxSize = Vector2.new(520, 520)
	constraint.Parent = panel

	local header = Components.label({ parent = panel, name = "Header", text = "RUN OVER", font = Theme.fonts.bold, textSize = Theme.type.small, color = Theme.colors.inkLow, position = UDim2.fromOffset(0, 20), size = UDim2.new(1, 0, 0, 20) })
	local headline = Components.label({ parent = panel, name = "Headline", text = "0 m", font = Theme.fonts.black, textSize = Theme.type.display, color = Theme.colors.gold, position = UDim2.fromOffset(0, 43), size = UDim2.new(1, 0, 0, 52) })
	local headlineScale = Instance.new("UIScale")
	headlineScale.Scale = 1
	headlineScale.Parent = headline
	local cause = Components.label({ parent = panel, name = "Cause", text = "", font = Theme.fonts.medium, textSize = Theme.type.body, color = Theme.colors.inkMid, position = UDim2.fromOffset(20, 94), size = UDim2.new(1, -40, 0, 24) })
	local progressLine = Components.label({ parent = panel, name = "ProgressLine", text = "", font = Theme.fonts.bold, textSize = Theme.type.small, color = Theme.colors.gold, position = UDim2.fromOffset(0, 120), size = UDim2.new(1, -16, 0, 20) })
	progressLine.TextTruncate = Enum.TextTruncate.AtEnd
	local rowsCaption, rowsValue = statRow(panel, 154, "Distance")
	local scoreCaption, scoreValue = statRow(panel, 184, "Score")
	local acornCaption, acornValue = statRow(panel, 214, "Run acorns", Theme.colors.gold)
	local retry = Components.button({
		name = "RetryButton", parent = panel, text = "RETRY", variant = "primary",
		size = UDim2.new(0.43, 0, 0, 58), position = UDim2.new(0.06, 0, 1, -78), anchor = Vector2.new(0, 0.5),
		onClick = callbacks.onRetry,
	})
	local lobby = Components.button({
		name = "LobbyButton", parent = panel, text = "LOBBY",
		size = UDim2.new(0.43, 0, 0, 58), position = UDim2.new(0.94, 0, 1, -78), anchor = Vector2.new(1, 0.5),
		onClick = callbacks.onLobby,
	})

	local function layout(viewport: Vector2, insets)
		local metrics = UIConfig.safeFrameMetrics(viewport, insets)
		local compact = metrics.compact
		local portrait = metrics.portrait
		panel.Size = UDim2.new(portrait and 0.96 or 0.88, 0, compact and 0.92 or 0.82, 0)
		constraint.MinSize = compact and Vector2.new(260, 320) or Vector2.new(290, 360)
		constraint.MaxSize = Vector2.new(520, 520)
		headline.TextSize = Theme.resolveTextSize(compact and Theme.type.h1 or Theme.type.display)
		headline:SetAttribute("ThemeBaseTextSize", compact and Theme.type.h1 or Theme.type.display)
		if compact then
			cause.Position = UDim2.fromOffset(14, 92)
			cause.Size = UDim2.new(1, -28, 0, 30)
			progressLine.Position = UDim2.fromOffset(0, 122)
			rowsCaption.Position = UDim2.fromOffset(20, 146)
			rowsValue.Position = UDim2.new(0.5, 0, 0, 146)
			scoreCaption.Position = UDim2.fromOffset(20, 172)
			scoreValue.Position = UDim2.new(0.5, 0, 0, 172)
			acornCaption.Position = UDim2.fromOffset(20, 198)
			acornValue.Position = UDim2.new(0.5, 0, 0, 198)
			retry.instance.Size = UDim2.new(0.43, 0, 0, 52)
			retry.instance.Position = UDim2.new(0.06, 0, 1, -68)
			lobby.instance.Size = UDim2.new(0.43, 0, 0, 52)
			lobby.instance.Position = UDim2.new(0.94, 0, 1, -68)
		else
			cause.Position = UDim2.fromOffset(20, 94)
			cause.Size = UDim2.new(1, -40, 0, 24)
			progressLine.Position = UDim2.fromOffset(0, 120)
			rowsCaption.Position = UDim2.fromOffset(26, 154)
			rowsValue.Position = UDim2.new(0.5, 0, 0, 154)
			scoreCaption.Position = UDim2.fromOffset(26, 184)
			scoreValue.Position = UDim2.new(0.5, 0, 0, 184)
			acornCaption.Position = UDim2.fromOffset(26, 214)
			acornValue.Position = UDim2.new(0.5, 0, 0, 214)
			retry.instance.Size = UDim2.new(0.43, 0, 0, 58)
			retry.instance.Position = UDim2.new(0.06, 0, 1, -78)
			lobby.instance.Size = UDim2.new(0.43, 0, 0, 58)
			lobby.instance.Position = UDim2.new(0.94, 0, 1, -78)
		end
	end

	local api = { instance = scrim }
	function api.show(payload)
		local metres = math.floor((payload.rows or 0) * 1.12)
		headline.Text = ("%d m"):format(metres)
		rowsValue.Text = ("%d m"):format(metres)
		scoreValue.Text = tostring(payload.score or 0)
		acornValue.Text = "+" .. tostring(payload.acorns or 0)
		cause.Text = payload.deathCause and ("Hit by " .. payload.deathCause) or "Run complete"
		local progression = type(payload.progression) == "table" and payload.progression or {}
		local leveled = (tonumber(progression.levelAfter) or 0) > (tonumber(progression.levelBefore) or 0)
		header.Text = leveled and ("LEVEL UP · LEVEL %d"):format(progression.levelAfter) or "RUN OVER"
		header.TextColor3 = leveled and Theme.colors.gold or Theme.colors.inkLow
		header.TextSize = Theme.resolveTextSize(leveled and Theme.type.h3 or Theme.type.small)
		header:SetAttribute("ThemeBaseTextSize", leveled and Theme.type.h3 or Theme.type.small)
		headlineScale.Scale = 1
		if leveled then
			headlineScale.Scale = 0.72
			Theme.tween(headlineScale, Theme.duration("slow"), Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
		end
		progressLine.Text = ResultsViewRules.progressLine(payload)
		progressLine.Visible = progressLine.Text ~= ""
		progressLine.TextColor3 = payload.progression and payload.progression.newBest
			and Theme.colors.success
			or Theme.colors.gold
		scrim.Visible = true
	end
	function api.hide()
		scrim.Visible = false
	end
	function api.layout(viewport: Vector2, insets)
		layout(viewport, insets)
	end
	function api.visible(): boolean
		return scrim.Visible
	end
	layout(Vector2.new(1280, 720))
	return api
end

return ResultsScreen
