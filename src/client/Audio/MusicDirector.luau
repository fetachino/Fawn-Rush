--!nonstrict
-- One music voice. Cross-fades between world tracks and ducks (never stops) on death. Missing
-- assets are a deliberate no-op: `playForWorld` records the intended track but creates no Sound.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AudioConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.AudioConfig)
local AudioRules = require(ReplicatedStorage:WaitForChild("Shared").Progression.AudioRules)

local MusicDirector = {}
MusicDirector.__index = MusicDirector

function MusicDirector.new(group: SoundGroup)
	return setmetatable({
		group = group,
		sound = nil,
		intendedTrack = nil,
		baseVolume = 0.55,
		token = 0,
	}, MusicDirector)
end

function MusicDirector:getIntendedTrack()
	return self.intendedTrack
end

function MusicDirector:isPlaying(): boolean
	return self.sound ~= nil and self.sound.IsPlaying
end

function MusicDirector:stop(fadeSeconds: number?)
	self.token += 1
	local sound = self.sound
	self.sound = nil
	if not sound then return end
	if not fadeSeconds or fadeSeconds <= 0 then
		sound:Stop()
		sound:Destroy()
		return
	end
	local tween = TweenService:Create(sound, TweenInfo.new(fadeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 })
	tween:Play()
	tween.Completed:Once(function()
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
	end)
end

function MusicDirector:playForWorld(worldId: string?, fadeSeconds: number?)
	local track = AudioConfig.trackForWorld(worldId)
	self.intendedTrack = track and track.id or nil
	if not track or not AudioRules.isAudible(track) then
		self:stop(0)
		return false, "missing_asset"
	end
	if self.sound and self.sound:GetAttribute("TrackId") == track.id then
		return true, nil
	end
	self:stop(math.max(0, tonumber(fadeSeconds) or 0.6))
	self.token += 1
	local token = self.token
	local sound = Instance.new("Sound")
	sound.Name = "Music_" .. track.id
	sound.SoundId = "rbxassetid://" .. tostring(track.assetId)
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = self.group
	sound:SetAttribute("TrackId", track.id)
	sound.Parent = self.group
	self.sound = sound
	self.baseVolume = AudioRules.clampVolume(track.volume)
	sound:Play()
	TweenService:Create(sound, TweenInfo.new(math.max(0.1, tonumber(fadeSeconds) or 0.6), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = self.baseVolume }):Play()
	task.delay(0.1, function()
		if token ~= self.token then return end
		if sound.Parent then
			sound.Volume = self.baseVolume
		end
	end)
	return true, nil
end

function MusicDirector:duck(amount: number, seconds: number)
	if not self.sound then return false end
	local target = AudioRules.duckVolume(self.baseVolume, amount)
	TweenService:Create(self.sound, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = target }):Play()
	task.delay(math.max(0.1, tonumber(seconds) or 1), function()
		if self.sound then
			TweenService:Create(self.sound, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = self.baseVolume }):Play()
		end
	end)
	return true
end

return MusicDirector
