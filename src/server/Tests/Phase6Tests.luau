--!nonstrict
-- Phase 6: profile schema, persistence transforms, XP curve, currencies, missions, daily rewards,
-- achievements, request envelopes and migration. Pure logic only; no DataStore writes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TestKit = require(script.Parent.TestKit)
local ProfileSchema = require(Shared.Progression.ProfileSchema)
local ProfileMigration = require(Shared.Progression.ProfileMigration)
local XpProgression = require(Shared.Progression.XpProgression)
local CurrencyRules = require(Shared.Progression.CurrencyRules)
local MissionRules = require(Shared.Progression.MissionRules)
local DailyRewardRules = require(Shared.Progression.DailyRewardRules)
local AchievementRules = require(Shared.Progression.AchievementRules)
local ProfileRequestRules = require(Shared.Progression.ProfileRequestRules)
local SettingsRules = require(Shared.Progression.SettingsRules)
local ProfileViewRules = require(Shared.Progression.ProfileViewRules)
local ResultsViewRules = require(Shared.Progression.ResultsViewRules)
local RewardViewRules = require(Shared.Progression.RewardViewRules)
local CosmeticConfig = require(Shared.Config.CosmeticConfig)
local CosmeticRules = require(Shared.Progression.CosmeticRules)
local UnlockRevealRules = require(Shared.Progression.UnlockRevealRules)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local ReceiptLedger = require(script.Parent.Parent.Data.ReceiptLedger)
local ReceiptProcessor = require(script.Parent.Parent.Data.ReceiptProcessor)
local TimeUtil = require(Shared.Util.TimeUtil)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local MissionConfig = require(Shared.Config.MissionConfig)
local DailyRewardConfig = require(Shared.Config.DailyRewardConfig)
local AchievementConfig = require(Shared.Config.AchievementConfig)
local ProfileStore = require(script.Parent.Parent.Data.ProfileStore)

local Phase6Tests = {}

local BASE_NOW = 1700000000

local function newProfile(userId: number?)
	return ProfileSchema.defaults(userId or 1001, BASE_NOW)
end

