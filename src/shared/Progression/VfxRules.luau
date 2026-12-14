--!nonstrict
-- Pure emitter-budget and shake checks. The renderer owns Instances; this module owns the caps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VfxConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.VfxConfig)

local VfxRules = {}

local function finite(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function VfxRules.tier(name: string?)
	local tier = type(name) == "string" and VfxConfig.TIERS[name] or nil
	return tier or VfxConfig.TIERS[VfxConfig.DEFAULT_TIER]
end

function VfxRules.canEmit(activeEmitters: number, particleCount: number, tierName: string?, reducedMotion: boolean?): (boolean, string?)
	if reducedMotion then return false, "reduced_motion" end
	local tier = VfxRules.tier(tierName)
	local active = tonumber(activeEmitters)
	local particles = tonumber(particleCount)
	if not finite(active) or not finite(particles) or active < 0 or particles <= 0 then
		return false, "invalid"
	end
	if particles > tier.maxParticlesPerBurst then return false, "burst_budget" end
	if active >= tier.maxEmitters then return false, "emitter_budget" end
	return true, nil
end

function VfxRules.speedLineAlpha(combo: number?, reducedMotion: boolean?): number
	if reducedMotion then return 0 end
	local value = tonumber(combo)
	if not finite(value) or value <= 1 then return 0 end
	local t = math.clamp((value - 1) / 4, 0, 1)
	return t * VfxConfig.SPEED_LINE_MAX_ALPHA
end

function VfxRules.clampShake(intensity: number, duration: number): (number, number)
	local value = tonumber(intensity) or 0
	if value ~= value or value == math.huge or value == -math.huge then
		value = 0
	end
	local seconds = tonumber(duration) or 0
	if seconds ~= seconds or seconds == math.huge or seconds == -math.huge then
		seconds = 0
	end
	return math.clamp(value, 0, VfxConfig.MAX_CAMERA_SHAKE), math.clamp(seconds, 0, 0.6)
end

return VfxRules
