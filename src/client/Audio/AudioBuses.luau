--!nonstrict
-- SoundGroups for the four audio buses. Created once and reused across respawns. A zero-asset
-- catalogue leaves every group silent; the groups still exist so adding an id later needs no wiring.

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AudioConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.AudioConfig)

local AudioBuses = {}

local function ensureGroup(name: string, parent: Instance, volume: number): SoundGroup
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = volume
	group.Parent = parent
	return group
end

function AudioBuses.new()
	local master = ensureGroup("FawnRushMaster", SoundService, AudioConfig.DEFAULT_MASTER_VOLUME)
	local music = ensureGroup("FawnRushMusic", master, 0.55)
	local sfx = ensureGroup("FawnRushSFX", master, 0.80)
	local ui = ensureGroup("FawnRushUI", master, 0.75)
	return { master = master, music = music, sfx = sfx, ui = ui }
end

function AudioBuses.setVolume(buses, name: string, value: number)
	local group = type(buses) == "table" and buses[name] or nil
	if not group or not group:IsA("SoundGroup") then return false end
	group.Volume = math.clamp(tonumber(value) or 0, 0, 1)
	return true
end

return AudioBuses
