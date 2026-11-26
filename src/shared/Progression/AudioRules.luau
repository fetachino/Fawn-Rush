--!nonstrict
-- Pure audio decisions shared by the client directors and the tests. No instance creation here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AudioConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.AudioConfig)

local AudioRules = {}

AudioRules.MAX_VOLUME = 1
AudioRules.MIN_VOLUME = 0

local function finite(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function AudioRules.clampVolume(value, fallback: number?): number
	if not finite(value) then
		value = finite(fallback) and fallback or 0
	end
	return math.clamp(value, AudioRules.MIN_VOLUME, AudioRules.MAX_VOLUME)
end

function AudioRules.duckVolume(baseVolume: number, duckAmount: number): number
	local base = AudioRules.clampVolume(baseVolume)
	local duck = math.clamp(finite(duckAmount) and duckAmount or 0, 0, 1)
	return base * (1 - duck)
end

function AudioRules.crossfadeAlpha(elapsed: number, duration: number): number
	if not finite(elapsed) or elapsed <= 0 then return 0 end
	if not finite(duration) or duration <= 0 then return 1 end
	local t = math.clamp(elapsed / duration, 0, 1)
	return t * t * (3 - 2 * t)
end

function AudioRules.isAudible(entry): boolean
	return AudioConfig.isConfigured(entry) and AudioRules.clampVolume(entry.volume) > 0
end

function AudioRules.validate(): { string }
	local errors = {}
	if #AudioConfig.CUES ~= AudioConfig.EXPECTED_CUES then
		errors[#errors + 1] = "cue count is " .. tostring(#AudioConfig.CUES)
	end
	if #AudioConfig.TRACKS ~= AudioConfig.EXPECTED_TRACKS then
		errors[#errors + 1] = "track count is " .. tostring(#AudioConfig.TRACKS)
	end
	local busSet = {}
	for _, bus in ipairs(AudioConfig.BUSES) do
		busSet[bus] = true
	end
	local seen = {}
	for _, entry in ipairs(AudioConfig.CUES) do
		if type(entry.id) ~= "string" or entry.id == "" or seen[entry.id] then
			errors[#errors + 1] = "cue id is empty or duplicated"
		else
			seen[entry.id] = true
		end
		if not busSet[entry.bus] then
			errors[#errors + 1] = "cue bus is invalid: " .. tostring(entry.id)
		end
	end
	local trackSeen = {}
	for _, entry in ipairs(AudioConfig.TRACKS) do
		if type(entry.id) ~= "string" or entry.id == "" or trackSeen[entry.id] then
			errors[#errors + 1] = "track id is empty or duplicated"
		else
			trackSeen[entry.id] = true
		end
		if entry.bus ~= "Music" then
			errors[#errors + 1] = "track bus is not Music: " .. tostring(entry.id)
		end
	end
	return errors
end

function AudioRules.summary()
	local configured = 0
	for _, entry in ipairs(AudioConfig.CUES) do
		if AudioConfig.isConfigured(entry) then
			configured += 1
		end
	end
	local configuredTracks = 0
	for _, entry in ipairs(AudioConfig.TRACKS) do
		if AudioConfig.isConfigured(entry) then
			configuredTracks += 1
		end
	end
	return {
		cues = #AudioConfig.CUES,
		tracks = #AudioConfig.TRACKS,
		configuredCues = configured,
		configuredTracks = configuredTracks,
	}
end

return AudioRules