local function expectValid(profile, label: string)
	local errors = ProfileSchema.validate(profile, profile.userId)
	TestKit.expectEqual(#errors, 0, label .. ": " .. table.concat(errors, "; "))
end

local function claimDays(startState, count: number, firstDay: number)
	local state = startState
	local amounts = {}
	for index = 1, count do
		local ok, updated, amount = DailyRewardRules.claim(state, firstDay + index - 1)
		TestKit.expectTrue(ok, "daily claim " .. tostring(index) .. " should be eligible")
		state = updated
		amounts[#amounts + 1] = amount
	end
	return state, amounts
end

function Phase6Tests.run()
	TestKit.describe("Profile schema", function()
		TestKit.it("a fresh profile is valid and owns only the starter animal", function()
			local profile = newProfile()
			expectValid(profile, "fresh profile")
			TestKit.expectEqual(profile.level, 1, "fresh level")
			TestKit.expectEqual(profile.totalXP, 0, "fresh XP")
			TestKit.expectTrue(profile.animals.owned.deer, "deer owned")
			TestKit.expectEqual(profile.animals.selected, "deer", "starter selection")
			TestKit.expectTrue(profile.worlds.unlocked.greenwood, "starting world")
		end)

		TestKit.it("a profile is bound to its DataStore key", function()
			local profile = newProfile(77)
			local errors = ProfileSchema.validate(profile, 78)
			TestKit.expectAtLeast(#errors, 1, "wrong user id must be rejected")
		end)

		TestKit.it("a level that disagrees with total XP is rejected", function()
			local profile = newProfile()
			profile.totalXP = 5000
			profile.level = 1
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "stale level")
			profile.level = XpProgression.levelForXP(5000)
			expectValid(profile, "matching level")
		end)

		TestKit.it("out-of-range currencies and animals are rejected", function()
			local profile = newProfile()
			profile.currencies.acorns = ProgressionConfig.MAX_CURRENCY + 1
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "currency over cap")
			profile.currencies.acorns = 1.5
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "fractional currency")
			profile.currencies.acorns = 0
			profile.animals.owned.dragon = true
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "unknown animal")
			profile.animals.owned.dragon = nil
			profile.animals.selected = "wolfpup"
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "unowned selection")
		end)

		TestKit.it("the starting world cannot be removed", function()
			local profile = newProfile()
			profile.worlds.unlocked.greenwood = nil
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "missing starting world")
		end)

		TestKit.it("clones do not share nested tables", function()
			local profile = newProfile()
			local copy = ProfileSchema.clone(profile)
			copy.currencies.acorns = 99
			copy.animals.owned.wolfpup = true
			copy.stats.perWorld.greenwood.runs = 5
			TestKit.expectEqual(profile.currencies.acorns, 0, "original currency")
			TestKit.expectEqual(profile.animals.owned.wolf, nil, "original animals")
			TestKit.expectEqual(profile.stats.perWorld.greenwood.runs, 0, "original per-world stats")
		end)

		TestKit.it("the client snapshot carries level, XP and daily state", function()
			local profile = newProfile()
			profile.totalXP = XpProgression.xpToNextLevel(1)
			profile.level = 2
			profile.achievements.distance_50 = { progress = 50, complete = true, claimed = false }
			local snapshot = ProfileSchema.toClientSnapshot(profile, BASE_NOW)
			TestKit.expectEqual(snapshot.level, 2, "snapshot level")
			TestKit.expectEqual(snapshot.xpIntoLevel, 0, "snapshot XP into level")
			TestKit.expectEqual(snapshot.xpNeeded, XpProgression.xpToNextLevel(2), "snapshot XP needed")
			TestKit.expectEqual(snapshot.achievements.ready, 1, "ready achievements")
			TestKit.expectEqual(snapshot.dailyReward.nextSlot, 1, "first daily slot")
			TestKit.expectTrue(snapshot.dailyReward.eligible, "first daily claim eligible")
		end)
	end)

	TestKit.describe("XP curve", function()
		TestKit.it("each level costs more than the last", function()
			local previous = 0
			for level = 1, ProgressionConfig.MAX_LEVEL - 1 do
				local cost = XpProgression.xpToNextLevel(level)
				TestKit.expectTrue(cost > previous, "cost must increase at level " .. tostring(level))
				previous = cost
			end
		end)

		TestKit.it("level boundaries are exact", function()
			local first = XpProgression.xpToNextLevel(1)
			local second = XpProgression.xpToNextLevel(2)
			TestKit.expectEqual(XpProgression.levelForXP(first - 1), 1, "one XP short of level 2")
			TestKit.expectEqual(XpProgression.levelForXP(first), 2, "exactly level 2")
			TestKit.expectEqual(XpProgression.levelForXP(first + second), 3, "exactly level 3")
			local level, into, needed = XpProgression.progress(first + 10)
			TestKit.expectEqual(level, 2, "progress level")
			TestKit.expectEqual(into, 10, "progress into level")
			TestKit.expectEqual(needed, second, "progress needed")
		end)

		TestKit.it("the level cap holds at the maximum XP", function()
			TestKit.expectAtMost(XpProgression.levelForXP(ProgressionConfig.MAX_TOTAL_XP), ProgressionConfig.MAX_LEVEL, "level cap")
			local level, into, needed = XpProgression.progress(ProgressionConfig.MAX_TOTAL_XP)
			TestKit.expectEqual(level, ProgressionConfig.MAX_LEVEL, "capped level")
			TestKit.expectEqual(into, 0, "capped remainder")
			TestKit.expectEqual(needed, 0, "capped requirement")
		end)

		TestKit.it("a run's XP is capped per source and per run", function()
			local huge = XpProgression.xpForRun({
				rows = 100000, nearMisses = 100000, collectibles = 100000, successful = true,
			})
			local maximum = ProgressionConfig.MAX_DISTANCE_XP_PER_RUN
				+ ProgressionConfig.MAX_NEAR_MISS_XP_PER_RUN * ProgressionConfig.XP_PER_NEAR_MISS
				+ ProgressionConfig.MAX_COLLECTIBLE_XP_PER_RUN * ProgressionConfig.XP_PER_COLLECTIBLE
				+ ProgressionConfig.SUCCESSFUL_RUN_XP
			TestKit.expectEqual(huge, maximum, "every source capped")
			TestKit.expectAtMost(huge, ProgressionConfig.MAX_XP_PER_RUN, "per-run cap")
			TestKit.expectEqual(XpProgression.xpForRun({ rows = 10 }), 10, "distance only")
			TestKit.expectEqual(
				XpProgression.xpForRun({ rows = 10, successful = true }),
				XpProgression.xpForRun({ rows = 10 }),
				"too-short bank gains no completion bonus"
			)
		end)
	end)

	TestKit.describe("Currency rules", function()
		TestKit.it("grants stop at the cap and report the overflow", function()
			local balance, granted, overflow = CurrencyRules.grant(ProgressionConfig.MAX_CURRENCY - 2, 5, ProgressionConfig.MAX_CURRENCY)
			TestKit.expectEqual(balance, ProgressionConfig.MAX_CURRENCY, "capped balance")
			TestKit.expectEqual(granted, 2, "granted amount")
			TestKit.expectEqual(overflow, 3, "overflow")
			local same, zero = CurrencyRules.grant(10, 0, 100)
			TestKit.expectEqual(same, 10, "invalid grant keeps balance")
			TestKit.expectEqual(zero, 0, "invalid grant grants nothing")
		end)

		TestKit.it("spending rejects invalid or unaffordable amounts", function()
			TestKit.expectFalse(CurrencyRules.spend(10, 11, 100), "insufficient funds")
			TestKit.expectFalse(CurrencyRules.spend(10, -1, 100), "negative amount")
			TestKit.expectFalse(CurrencyRules.spend(10, 2.5, 100), "fractional amount")
			local ok, balance = CurrencyRules.spend(10, 10, 100)
			TestKit.expectTrue(ok, "exact spend succeeds")
			TestKit.expectEqual(balance, 0, "spent balance")
		end)
	end)

	TestKit.describe("Daily rewards", function()
		TestKit.it("the seven-slot schedule cycles and counts a completed cycle", function()
			local state, amounts = claimDays({ lastClaimDay = -1, streak = 0, cycles = 0, totalClaims = 0 }, 7, 100)
			for index = 1, 7 do
				TestKit.expectEqual(amounts[index], DailyRewardConfig.REWARDS[index], "slot " .. tostring(index))
			end
			TestKit.expectEqual(state.streak, 7, "streak after seven claims")
			TestKit.expectEqual(state.cycles, 1, "completed cycles")
			TestKit.expectEqual(state.totalClaims, 7, "total claims")
			local ok, wrapped, amount = DailyRewardRules.claim(state, 107)
			TestKit.expectTrue(ok, "eighth claim eligible")
			TestKit.expectEqual(amount, DailyRewardConfig.REWARDS[1], "eighth claim wraps to slot 1")
			TestKit.expectEqual(wrapped.streak, 1, "streak wraps")
			TestKit.expectEqual(wrapped.cycles, 1, "cycles do not double count")
		end)

		TestKit.it("a second claim on the same UTC day is refused", function()
			local ok, first = DailyRewardRules.claim({ lastClaimDay = -1, streak = 0 }, 200)
			TestKit.expectTrue(ok, "first claim")
			local again, updated, reason = DailyRewardRules.claim(first, 200)
			TestKit.expectFalse(again, "same-day claim")
			TestKit.expectEqual(updated, nil, "no state returned")
			TestKit.expectEqual(reason, "already_claimed", "refusal reason")
		end)

		TestKit.it("missed days keep the schedule slot", function()
			local state = { lastClaimDay = -1, streak = 0, cycles = 0, totalClaims = 0 }
			local _, first = DailyRewardRules.claim(state, 300)
			local ok, updated, amount = DailyRewardRules.claim(first, 310)
			TestKit.expectTrue(ok, "late claim eligible")
			TestKit.expectEqual(amount, DailyRewardConfig.REWARDS[2], "late claim advances one slot")
			TestKit.expectEqual(updated.streak, 2, "streak after a gap")
		end)

		TestKit.it("a seven-claim streak is a valid persisted profile", function()
			local profile = newProfile()
			profile.dailyReward = claimDays(profile.dailyReward, 7, 400)
			TestKit.expectEqual(profile.dailyReward.streak, 7, "seventh slot persisted")
			expectValid(profile, "day-seven profile")
			local snapshot = ProfileSchema.toClientSnapshot(profile, (400 + 8) * 86400)
			TestKit.expectEqual(snapshot.dailyReward.nextSlot, 1, "next slot wraps")
			TestKit.expectEqual(snapshot.dailyReward.nextReward, DailyRewardConfig.REWARDS[1], "wrapped reward")
		end)
	end)

	TestKit.describe("Mission rules", function()
		TestKit.it("a fresh period starts every mission at zero", function()
			local state = MissionRules.newState(MissionConfig.DAILY, 10)
			TestKit.expectEqual(#MissionConfig.DAILY, 3, "daily mission count")
			for _, entry in pairs(state.entries) do
				TestKit.expectEqual(entry.progress, 0, "fresh progress")
				TestKit.expectFalse(entry.complete, "fresh complete")
			end
		end)

		TestKit.it("progress only advances its own objective and caps at target", function()
			local state = MissionRules.newState(MissionConfig.DAILY, 10)
			MissionRules.apply(state, { rows = 60, collectibles = 2, nearMisses = 5 })
			TestKit.expectEqual(state.entries.daily_distance.progress, 60, "distance progress")
			TestKit.expectEqual(state.entries.daily_collectibles.progress, 2, "collectible progress")
			TestKit.expectTrue(state.entries.daily_near_misses.complete, "near-miss mission complete")
			MissionRules.apply(state, { rows = 500 })
			TestKit.expectEqual(state.entries.daily_distance.progress, 100, "distance capped at target")
			TestKit.expectTrue(state.entries.daily_distance.complete, "distance complete")
			MissionRules.apply(state, { rows = 500 })
			TestKit.expectEqual(state.entries.daily_distance.progress, 100, "complete mission does not overflow")
		end)

		TestKit.it("world missions only credit their own world", function()
			local state = MissionRules.newState(MissionConfig.WEEKLY, 10)
			MissionRules.apply(state, { rows = 500, worldId = "city" })
			TestKit.expectEqual(state.entries.weekly_greenwood.progress, 0, "other world ignored")
			TestKit.expectEqual(state.entries.weekly_distance.progress, 500, "global distance credited")
			MissionRules.apply(state, { rows = 500, worldId = "greenwood" })
			TestKit.expectEqual(state.entries.weekly_greenwood.progress, 200, "world distance capped")
			TestKit.expectTrue(state.entries.weekly_greenwood.complete, "world mission complete")
		end)

		TestKit.it("ready missions pay exactly once", function()
			local state = MissionRules.newState(MissionConfig.DAILY, 10)
			MissionRules.apply(state, { rows = 100, collectibles = 12, nearMisses = 5 })
			local reward, count = MissionRules.claimReady(state)
			TestKit.expectEqual(count, 3, "three missions paid")
			TestKit.expectEqual(reward.acorns, 30 + 35 + 40, "mission acorns")
			TestKit.expectEqual(reward.xp, 40 + 35 + 45, "mission XP")
			local again, secondCount = MissionRules.claimReady(state)
			TestKit.expectEqual(secondCount, 0, "no double payment")
			TestKit.expectEqual(again.acorns, 0, "no second acorns")
			TestKit.expectEqual(MissionRules.readyCount(state), 0, "ready count clears")
		end)

		TestKit.it("a period roll archives unclaimed completions for later payment", function()
			local state = MissionRules.newState(MissionConfig.DAILY, 10)
			MissionRules.apply(state, { rows = 100 })
			local rolled, changed = MissionRules.ensure(state, MissionConfig.DAILY, 11)
			TestKit.expectTrue(changed, "period rolled")
			TestKit.expectEqual(#rolled.pending, 1, "one archived mission")
			TestKit.expectEqual(rolled.entries.daily_distance.progress, 0, "new period resets progress")
			local reward, count = MissionRules.claimReady(rolled)
			TestKit.expectEqual(count, 1, "archived mission paid")
			TestKit.expectEqual(reward.acorns, 30, "archived acorns")
			TestKit.expectEqual(#rolled.pending, 0, "archive cleared")
		end)

		TestKit.it("a same-period ensure is a no-op", function()
			local state = MissionRules.newState(MissionConfig.DAILY, 10)
			local same, changed = MissionRules.ensure(state, MissionConfig.DAILY, 10)
			TestKit.expectFalse(changed, "no roll")
			TestKit.expectEqual(same, state, "state identity preserved")
		end)
	end)

	TestKit.describe("Achievements", function()
		TestKit.it("the catalog is unique and fully mapped to a known metric", function()
			local known = {
				bestDistance = true, totalNearMisses = true, standardAnimalsOwned = true,
				level = true, worldsUnlocked = true, totalRuns = true,
			}
			local seen = {}
			TestKit.expectEqual(#AchievementConfig.LIST, 34, "achievement count")
			for _, definition in ipairs(AchievementConfig.LIST) do
				TestKit.expectFalse(seen[definition.id] == true, "duplicate id " .. definition.id)
				seen[definition.id] = true
				TestKit.expectTrue(known[definition.metric] == true, "unknown metric " .. tostring(definition.metric))
				TestKit.expectTrue(definition.target > 0, "positive target " .. definition.id)
				TestKit.expectEqual(AchievementConfig.get(definition.id), definition, "catalog lookup")
			end
		end)

		TestKit.it("profile counters map to achievement progress", function()
			local profile = newProfile()
			profile.stats.bestDistance = 120
			profile.stats.totalNearMisses = 9
			profile.stats.totalRuns = 4
			profile.level = 3
			profile.animals.owned.wolfpup = true
			profile.worlds.unlocked.city = true
			TestKit.expectEqual(AchievementRules.progressFor("bestDistance", profile), 120, "distance metric")
			TestKit.expectEqual(AchievementRules.progressFor("totalNearMisses", profile), 9, "near-miss metric")
			TestKit.expectEqual(AchievementRules.progressFor("totalRuns", profile), 4, "runs metric")
			TestKit.expectEqual(AchievementRules.progressFor("level", profile), 3, "level metric")
			TestKit.expectEqual(AchievementRules.progressFor("standardAnimalsOwned", profile), 2, "collection metric")
			TestKit.expectEqual(AchievementRules.progressFor("worldsUnlocked", profile), 2, "world metric")
			TestKit.expectEqual(AchievementRules.progressFor("unknown", profile), 0, "unknown metric")
		end)
	end)

	TestKit.describe("Migration and persistence transforms", function()
		TestKit.it("a v1 record migrates to a valid current profile", function()
			local old = {
				schemaVersion = 1,
				currencies = { acorns = 120, acornsEarned = 300 },
				totalXP = 350,
				ownedAnimals = { deer = true, wolfpup = true, dragon = true },
				unlockedWorlds = { greenwood = true, city = true, nowhere = true },
				stats = { bestDistance = 40, totalRuns = 2 },
				dailyReward = { lastClaimDay = 100, streak = 9, cycles = 2, totalClaims = 9 },
			}
			local profile, reason, migrated = ProfileMigration.migrate(old, 55, BASE_NOW)
			TestKit.expectTrue(profile ~= nil, "migration refused: " .. tostring(reason))
			TestKit.expectTrue(migrated, "migration reported")
			expectValid(profile, "migrated profile")
			TestKit.expectEqual(profile.schemaVersion, ProfileSchema.CURRENT_VERSION, "current version")
			TestKit.expectEqual(profile.currencies.acorns, 120, "acorns preserved")
			TestKit.expectEqual(profile.level, XpProgression.levelForXP(350), "level recomputed")
			TestKit.expectTrue(profile.animals.owned.wolfpup, "known animal preserved")
			TestKit.expectEqual(profile.animals.owned.dragon, nil, "unknown animal dropped")
			TestKit.expectTrue(profile.worlds.unlocked.city, "known world preserved")
			TestKit.expectEqual(profile.worlds.unlocked.nowhere, nil, "unknown world dropped")
			TestKit.expectEqual(profile.dailyReward.streak, #DailyRewardConfig.REWARDS, "streak repaired")
		end)

		TestKit.it("a v3 record gains bounded settings defaults", function()
			local old = newProfile(67)
			old.schemaVersion = 3
			old.settings = nil
			local profile, reason, migrated = ProfileMigration.migrate(old, 67, BASE_NOW)
			TestKit.expectTrue(profile ~= nil, "v3 migration refused: " .. tostring(reason))
			TestKit.expectTrue(migrated, "v3 migration reported")
			expectValid(profile, "v3 profile")
			TestKit.expectEqual(profile.settings.reducedMotion, false, "motion default")
			TestKit.expectEqual(profile.settings.textScale, SettingsRules.DEFAULT_TEXT_SCALE, "scale default")
		end)

		TestKit.it("settings outside the allowed range are refused", function()
			local profile = newProfile(68)
			profile.settings.textScale = 1.5
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 68), 1, "large scale refused")
			profile.settings.textScale = 1.0
			profile.settings.reducedMotion = "yes"
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 68), 1, "non-boolean motion refused")
			profile.settings = { reducedMotion = false, textScale = 1.0 }
			TestKit.expectTrue(SettingsRules.apply(profile, true, 1.4), "settings change reported")
			TestKit.expectEqual(profile.settings.textScale, 1.4, "settings applied")
			TestKit.expectFalse(SettingsRules.apply(profile, true, 1.4), "unchanged settings not reported")
		end)

		TestKit.it("a v2 record gains purchase markers without losing currency", function()
			local old = newProfile(66)
			old.schemaVersion = 2
			old.purchases = nil
			old.currencies.acorns = 500
			local profile, reason, migrated = ProfileMigration.migrate(old, 66, BASE_NOW)
			TestKit.expectTrue(profile ~= nil, "v2 migration refused: " .. tostring(reason))
			TestKit.expectTrue(migrated, "v2 migration reported")
			expectValid(profile, "v2 profile")
			TestKit.expectEqual(profile.currencies.acorns, 500, "acorns preserved")
			TestKit.expectEqual(next(profile.purchases.processed), nil, "no purchase markers yet")
		end)

		TestKit.it("purchase markers validate as bounded receipt ids", function()
			local profile = newProfile()
			profile.purchases.processed["receipt-abc_123"] = true
			expectValid(profile, "valid purchase marker")
			profile.purchases.processed[""] = true
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, profile.userId), 1, "empty marker rejected")
		end)

		TestKit.it("future and corrupt records are refused, never replaced", function()
			local future, futureReason = ProfileMigration.migrate({ schemaVersion = 99 }, 1, BASE_NOW)
			TestKit.expectEqual(future, nil, "future record refused")
			TestKit.expectEqual(futureReason, "future_schema", "future reason")
			local corrupt, corruptReason = ProfileMigration.migrate("not a table", 1, BASE_NOW)
			TestKit.expectEqual(corrupt, nil, "non-table refused")
			TestKit.expectEqual(corruptReason, "invalid_profile", "corrupt reason")
			local broken, brokenReason = ProfileMigration.migrate({ schemaVersion = 2, totalXP = "lots" }, 1, BASE_NOW)
			TestKit.expectEqual(broken, nil, "invalid current record refused")
			local reasonText = tostring(brokenReason)
			TestKit.expectTrue(reasonText:find("invalid_profile", 1, true) == 1 or reasonText:find("migration_invalid", 1, true) == 1, "invalid reason")
		end)

		TestKit.it("a new record loads with a session lease", function()
			local transform, outcome = ProfileStore.makeLoadTransform(55, "session-a", 1000)
			local record = transform(nil)
			TestKit.expectTrue(record ~= nil, "new record created")
			TestKit.expectEqual(record.profile.userId, 55, "record user")
			TestKit.expectEqual(record.lock.sessionId, "session-a", "lease owner")
			TestKit.expectEqual(record.lock.expiresAt, 1000 + ProgressionConfig.SESSION_LOCK_SECONDS, "lease expiry")
			TestKit.expectEqual(outcome().kind, "loaded", "load outcome")
		end)

		TestKit.it("a live lease blocks another server and an expired lease does not", function()
			local owner, ownerOutcome = ProfileStore.makeLoadTransform(55, "session-a", 1000)
			local record = owner(nil)
			TestKit.expectEqual(ownerOutcome().kind, "loaded", "owner load")
			local second, secondOutcome = ProfileStore.makeLoadTransform(55, "session-b", 1100)
			TestKit.expectEqual(second(record), nil, "live lease blocks")
			TestKit.expectEqual(secondOutcome().kind, "locked", "blocked outcome")
			local takeover, takeoverOutcome = ProfileStore.makeLoadTransform(55, "session-b", 5000)
			local taken = takeover(record)
			TestKit.expectTrue(taken ~= nil, "expired lease is taken over")
			TestKit.expectEqual(taken.lock.sessionId, "session-b", "new lease owner")
			TestKit.expectEqual(takeoverOutcome().kind, "loaded", "takeover outcome")
		end)

		TestKit.it("malformed records are refused without writing", function()
			local transform, outcome = ProfileStore.makeLoadTransform(55, "session-a", 1000)
			TestKit.expectEqual(transform("garbage"), nil, "non-table record refused")
			TestKit.expectEqual(outcome().kind, "invalid_record", "non-table outcome")
			local badLock, badLockOutcome = ProfileStore.makeLoadTransform(55, "session-a", 1000)
			TestKit.expectEqual(badLock({ profile = {}, lock = { sessionId = 5 } }), nil, "bad lease refused")
			TestKit.expectEqual(badLockOutcome().kind, "invalid_lock", "bad lease outcome")
		end)

		TestKit.it("saves require the current lease and stay valid", function()
			local load = ProfileStore.makeLoadTransform(55, "session-a", 1000)
			local record = load(nil)
			local save = ProfileStore.makeSaveTransform(record.profile, "session-a", 1200)
			local saved = save(record)
			TestKit.expectTrue(saved ~= nil, "owner save accepted")
			TestKit.expectEqual(saved.lock.expiresAt, 1200 + ProgressionConfig.SESSION_LOCK_SECONDS, "lease refreshed")
			local stranger = ProfileStore.makeSaveTransform(record.profile, "session-b", 1200)
			TestKit.expectEqual(stranger(record), nil, "stranger save refused")
			local brokenProfile = ProfileSchema.clone(record.profile)
			brokenProfile.totalXP = 5000
			local invalid = ProfileStore.makeSaveTransform(brokenProfile, "session-a", 1200)
			TestKit.expectEqual(invalid(record), nil, "invalid profile refused")
			local validAgain = ProfileStore.makeSaveTransform(record.profile, "session-a", 1200)
			TestKit.expectTrue(validAgain(record) ~= nil, "valid profile accepted")
		end)

		TestKit.it("release clears the lease only for its owner", function()
			local load = ProfileStore.makeLoadTransform(55, "session-a", 1000)
			local record = load(nil)
			local stranger = ProfileStore.makeReleaseTransform("session-b")
			TestKit.expectEqual(stranger(record), nil, "stranger release refused")
			local owner = ProfileStore.makeReleaseTransform("session-a")
			local released = owner(record)
			TestKit.expectTrue(released ~= nil, "owner release accepted")
			TestKit.expectEqual(released.lock, nil, "lease cleared")
			TestKit.expectEqual(released.profile.userId, 55, "profile preserved")
		end)
	end)

	TestKit.describe("Profile request envelope", function()
		TestKit.it("accepts sync and unlock requests", function()
			local syncOk, sync = ProfileRequestRules.validate({ action = "sync", requestId = 1 })
			TestKit.expectTrue(syncOk, "sync accepted")
			TestKit.expectEqual(sync.action, "sync", "sync action")
			local unlockOk, unlock = ProfileRequestRules.validate({ action = "unlock_animal", requestId = 2, id = "deer" })
			TestKit.expectTrue(unlockOk, "unlock accepted")
			TestKit.expectEqual(unlock.id, "deer", "unlock id")
			local selectOk, selection = ProfileRequestRules.validate({ action = "select_animal", requestId = 3, id = "rabbit" })
			TestKit.expectTrue(selectOk, "select accepted")
			TestKit.expectEqual(selection.id, "rabbit", "select id")
		end)

		TestKit.it("rejects extra, missing and malformed fields", function()
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "sync", requestId = 1, xp = 999 }), "extra field")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "sync" }), "missing request id")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "sync", requestId = 0 }), "zero request id")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "sync", requestId = 1.5 }), "fractional request id")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "sync", requestId = 2147483648 }), "oversized request id")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "claim_daily", requestId = 1, id = "x" }), "unexpected id")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "unlock_animal", requestId = 1, id = string.rep("a", 25) }), "oversized id")
			local settingsOk, settings = ProfileRequestRules.validate({ action = "update_settings", requestId = 5, reducedMotion = true, textScale = 1.3 })
		TestKit.expectTrue(settingsOk, "settings accepted")
		TestKit.expectEqual(settings.textScale, 1.3, "settings scale")
		TestKit.expectFalse(ProfileRequestRules.validate({ action = "update_settings", requestId = 6, reducedMotion = true, textScale = 1.5 }), "scale cap")
		TestKit.expectFalse(ProfileRequestRules.validate({ action = "update_settings", requestId = 7, reducedMotion = true }), "scale required")
		TestKit.expectFalse(ProfileRequestRules.validate({ action = "sync", requestId = 8, reducedMotion = true }), "settings on sync")
		TestKit.expectFalse(ProfileRequestRules.validate({ action = "grant_acorns", requestId = 1 }), "unknown action")
		end)
	end)

	TestKit.describe("Profile presentation", function()
		TestKit.it("summary formats level, XP and acorns", function()
			local view = ProfileViewRules.summary({
				status = "ready", level = 7, xpIntoLevel = 30, xpNeeded = 200,
				currencies = { acorns = 1234 },
			})
			TestKit.expectTrue(view.ready, "ready snapshot")
			TestKit.expectEqual(view.levelText, "LV 7", "level text")
			TestKit.expectEqual(view.xpText, "30 / 200 XP", "xp text")
			TestKit.expectEqual(view.acornText, "1,234", "acorn text")
			TestKit.expectEqual(view.xpRatio, 0.15, "xp ratio")
		end)

		TestKit.it("summary rejects missing data and clamps a full bar", function()
			local empty = ProfileViewRules.summary(nil)
			TestKit.expectFalse(empty.ready, "nil is not ready")
			TestKit.expectEqual(empty.xpRatio, 0, "nil ratio")
			local full = ProfileViewRules.summary({
				status = "ready", level = 2, xpIntoLevel = 500, xpNeeded = 100, currencies = {},
			})
			TestKit.expectEqual(full.xpRatio, 1, "overfilled ratio clamps")
			TestKit.expectEqual(full.acornText, "0", "missing currency")
		end)

		TestKit.it("daily button reflects claimed and claimable states", function()
			local ready = ProfileViewRules.dailyButton({
				status = "ready", dailyReward = { claimedToday = false, eligible = true, nextSlot = 2, nextReward = 35 },
			})
			TestKit.expectTrue(ready.enabled, "claimable")
			TestKit.expectEqual(ready.text, "DAILY +35", "reward text")
			TestKit.expectEqual(ready.detail, "Day 2 of 7", "slot text")
			local claimed = ProfileViewRules.dailyButton({
				status = "ready", dailyReward = { claimedToday = true, eligible = false, nextSlot = 3, nextReward = 45 },
			})
			TestKit.expectFalse(claimed.enabled, "claimed is disabled")
			TestKit.expectEqual(claimed.text, "CLAIMED", "claimed text")
			TestKit.expectFalse(ProfileViewRules.dailyButton(nil).visible, "no snapshot")
		end)

		TestKit.it("world progress carries level, lifetime rows and explicit unlocks", function()
			local progress = ProfileViewRules.worldProgress({
				status = "ready", level = 4, stats = { totalDistance = 275 },
				worlds = { unlocked = { city = true } },
			})
			TestKit.expectEqual(progress.level, 4, "level")
			TestKit.expectEqual(progress.lifetimeRows, 275, "rows")
			TestKit.expectTrue(progress.worlds.unlocked.city, "explicit unlock")
			TestKit.expectEqual(ProfileViewRules.worldProgress(nil), nil, "no snapshot")
		end)

		TestKit.it("counts use thousands separators", function()
			TestKit.expectEqual(ProfileViewRules.formatCount(0), "0", "zero")
			TestKit.expectEqual(ProfileViewRules.formatCount(999), "999", "three digits")
			TestKit.expectEqual(ProfileViewRules.formatCount(1000), "1,000", "four digits")
			TestKit.expectEqual(ProfileViewRules.formatCount(1234567), "1,234,567", "millions")
		end)
	end)
	TestKit.describe("Results presentation", function()
		TestKit.it("a record with a level-up names the best, level and XP", function()
			local line = ResultsViewRules.progressLine({
				rows = 300, bestRows = 250,
				progression = {
					newBest = true, levelBefore = 2, levelAfter = 3,
					xpEarned = 120, accountAcornsEarned = 35,
				},
			})
			TestKit.expectEqual(line, "NEW BEST  ·  LEVEL 3  ·  +120 XP", "record line")
		end)

		TestKit.it("a normal run shows XP and saved acorns", function()
			local line = ResultsViewRules.progressLine({
				rows = 100, bestRows = 250,
				progression = {
					newBest = false, levelBefore = 2, levelAfter = 2,
					xpEarned = 80, accountAcornsEarned = 25,
				},
			})
			TestKit.expectEqual(line, "+80 XP  ·  +25 SAVED", "normal line")
		end)

		TestKit.it("no progression and no record hides the line", function()
			TestKit.expectEqual(ResultsViewRules.progressLine(nil), "", "nil payload")
			TestKit.expectEqual(ResultsViewRules.progressLine({ rows = 100, bestRows = 120 }), "", "no record")
			TestKit.expectEqual(ResultsViewRules.progressLine({ rows = 150, bestRows = 120 }), "NEW BEST", "legacy record")
		end)
	end)
	TestKit.describe("Reward presentation", function()
		TestKit.it("mission rows expose progress, state and rewards", function()
			local snapshot = {
				missions = {
					daily = {
						entries = {
							daily_distance = { id = "daily_distance", target = 100, progress = 40, complete = false, claimed = false, reward = { acorns = 30, xp = 40 } },
							daily_collectibles = { id = "daily_collectibles", target = 12, progress = 12, complete = true, claimed = false, reward = { acorns = 35, xp = 35 } },
						},
						pending = {},
					},
					weekly = { entries = {}, pending = {} },
				},
			}
			local rows = RewardViewRules.missionRows(snapshot, "daily")
			TestKit.expectEqual(#rows, 3, "three daily rows")
			TestKit.expectEqual(rows[1].state, "active", "in-progress state")
			TestKit.expectEqual(rows[1].detail, "Daily · 40 / 100", "progress detail")
			TestKit.expectTrue(rows[1].reward:find("+30 acorns", 1, true) ~= nil, "acorn reward")
			TestKit.expectEqual(rows[2].state, "ready", "completed state")
			TestKit.expectEqual(rows[2].ratio, 1, "completed ratio")
		end)

		TestKit.it("previous-period missions stay visible and claimable", function()
			local snapshot = {
				missions = {
					weekly = {
						entries = {},
						pending = { { id = "weekly_distance", target = 1000, progress = 1000, complete = true, claimed = false, reward = { acorns = 140, xp = 180 } } },
					},
				},
			}
			local rows = RewardViewRules.missionRows(snapshot, "weekly")
			TestKit.expectEqual(#rows, 6, "five current plus one previous")
			TestKit.expectEqual(rows[1].state, "ready", "previous mission ready")
			TestKit.expectEqual(rows[1].detail, "Previous period · 1000 / 1000", "previous detail")
		end)

		TestKit.it("achievement rows clamp metrics and mark ready entries", function()
			local snapshot = {
				level = 2,
				stats = { bestDistance = 60, totalNearMisses = 0, totalRuns = 1 },
				animals = { standardOwned = 1 },
				worlds = { unlocked = { greenwood = true } },
				achievements = {
					entries = {
						distance_50 = { complete = true, claimed = false },
						distance_100 = { complete = false, claimed = false },
					},
				},
			}
			local rows = RewardViewRules.achievementRows(snapshot)
			TestKit.expectEqual(#rows, 34, "all configured achievements")
			local byId = {}
			for _, row in ipairs(rows) do byId[row.id] = row end
			TestKit.expectEqual(byId.distance_50.state, "ready", "claimed-ready state")
			TestKit.expectEqual(byId.distance_50.detail, "Best distance · 50 / 50", "completed detail")
			TestKit.expectEqual(byId.distance_100.detail, "Best distance · 60 / 100", "partial detail")
		end)

		TestKit.it("daily slots mark today and the claimed slot", function()
			local ready = RewardViewRules.dailySlots({ dailyReward = { eligible = true, claimedToday = false, nextSlot = 3 } })
			TestKit.expectEqual(#ready, 7, "seven slots")
			TestKit.expectEqual(ready[3].state, "today", "third slot is today")
			TestKit.expectEqual(ready[2].state, "upcoming", "second slot is upcoming")
			local claimed = RewardViewRules.dailySlots({ dailyReward = { eligible = false, claimedToday = true, nextSlot = 4 } })
			TestKit.expectEqual(claimed[3].state, "claimed", "previous slot is claimed")
			TestKit.expectEqual(claimed[4].state, "upcoming", "next slot is upcoming")
			TestKit.expectEqual(#RewardViewRules.dailySlots(nil), 0, "no snapshot")
		end)

		TestKit.it("summary counts ready missions, achievements and daily", function()
			local summary = RewardViewRules.summary({
				missionReadyCount = 2, achievements = { ready = 3 }, dailyReward = { eligible = true },
			})
			TestKit.expectEqual(summary.total, 6, "total ready")
			TestKit.expectEqual(RewardViewRules.summary(nil).total, 0, "nil summary")
		end)
	end)
	TestKit.describe("Cosmetics", function()
		TestKit.it("catalogue fills ten slots with unique priced items", function()
			TestKit.expectEqual(#CosmeticConfig.SLOTS, 10, "ten slots")
			TestKit.expectEqual(#CosmeticConfig.ITEMS, 58, "fifty-eight cosmetics")
			local seen = {}
			for _, item in ipairs(CosmeticConfig.ITEMS) do
				TestKit.expectFalse(seen[item.id] == true, "unique id " .. item.id)
				seen[item.id] = true
				TestKit.expectTrue(CosmeticConfig.SLOT_IDS[item.slot] == true, "known slot")
				TestKit.expectTrue(item.price >= 400 and item.price <= 6000 and item.price % 1 == 0, "price range")
			end
			TestKit.expectEqual(#CosmeticConfig.forSlot("Hat"), 6, "hat count")
			TestKit.expectEqual(#CosmeticConfig.forSlot("Victory"), 5, "victory count")
		end)

		TestKit.it("ownership and selection stay separate", function()
			local profile = newProfile()
			TestKit.expectFalse(CosmeticRules.owned(profile, "hat_leaf"), "not owned by default")
			profile.cosmetics.owned.hat_leaf = true
			TestKit.expectTrue(CosmeticRules.owned(profile, "hat_leaf"), "owned after grant")
			TestKit.expectEqual(CosmeticRules.validSelection(profile, "Hat", "hat_leaf"), true, "owned hat fits slot")
			TestKit.expectEqual(CosmeticRules.validSelection(profile, "Face", "hat_leaf"), false, "wrong slot rejected")
			TestKit.expectEqual(CosmeticRules.validSelection(profile, "Hat", "hat_crown"), false, "unowned rejected")
			profile.cosmetics.selected.Hat = "hat_leaf"
			TestKit.expectEqual(CosmeticRules.selectedFor(profile, "Hat"), "hat_leaf", "selection reads back")
			expectValid(profile, "valid cosmetics")
		end)

		TestKit.it("fit warnings follow ear length", function()
			TestKit.expectEqual(CosmeticRules.warningFor("rabbit", "hat_antler"), "May clip long ears", "long ears warned")
			TestKit.expectEqual(CosmeticRules.warningFor("cat", "hat_antler"), nil, "short ears clear")
			TestKit.expectEqual(CosmeticRules.warningFor("deer", "hat_leaf"), nil, "no warning item")
		end)

		TestKit.it("profile validation rejects unknown or unowned cosmetics", function()
			local profile = newProfile()
			profile.cosmetics.owned.not_a_real_item = true
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "unknown cosmetic")
			profile = newProfile()
			profile.cosmetics.selected.Hat = "hat_leaf"
			TestKit.expectAtLeast(#ProfileSchema.validate(profile, 1001), 1, "unowned selection")
		end)

		TestKit.it("request envelope accepts buy and equip", function()
			local buyOk, buy = ProfileRequestRules.validate({ action = "buy_cosmetic", requestId = 1, id = "hat_leaf" })
			TestKit.expectTrue(buyOk, "buy accepted")
			TestKit.expectEqual(buy.id, "hat_leaf", "buy id")
			local equipOk, equip = ProfileRequestRules.validate({ action = "equip_cosmetic", requestId = 2, slot = "Hat", id = "hat_leaf" })
			TestKit.expectTrue(equipOk, "equip accepted")
			TestKit.expectEqual(equip.slot, "Hat", "equip slot")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "equip_cosmetic", requestId = 3, id = "hat_leaf" }), "equip needs slot")
			TestKit.expectFalse(ProfileRequestRules.validate({ action = "buy_cosmetic", requestId = 4, id = "hat_leaf", slot = "Hat" }), "buy rejects slot")
		end)

		TestKit.it("seven reveal tiers differ in colour, shape, motion and duration", function()
			local colours, shapes, motions, durations = {}, {}, {}, {}
			for _, rarity in ipairs(UnlockRevealRules.ORDER) do
				local presentation = UnlockRevealRules.get(rarity)
				TestKit.expectFalse(colours[presentation.color] == true, "unique colour " .. rarity)
				TestKit.expectFalse(shapes[presentation.shape] == true, "unique shape " .. rarity)
				TestKit.expectFalse(motions[presentation.motion] == true, "unique motion " .. rarity)
				TestKit.expectFalse(durations[presentation.duration] == true, "unique duration " .. rarity)
				TestKit.expectTrue(type(presentation.soundCue) == "string" and #presentation.soundCue > 0, "sound cue name")
				colours[presentation.color] = true
				shapes[presentation.shape] = true
				motions[presentation.motion] = true
				durations[presentation.duration] = true
			end
			TestKit.expectEqual(UnlockRevealRules.get("Unknown").shape, "circle", "fallback presentation")
		end)

		TestKit.it("client snapshot mirrors cosmetics", function()
			local profile = newProfile()
			profile.cosmetics.owned.hat_leaf = true
			profile.cosmetics.selected.Hat = "hat_leaf"
			local snapshot = ProfileSchema.toClientSnapshot(profile, BASE_NOW)
			TestKit.expectTrue(snapshot.cosmetics.owned.hat_leaf, "owned mirrored")
			TestKit.expectEqual(snapshot.cosmetics.selected.Hat, "hat_leaf", "selection mirrored")
		end)
	end)

	TestKit.describe("Monetization receipts", function()
		local testProduct = {
			id = "test_product", productId = 9001, name = "Test", robux = 10, kind = "acorns", acorns = 50,
			disclosure = "50 acorns.",
		}
		local catalog = { [9001] = testProduct }

		TestKit.it("offer catalogue hides every unconfigured id", function()
			TestKit.expectEqual(#MonetizationConfig.PASSES, 5, "five passes")
			TestKit.expectEqual(#MonetizationConfig.PRODUCTS, 5, "five products")
			TestKit.expectEqual(#MonetizationConfig.visible(), 0, "zero ids configured")
			for _, offer in ipairs(MonetizationConfig.PASSES) do
				TestKit.expectEqual(offer.gamepassId, 0, "pass id unset")
				TestKit.expectTrue(#offer.disclosure > 20, "pass disclosure")
			end
			for _, offer in ipairs(MonetizationConfig.PRODUCTS) do
				TestKit.expectEqual(offer.productId, 0, "product id unset")
				TestKit.expectTrue(#offer.disclosure > 20, "product disclosure")
				TestKit.expectFalse(string.find(string.lower(offer.disclosure), "best value", 1, true) ~= nil, "no fake best value")
			end
			TestKit.expectEqual(MonetizationConfig.acornsPerRobux(MonetizationConfig.PRODUCTS[1]), 1000 / 49, "honest acorn math")
		end)

		TestKit.it("replaying one PurchaseId twenty times grants once", function()
			local ledger = ReceiptLedger.new()
			local grants = 0
			local lastStatus
			for _ = 1, 20 do
				local ok, status = ReceiptProcessor.process({
					PurchaseId = "receipt-1", ProductId = 9001, PlayerId = 42,
				}, ledger, function()
					grants += 1
					return true
				end, catalog)
				lastStatus = status
				if ok then TestKit.expectEqual(status, "granted", "first grant") end
			end
			TestKit.expectEqual(grants, 1, "exactly one grant")
			TestKit.expectEqual(lastStatus, "already_processed", "replay reported as processed")
		end)

		TestKit.it("a failed grant releases the claim for a later retry", function()
			local ledger = ReceiptLedger.new()
			local receipt = { PurchaseId = "receipt-2", ProductId = 9001, PlayerId = 42 }
			local firstOk, firstStatus = ReceiptProcessor.process(receipt, ledger, function()
				return false, "grant_unavailable"
			end, catalog)
			TestKit.expectFalse(firstOk, "first attempt fails")
			TestKit.expectEqual(firstStatus, "grant_unavailable", "grant reason")
			local retryOk = ReceiptProcessor.process(receipt, ledger, function() return true end, catalog)
			TestKit.expectTrue(retryOk, "retry succeeds")
		end)

		TestKit.it("unknown and unconfigured products are never claimed", function()
			local ledger = ReceiptLedger.new()
			local ok, status = ReceiptProcessor.process({
				PurchaseId = "receipt-3", ProductId = 7777, PlayerId = 42,
			}, ledger, function() return true end, {})
			TestKit.expectFalse(ok, "unknown product rejected")
			TestKit.expectEqual(status, "unconfigured_product", "unconfigured reason")
			TestKit.expectEqual(ledger:status("receipt-3"), nil, "nothing claimed")
			TestKit.expectFalse(ReceiptProcessor.process({ PurchaseId = "", ProductId = 9001 }, ledger, function() return true end, catalog), "empty purchase id")
		end)
		TestKit.it("concurrent processing is refused", function()
			local ledger = ReceiptLedger.new()
			TestKit.expectTrue(ledger:claim("receipt-4"), "first claim")
			local claimed, reason = ledger:claim("receipt-4")
			TestKit.expectFalse(claimed, "second claim refused")
			TestKit.expectEqual(reason, "in_progress", "in-progress reason")
			ledger:release("receipt-4")
			TestKit.expectTrue(ledger:claim("receipt-4"), "released claim can retry")
		end)
	end)

	TestKit.describe("UTC periods", function()
		TestKit.it("days and weeks align to UTC boundaries", function()
			TestKit.expectEqual(TimeUtil.utcDay(0), 0, "epoch day")
			TestKit.expectEqual(TimeUtil.utcDay(86399), 0, "last second of day zero")
			TestKit.expectEqual(TimeUtil.utcDay(86400), 1, "first second of day one")
			TestKit.expectEqual(TimeUtil.utcWeek(0), 0, "epoch week")
			TestKit.expectEqual(TimeUtil.utcWeek(4 * 86400), 1, "first Monday starts week one")
			TestKit.expectEqual(TimeUtil.utcWeek(10 * 86400), 1, "Sunday stays in its week")
		end)
	end)
end

return Phase6Tests
