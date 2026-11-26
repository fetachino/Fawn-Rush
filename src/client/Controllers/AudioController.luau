--!nonstrict
-- Audio lifecycle: buses, one music voice and short SFX. The catalogue is explicit about missing
-- assets (`assetId = 0`), so this controller deliberately makes no sound today. It still connects
-- the run lifecycle so adding an id is a config-only change.

local AudioBuses = require(script.Parent.Parent.Audio.AudioBuses)
local MusicDirector = require(script.Parent.Parent.Audio.MusicDirector)
local SfxDirector = require(script.Parent.Parent.Audio.SfxDirector)
local SessionController = require(script.Parent.SessionController)

local AudioController = {}

local buses = nil
local music = nil
local sfx = nil
local connections = {}

function AudioController.init()
	buses = AudioBuses.new()
	music = MusicDirector.new(buses.music)
	sfx = SfxDirector.new(buses)
	music:playForWorld(nil, 0.4)
end

local function connect(signal, callback)
	connections[#connections + 1] = signal:Connect(callback)
end

function AudioController.start()
	connect(SessionController.signals.runStarted, function(payload)
		sfx:play("run_start")
		music:playForWorld(payload and payload.worldId or SessionController.state.worldId, 0.8)
	end)
	connect(SessionController.signals.nearMiss, function()
		sfx:play("near_miss")
	end)
	connect(SessionController.signals.pickup, function(payload)
		local golden = type(payload) == "table" and payload.kind == "golden"
		sfx:play(golden and "pickup_golden" or "pickup_acorn")
	end)
	connect(SessionController.signals.runEnded, function(payload)
		local died = type(payload) == "table" and payload.deathCause ~= nil
		sfx:play(died and "death" or "run_end")
		music:duck(0.5, 1.2)
	end)
	connect(SessionController.signals.returnedToLobby, function()
		sfx:stopAll()
		music:playForWorld(nil, 0.8)
	end)
end

function AudioController.update() end

function AudioController.setWorld(worldId: string)
	if music then
		music:playForWorld(worldId, 0.8)
	end
end

function AudioController.playCue(cueId: string): boolean
	if not sfx then return false end
	return sfx:play(cueId) == true
end

function AudioController.stop()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	connections = {}
	if sfx then
		sfx:stopAll()
	end
	if music then
		music:stop(0)
	end
end

return AudioController
