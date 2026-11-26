--!nonstrict
-- Short one-shot cues. Unconfigured cues are refused before any Instance is created, so a missing
-- catalogue is silent without leaking Sounds. Each voice destroys itself when the cue ends.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AudioConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.AudioConfig)
local AudioRules = require(ReplicatedStorage:WaitForChild("Shared").Progression.AudioRules)

local SfxDirector = {}
SfxDirector.__index = SfxDirector

function SfxDirector.new(buses)
	return setmetatable({
		buses = buses,
		active = {},
		activeCount = 0,
		maxVoices = 16,
	}, SfxDirector)
end

function SfxDirector:play(cueId: string, volumeMultiplier: number?)
	local cue = AudioConfig.getCue(cueId)
	if not AudioRules.isAudible(cue) then return false, "missing_asset" end
	if self.activeCount >= self.maxVoices then return false, "budget" end
	local group = cue.bus == "UI" and self.buses.ui or self.buses.sfx
	if not group then return false, "missing_bus" end
	local sound = Instance.new("Sound")
	sound.Name = "Cue_" .. cue.id
	sound.SoundId = "rbxassetid://" .. tostring(cue.assetId)
	sound.Volume = AudioRules.clampVolume(cue.volume * (tonumber(volumeMultiplier) or 1))
	sound.PlaybackSpeed = 1
	sound.SoundGroup = group
	sound.Parent = group
	self.active[sound] = true
	self.activeCount += 1
	local function release()
		if not self.active[sound] then return end
		self.active[sound] = nil
		self.activeCount = math.max(0, self.activeCount - 1)
		if sound.Parent then
			sound:Destroy()
		end
	end
	sound.Ended:Once(release)
	sound:Play()
	task.delay(12, release)
	return true, nil
end

function SfxDirector:stopAll()
	for sound in pairs(self.active) do
		if sound.Parent then
			sound:Destroy()
		end
	end
	self.active = {}
	self.activeCount = 0
end

return SfxDirector
