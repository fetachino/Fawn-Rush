--!nonstrict
-- EffectsController: the player-facing feedback for rewards and danger.
--
-- Deliberately small and allocating nothing per frame. Everything is either a tween on a single
-- full-screen frame or a short-lived particle emitter. Screen shake is an offset, never a rotation,
-- and its intensity is capped so a near miss cannot make the road unreadable.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local VfxConfig = require(Shared.Config.VfxConfig)
local VfxRules = require(Shared.Progression.VfxRules)

local SessionController = require(script.Parent.SessionController)
local CameraController = require(script.Parent.CameraController)
local Theme = require(script.Parent.Parent.UI.Theme)

local EffectsController = {}

local gui = nil
local vignette = nil
local flashFrame = nil
local speedFrame = nil
local speedLines = {}
local speedAlpha = 0
local activeEmitters = 0
local tierName = VfxConfig.DEFAULT_TIER

function EffectsController.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	gui = Instance.new("ScreenGui")
	gui.Name = "FawnRushEffects"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = playerGui

	-- Danger vignette: a soft border flash, not a full-screen strobe.
	vignette = Instance.new("Frame")
	vignette.Name = "Vignette"
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	vignette.BackgroundTransparency = 1
	vignette.BorderSizePixel = 0
	vignette.Parent = gui

	flashFrame = Instance.new("Frame")
	flashFrame.Name = "Flash"
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.BackgroundColor3 = Color3.fromRGB(255, 246, 228)
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.Parent = gui

	-- Combo speed lines: static frames whose alpha follows the combo ladder. No per-frame
	-- allocation, and reduced motion fades them to zero.
	speedFrame = Instance.new("Frame")
	speedFrame.Name = "SpeedLines"
	speedFrame.Size = UDim2.fromScale(1, 1)
	speedFrame.BackgroundTransparency = 1
	speedFrame.BorderSizePixel = 0
	speedFrame.ClipsDescendants = true
	speedFrame.Parent = gui

	for index = 1, 12 do
		local left = index % 2 == 0
		local line = Instance.new("Frame")
		line.Name = "Line" .. tostring(index)
		line.AnchorPoint = left and Vector2.new(0, 0.5) or Vector2.new(1, 0.5)
		line.Position = UDim2.fromScale(left and 0.015 or 0.985, 0.08 + ((index - 1) / 11) * 0.84)
		line.Size = UDim2.fromScale(0.08 + (index % 4) * 0.015, 0.004)
		line.Rotation = left and -7 or 7
		line.BackgroundColor3 = Color3.fromRGB(255, 248, 232)
		line.BackgroundTransparency = 1
		line.BorderSizePixel = 0
		line.Parent = speedFrame
		speedLines[#speedLines + 1] = line
	end
end

local function flash(color: Color3, alpha: number, duration: number)
	if not flashFrame or Theme.reducedMotion then
		return
	end
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = 1 - alpha
	TweenService:Create(flashFrame, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
end

local function acquireEmitter(): boolean
	local allowed = VfxRules.canEmit(activeEmitters, VfxConfig.SPARKLE_PARTICLES, tierName, Theme.reducedMotion)
	if not allowed then return false end
	activeEmitters += 1
	task.delay(VfxConfig.EMITTER_LIFETIME_SECONDS, function()
		activeEmitters = math.max(0, activeEmitters - 1)
	end)
	return true
end

local function sparkleAt(position: Vector3, color: Color3)
	if not acquireEmitter() then
		return
	end
	local part = Instance.new("Part")
	part.Name = "PickupSparkle"
	part.Size = Vector3.new(0.4, 0.4, 0.4)
	part.CFrame = CFrame.new(position)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Lifetime = NumberRange.new(0.25, 0.5)
	emitter.Speed = NumberRange.new(4, 9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.LightEmission = 0.6
	emitter.Size = NumberSequence.new(0.45, 0)
	emitter.Parent = part

	emitter:Emit(VfxConfig.SPARKLE_PARTICLES)

	task.delay(VfxConfig.EMITTER_LIFETIME_SECONDS, function()
		part:Destroy()
	end)
end

function EffectsController.start()
	SessionController.signals.nearMiss:Connect(function(payload)
		local multiplier = tonumber(payload.combo) or 1
		flash(Color3.fromRGB(255, 246, 228), 0.10 + math.min(0.12, multiplier * 0.02), 0.22)
		CameraController.addShake(0.12 + math.min(0.2, multiplier * 0.03), 0.16)
	end)

	SessionController.signals.pickup:Connect(function(payload)
		local col = payload.col
		local row = payload.row
		if type(col) ~= "number" or type(row) ~= "number" then
			return
		end
		local origin = SessionController.state.zoneOrigin
		local position = origin + Vector3.new(col * GameConfig.TILE, 1.6, -row * GameConfig.TILE)
		sparkleAt(position, Color3.fromRGB(242, 179, 61))
	end)

	SessionController.signals.runEnded:Connect(function()
		flash(Color3.fromRGB(229, 83, 61), 0.35, 0.5)
		CameraController.addShake(0.35, 0.35)
	end)

	SessionController.signals.runStarted:Connect(function()
		vignette.BackgroundTransparency = 1
	end)
end

function EffectsController.setTier(name: string)
	tierName = VfxConfig.TIERS[name] ~= nil and name or VfxConfig.DEFAULT_TIER
end

function EffectsController.getTier(): string
	return tierName
end

function EffectsController.activeEmitterCount(): number
	return activeEmitters
end

function EffectsController.update(dt: number)
	local target = 0
	if SessionController.state.active then
		target = VfxRules.speedLineAlpha(SessionController.state.combo, Theme.reducedMotion)
	end
	local rate = math.clamp((tonumber(dt) or 0) * 6, 0, 1)
	speedAlpha += (target - speedAlpha) * rate
	local transparency = 1 - speedAlpha
	for _, line in ipairs(speedLines) do
		line.BackgroundTransparency = transparency
	end
end

return EffectsController
