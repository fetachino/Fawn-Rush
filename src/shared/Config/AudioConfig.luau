--!nonstrict
-- Audio catalogue. Every cue and track is listed with `assetId = 0` because no audio has been
-- uploaded or licensed for this project. A zero id means "explicitly missing": the directors must
-- stay silent rather than inventing an rbxassetid. Replace ids only with owner-supplied assets.

local AudioConfig = {}

AudioConfig.EXPECTED_CUES = 34
AudioConfig.EXPECTED_TRACKS = 6
AudioConfig.BUSES = { "Master", "Music", "SFX", "UI" }
AudioConfig.DEFAULT_MASTER_VOLUME = 0.8

local function cue(id: string, bus: string, volume: number, category: string)
	return { id = id, assetId = 0, bus = bus, volume = volume, category = category, loop = false }
end

local function track(id: string, worldId: string?, volume: number)
	return { id = id, assetId = 0, bus = "Music", volume = volume, category = "music", loop = true, worldId = worldId }
end

AudioConfig.CUES = {
	cue("ui_click", "UI", 0.55, "ui"),
	cue("ui_back", "UI", 0.50, "ui"),
	cue("ui_tab", "UI", 0.45, "ui"),
	cue("ui_confirm", "UI", 0.60, "ui"),
	cue("ui_cancel", "UI", 0.50, "ui"),
	cue("ui_error", "UI", 0.60, "ui"),
	cue("ui_reward", "UI", 0.65, "ui"),

	cue("jump", "SFX", 0.55, "movement"),
	cue("land", "SFX", 0.45, "movement"),
	cue("footstep", "SFX", 0.30, "movement"),
	cue("skid", "SFX", 0.45, "movement"),

	cue("pickup_acorn", "SFX", 0.55, "collect"),
	cue("pickup_golden", "SFX", 0.65, "collect"),
	cue("combo_up", "SFX", 0.55, "collect"),
	cue("combo_break", "SFX", 0.45, "collect"),
	cue("near_miss", "SFX", 0.50, "collect"),
	cue("powerup", "SFX", 0.60, "collect"),

	cue("run_start", "SFX", 0.70, "run"),
	cue("countdown", "SFX", 0.55, "run"),
	cue("run_end", "SFX", 0.60, "run"),
	cue("death", "SFX", 0.70, "run"),
	cue("revive", "SFX", 0.65, "run"),
	cue("new_best", "UI", 0.70, "run"),

	cue("level_up", "UI", 0.70, "progression"),
	cue("mission_complete", "UI", 0.65, "progression"),
	cue("achievement_complete", "UI", 0.65, "progression"),
	cue("daily_claim", "UI", 0.65, "progression"),
	cue("purchase_success", "UI", 0.65, "progression"),
	cue("purchase_fail", "UI", 0.55, "progression"),
	cue("animal_unlock", "UI", 0.70, "progression"),

	cue("world_unlock", "UI", 0.70, "world"),
	cue("portal", "SFX", 0.55, "world"),
	cue("checkpoint", "SFX", 0.60, "world"),
	cue("hazard_warning", "SFX", 0.55, "world"),
}

AudioConfig.TRACKS = {
	track("menu", nil, 0.50),
	track("world_greenwood", "greenwood", 0.55),
	track("world_city", "city", 0.55),
	track("world_desert", "desert", 0.55),
	track("world_snow", "snow", 0.55),
	track("world_neon", "neon", 0.55),
}

AudioConfig.CUES_BY_ID = {}
for _, entry in ipairs(AudioConfig.CUES) do
	AudioConfig.CUES_BY_ID[entry.id] = entry
end
AudioConfig.TRACKS_BY_ID = {}
for _, entry in ipairs(AudioConfig.TRACKS) do
	AudioConfig.TRACKS_BY_ID[entry.id] = entry
end

AudioConfig.TRACK_FOR_WORLD = {
	greenwood = "world_greenwood",
	city = "world_city",
	desert = "world_desert",
	snow = "world_snow",
	neon = "world_neon",
}

function AudioConfig.isConfigured(entry): boolean
	return type(entry) == "table"
		and type(entry.assetId) == "number"
		and entry.assetId == entry.assetId
		and entry.assetId ~= math.huge
		and entry.assetId > 0
		and entry.assetId % 1 == 0
end

function AudioConfig.getCue(id: string)
	return type(id) == "string" and AudioConfig.CUES_BY_ID[id] or nil
end

function AudioConfig.getTrack(id: string)
	return type(id) == "string" and AudioConfig.TRACKS_BY_ID[id] or nil
end

function AudioConfig.trackForWorld(worldId: string?)
	if type(worldId) ~= "string" then return AudioConfig.TRACKS_BY_ID.menu end
	return AudioConfig.TRACKS_BY_ID[AudioConfig.TRACK_FOR_WORLD[worldId] or "menu"]
end

return AudioConfig
