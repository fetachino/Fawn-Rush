--!nonstrict
-- Full-screen unlock presentation. Seven rarity variants differ in colour, shape and motion. Audio
-- cues are named on the instance for a future audio service; no sound asset ids are fabricated.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIConfig = require(Shared.Config.UIConfig)
local UnlockRevealRules = require(Shared.Progression.UnlockRevealRules)

local Theme = require(script.Parent.Parent.Theme)
local Components = require(script.Parent.Parent.Components)

local UnlockReveal = {}

local function corner(shape, radius: UDim)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = radius
	uiCorner.Parent = shape
end

local function clearShape(shape)
	for _, child in ipairs(shape:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	shape.BackgroundTransparency = 0
	shape.Rotation = 0
	for _, child in ipairs(shape:GetChildren()) do
		if child:IsA("UICorner") or child:IsA("UIStroke") or child:IsA("UIGradient") then
			child:Destroy()
		end
	end
end

local function drawShape(shape, kind: string, color: Color3)
	clearShape(shape)
	shape.BackgroundColor3 = color
	shape.Size = UDim2.fromOffset(116, 116)
	shape.Position = UDim2.fromScale(0.5, 0.24)
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.BorderSizePixel = 0
	if kind == "diamond" then
		shape.Rotation = 45
		corner(shape, UDim.new(0, 10))
	elseif kind == "ring" then
		shape.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Color = color
		stroke.Thickness = 9
		stroke.Parent = shape
		corner(shape, UDim.new(1, 0))
	elseif kind == "star" then
		shape.BackgroundTransparency = 1
		Components.label({ parent = shape, name = "Glyph", text = "✦", font = Theme.fonts.black, textSize = 96, color = color, size = UDim2.fromScale(1, 1) })
	elseif kind == "crown" then
		shape.BackgroundTransparency = 1
		Components.label({ parent = shape, name = "Glyph", text = "♛", font = Theme.fonts.black, textSize = 92, color = color, size = UDim2.fromScale(1, 1) })
	elseif kind == "burst" then
		shape.BackgroundTransparency = 1
		for index = 1, 8 do
			local ray = Instance.new("Frame")
			ray.Name = "Ray" .. index
			ray.AnchorPoint = Vector2.new(0.5, 1)
			ray.Position = UDim2.fromScale(0.5, 0.5)
			ray.Size = UDim2.fromOffset(5, 58)
			ray.Rotation = index * 45
			ray.BackgroundColor3 = color
			ray.BorderSizePixel = 0
			ray.Parent = shape
		end
	elseif kind == "prism" then
		shape.Rotation = 12
		corner(shape, UDim.new(0, 6))
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		gradient.Rotation = 35
		gradient.Parent = shape
	else
		corner(shape, UDim.new(1, 0))
	end
end

function UnlockReveal.create(parent: Instance, callbacks): any
	local overlay = Instance.new("Frame")
	overlay.Name = "UnlockReveal"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Theme.colors.scrim
	overlay.BackgroundTransparency = 0.35
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 60
	overlay.Active = true
	overlay.Parent = parent

	local blocker = Instance.new("TextButton")
	blocker.Name = "Blocker"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.BackgroundTransparency = 1
	blocker.Text = ""
	blocker.Modal = true
	blocker.ZIndex = 60
	blocker.Parent = overlay

	local panel = Components.panel({
		name = "Card", parent = overlay, size = UDim2.fromOffset(320, 360),
		position = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5),
		color = Theme.colors.bgBase, radius = Theme.radius.lg, stroke = true, strokeColor = Theme.colors.lineSoft,
	})
	panel.ZIndex = 61
	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(280, 330)
	constraint.MaxSize = Vector2.new(380, 400)
	constraint.Parent = panel
	local shape = Instance.new("Frame")
	shape.Name = "Shape"
	shape.Size = UDim2.fromOffset(116, 116)
	shape.Position = UDim2.fromScale(0.5, 0.24)
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.BackgroundColor3 = Theme.colors.gold
	shape.BorderSizePixel = 0
	shape.ZIndex = 62
	shape.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = shape
	local kicker = Components.label({ parent = panel, name = "Kicker", text = "UNLOCKED", font = Theme.fonts.bold, textSize = Theme.type.small, color = Theme.colors.inkLow, position = UDim2.fromScale(0.5, 0.04), anchor = Vector2.new(0.5, 0), size = UDim2.new(1, 0, 0, 20) })
	kicker.ZIndex = 62
	local nameLabel = Components.label({ parent = panel, name = "Name", text = "", font = Theme.fonts.black, textSize = Theme.type.h1, color = Theme.colors.inkHigh, position = UDim2.fromScale(0.5, 0.49), anchor = Vector2.new(0.5, 0), size = UDim2.new(1, -30, 0, 42) })
	nameLabel.ZIndex = 62
	local rarityLabel = Components.label({ parent = panel, name = "Rarity", text = "", font = Theme.fonts.bold, textSize = Theme.type.body, color = Theme.colors.gold, position = UDim2.fromScale(0.5, 0.61), anchor = Vector2.new(0.5, 0), size = UDim2.new(1, 0, 0, 24) })
	rarityLabel.ZIndex = 62
	local subtitle = Components.label({ parent = panel, name = "Subtitle", text = "", font = Theme.fonts.medium, textSize = Theme.type.small, color = Theme.colors.inkMid, position = UDim2.fromScale(0.5, 0.70), anchor = Vector2.new(0.5, 0), size = UDim2.new(0.86, 0, 0, 40), wrapped = true })
	subtitle.ZIndex = 62
	local hideNow
	local close = Components.button({
		name = "Continue", parent = panel, text = "CONTINUE", variant = "primary",
		size = UDim2.new(0.62, 0, 0, 46), position = UDim2.new(0.5, 0, 1, -40), anchor = Vector2.new(0.5, 0.5),
		textSize = Theme.type.body,
		onClick = function()
			if callbacks and callbacks.onClose then
				callbacks.onClose()
			end
			hideNow()
		end,
	})
	close.instance.ZIndex = 62

	local token = 0
	hideNow = function()
		token += 1
		overlay.Visible = false
	end
	blocker.Activated:Connect(function()
		hideNow()
	end)

	local function layout(viewport: Vector2, insets)
		local metrics = UIConfig.safeFrameMetrics(viewport, insets)
		local compact = metrics.compact
		panel.Size = compact and UDim2.fromOffset(292, 340) or UDim2.fromOffset(320, 360)
		nameLabel.TextSize = Theme.resolveTextSize(compact and Theme.type.h2 or Theme.type.h1)
		nameLabel:SetAttribute("ThemeBaseTextSize", compact and Theme.type.h2 or Theme.type.h1)
	end

	local api = { instance = overlay }
	function api.show(itemName: string, rarity: string, caption: string?)
		token += 1
		local current = token
		local presentation = UnlockRevealRules.get(rarity)
		local color = UnlockRevealRules.color(rarity)
		overlay:SetAttribute("SoundCue", presentation.soundCue)
		overlay:SetAttribute("Rarity", rarity)
		drawShape(shape, presentation.shape, color)
		scale.Scale = 1
		nameLabel.Text = itemName or ""
		rarityLabel.Text = string.upper(rarity or "Common")
		rarityLabel.TextColor3 = color
		subtitle.Text = caption or "Added to your collection"
		overlay.Visible = true
		local motion = presentation.motion
		if motion == "rise" then
			shape.Position = UDim2.fromScale(0.5, 0.31)
			Theme.tween(shape, 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Position = UDim2.fromScale(0.5, 0.24) })
		elseif motion == "spin" then
			shape.Rotation = 0
			Theme.tween(shape, presentation.duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Rotation = 360 })
		elseif motion == "slow" then
			scale.Scale = 0.82
			Theme.tween(scale, presentation.duration * 0.65, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, { Scale = 1 })
		elseif motion == "bloom" then
			scale.Scale = 0.36
			Theme.tween(scale, 0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1.12 })
			task.delay(0.5, function()
				if token == current then
					Theme.tween(scale, 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = 1 })
				end
			end)
		elseif motion == "held" then
			scale.Scale = 0.7
			Theme.tween(scale, 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = 1 })
			shape.Rotation = -10
			Theme.tween(shape, presentation.duration * 0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, { Rotation = 8 })
		elseif motion == "sweep" then
			shape.Position = UDim2.fromScale(0.30, 0.24)
			Theme.tween(shape, 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Position = UDim2.fromScale(0.5, 0.24) })
		else
			scale.Scale = 0.5
			Theme.tween(scale, 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
		end
		task.delay(presentation.duration + 0.6, function()
			if token == current and overlay.Visible then
				hideNow()
			end
		end)
	end
	function api.hide()
		hideNow()
	end
	function api.layout(viewport: Vector2, insets)
		layout(viewport, insets)
	end
	function api.visible(): boolean
		return overlay.Visible
	end
	layout(Vector2.new(1280, 720))
	return api
end

return UnlockReveal