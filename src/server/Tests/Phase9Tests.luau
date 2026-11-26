--!nonstrict
-- Phase 9: explicit audio catalogue and static VFX budgets. Pure logic; no sound is played and no
-- particle is created, because every audio asset id is intentionally zero.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TestKit = require(script.Parent.TestKit)
local AudioConfig = require(Shared.Config.AudioConfig)
local AudioRules = require(Shared.Progression.AudioRules)
local VfxConfig = require(Shared.Config.VfxConfig)
local VfxRules = require(Shared.Progression.VfxRules)
local WorldConfig = require(Shared.Config.WorldConfig)

local StarterPlayer = game:GetService("StarterPlayer")
local ClientRoot = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
local AudioBuses = require(ClientRoot.Audio.AudioBuses)
local MusicDirector = require(ClientRoot.Audio.MusicDirector)
local SfxDirector = require(ClientRoot.Audio.SfxDirector)

local Phase9Tests = {}

function Phase9Tests.run()
	TestKit.describe("Audio catalogue and missing assets", function()
		TestKit.it("catalogues exactly 34 cues and 6 tracks with unique ids", function()
			TestKit.expectEqual(#AudioConfig.CUES, 34, "cue count")
			TestKit.expectEqual(#AudioConfig.TRACKS, 6, "track count")
			TestKit.expectEqual(#AudioRules.validate(), 0, "catalogue validation")
			local seen = {}
			for _, cue in ipairs(AudioConfig.CUES) do
				TestKit.expectFalse(seen[cue.id] == true, "duplicate cue " .. tostring(cue.id))
				seen[cue.id] = true
			end
		end)

		TestKit.it("every cue and track is explicitly missing, never a fake id", function()
			local summary = AudioRules.summary()
			TestKit.expectEqual(summary.cues, 34, "summary cues")
			TestKit.expectEqual(summary.tracks, 6, "summary tracks")
			TestKit.expectEqual(summary.configuredCues, 0, "no configured cues")
			TestKit.expectEqual(summary.configuredTracks, 0, "no configured tracks")
			for _, entry in ipairs(AudioConfig.CUES) do
				TestKit.expectEqual(entry.assetId, 0, "cue asset id" )
				TestKit.expectFalse(AudioRules.isAudible(entry), "cue is silent")
			end
			for _, entry in ipairs(AudioConfig.TRACKS) do
				TestKit.expectEqual(entry.assetId, 0, "track asset id")
				TestKit.expectFalse(AudioRules.isAudible(entry), "track is silent")
			end
		end)

		TestKit.it("client directors stay silent and create no Sound for a zero id", function()
			local buses = AudioBuses.new()
			TestKit.expectTrue(buses.master:IsA("SoundGroup"), "master bus")
			TestKit.expectTrue(buses.music:IsA("SoundGroup"), "music bus")
			TestKit.expectTrue(buses.sfx:IsA("SoundGroup"), "sfx bus")
			TestKit.expectTrue(buses.ui:IsA("SoundGroup"), "ui bus")

			local sfx = SfxDirector.new(buses)
			local played, reason = sfx:play("ui_click")
			TestKit.expectFalse(played, "missing cue is refused")
			TestKit.expectEqual(reason, "missing_asset", "missing cue reason")
			TestKit.expectEqual(sfx.activeCount, 0, "no active voices")
			TestKit.expectEqual(#buses.sfx:GetChildren(), 0, "no sfx Sound leaked")

			local music = MusicDirector.new(buses.music)
			local started = music:playForWorld("greenwood", 0)
			TestKit.expectFalse(started, "missing track is refused")
			TestKit.expectFalse(music:isPlaying(), "no music playing")
			TestKit.expectEqual(#buses.music:GetChildren(), 0, "no music Sound leaked")
		end)

		TestKit.it("maps every world to its own track and falls back to menu", function()
			for _, worldId in ipairs(WorldConfig.ORDER) do
				local track = AudioConfig.trackForWorld(worldId)
				TestKit.expectTrue(track ~= nil, "missing track for " .. worldId)
				TestKit.expectEqual(track.worldId, worldId, "track world")
			end
			TestKit.expectEqual(AudioConfig.trackForWorld("unknown").id, "menu", "unknown world falls back")
			TestKit.expectEqual(AudioConfig.trackForWorld(nil).id, "menu", "nil world falls back")
		end)
	end)

	TestKit.describe("Audio mixing rules", function()
		TestKit.it("clamps volumes and refuses non-finite values", function()
			TestKit.expectEqual(AudioRules.clampVolume(5), 1, "high clamp")
			TestKit.expectEqual(AudioRules.clampVolume(-2), 0, "low clamp")
			TestKit.expectEqual(AudioRules.clampVolume(0 / 0, 0.7), 0.7, "nan fallback")
			TestKit.expectEqual(AudioRules.clampVolume("loud", 0.4), 0.4, "string fallback")
		end)

		TestKit.it("ducks by a bounded fraction and restores the base", function()
			TestKit.expectEqual(AudioRules.duckVolume(0.8, 0.5), 0.4, "half duck")
			TestKit.expectEqual(AudioRules.duckVolume(0.8, 2), 0, "over-duck is silence")
			TestKit.expectEqual(AudioRules.duckVolume(0.8, -1), 0.8, "negative duck clamps")
		end)

		TestKit.it("smoothstep crossfade reaches both endpoints", function()
			TestKit.expectEqual(AudioRules.crossfadeAlpha(0, 2), 0, "start")
			TestKit.expectEqual(AudioRules.crossfadeAlpha(1, 2), 0.5, "midpoint")
			TestKit.expectEqual(AudioRules.crossfadeAlpha(2, 2), 1, "end")
			TestKit.expectEqual(AudioRules.crossfadeAlpha(1, 0), 1, "instant")
		end)
	end)

	TestKit.describe("VFX budget rules", function()
		TestKit.it("enforces per-tier emitter and burst caps", function()
			local ok = VfxRules.canEmit(0, 24, "low", false)
			TestKit.expectTrue(ok, "low burst fits")
			local burst = VfxRules.canEmit(0, 25, "low", false)
			TestKit.expectFalse(burst, "low burst over cap")
			local emitters = VfxRules.canEmit(8, 4, "low", false)
			TestKit.expectFalse(emitters, "low emitter cap")
			TestKit.expectTrue(VfxRules.canEmit(19, 48, "medium", false), "medium fits")
			TestKit.expectFalse(VfxRules.canEmit(20, 4, "medium", false), "medium emitter cap")
		end)

		TestKit.it("reduced motion and invalid counts suppress emitters", function()
			local reduced, reason = VfxRules.canEmit(0, 4, "high", true)
			TestKit.expectFalse(reduced, "reduced motion")
			TestKit.expectEqual(reason, "reduced_motion", "reduced reason")
			TestKit.expectFalse(VfxRules.canEmit(0, 0, "high", false), "zero particles")
			TestKit.expectFalse(VfxRules.canEmit(0, 0 / 0, "high", false), "nan particles")
			TestKit.expectTrue(VfxRules.canEmit(19, 4, "unknown", false), "unknown tier falls back to medium")
		end)

		TestKit.it("speed lines scale with combo and switch off for reduced motion", function()
			TestKit.expectEqual(VfxRules.speedLineAlpha(1, false), 0, "no combo, no lines")
			TestKit.expectEqual(VfxRules.speedLineAlpha(5, false), VfxConfig.SPEED_LINE_MAX_ALPHA, "full combo")
			TestKit.expectTrue(VfxRules.speedLineAlpha(3, false) > 0, "mid combo is visible")
			TestKit.expectEqual(VfxRules.speedLineAlpha(5, true), 0, "reduced motion hides lines")
			TestKit.expectEqual(VfxRules.speedLineAlpha(0 / 0, false), 0, "nan combo is safe")
		end)

		TestKit.it("caps camera shake intensity and duration", function()
			local intensity, duration = VfxRules.clampShake(9, 9)
			TestKit.expectEqual(intensity, VfxConfig.MAX_CAMERA_SHAKE, "shake cap")
			TestKit.expectEqual(duration, 0.6, "shake duration cap")
			local nanIntensity = VfxRules.clampShake(0 / 0, 0 / 0)
			TestKit.expectEqual(nanIntensity, 0, "nan shake becomes zero")
		end)
	end)
end

return Phase9Tests
