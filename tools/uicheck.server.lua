-- Edit-mode construction smoke test for client screens. `run-in-roblox` cannot run Play mode,
-- but it can require client ModuleScripts, build their instances and exercise public APIs.
--   run-in-roblox --place FawnRush.rbxl --script tools/uicheck.server.lua
local StarterPlayer = game:GetService("StarterPlayer")
local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
local Lobby = require(client.UI.Screens.Lobby)
local RunSelect = require(client.UI.Screens.RunSelect)
local ResultsScreen = require(client.UI.Screens.Results)
local ProgressScreen = require(client.UI.Screens.Progress)
local CollectionScreen = require(client.UI.Screens.Collection)
local CustomizeScreen = require(client.UI.Screens.Customize)
local UnlockRevealScreen = require(client.UI.Screens.UnlockReveal)
local ShopScreen = require(client.UI.Screens.Shop)
local LeaderboardScreen = require(client.UI.Screens.Leaderboard)
local MonetizationConfig = require(game:GetService("ReplicatedStorage").Shared.Config.MonetizationConfig)

local function host()
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(1280, 720)
	frame.Parent = game:GetService("CoreGui")
	return frame
end
local function text(root, name)
	local instance = root:FindFirstChild(name, true)
	assert(instance, name .. " is missing")
	if instance:IsA("TextLabel") then return instance.Text end
	if instance:IsA("TextButton") and instance.Text ~= "" then return instance.Text end
	local label = instance:FindFirstChildWhichIsA("TextLabel")
	assert(label, name .. " has no label")
	return label.Text
end

local lobbyHost = host()
local lobby = Lobby.create(lobbyHost, {})
lobby.setWorld({ name = "City Chaos" }, false, "Level 5")
lobby.setProfile({
	status = "ready", level = 7, xpIntoLevel = 30, xpNeeded = 200,
	currencies = { acorns = 1234 },
	dailyReward = { claimedToday = false, eligible = true, nextSlot = 2, nextReward = 35 },
})
assert(text(lobbyHost, "WorldLine"):find("LV 7", 1, true), "level is missing from the world line")
assert(text(lobbyHost, "WorldLine"):find("1,234 acorns", 1, true), "acorns are missing from the world line")
assert(text(lobbyHost, "DailyButton") == "DAILY +35", "daily reward text")
assert(lobbyHost:FindFirstChild("TasksButton", true), "tasks entry point")
assert(text(lobbyHost, "DailyDetail") == "Day 2 of 7", "daily slot detail")
assert(lobbyHost:FindFirstChild("DailyButton", true).Visible, "daily button should be visible")
local xpBar = lobbyHost:FindFirstChild("XPBar", true)
local xpFill = lobbyHost:FindFirstChild("XPBarFill", true)
assert(xpBar and xpBar.Visible, "XP bar is visible with a profile")
assert(math.abs(xpFill.Size.X.Scale - 0.15) < 0.001, "XP bar ratio")
lobby.setProfile({
	status = "ready", level = 7, xpIntoLevel = 30, xpNeeded = 200,
	currencies = { acorns = 1234 },
	dailyReward = { claimedToday = true, eligible = false, nextSlot = 3, nextReward = 45 },
})
assert(text(lobbyHost, "DailyButton") == "CLAIMED", "claimed text")
assert(not lobbyHost:FindFirstChild("DailyButton", true).Active, "claimed button must be disabled")
lobby.layout(Vector2.new(390, 844))
lobby.setProfile(nil)
assert(not lobbyHost:FindFirstChild("DailyButton", true).Visible, "daily button hides without a profile")
assert(not lobbyHost:FindFirstChild("XPBar", true).Visible, "XP bar hides without a profile")
lobbyHost:Destroy()

local selectHost = host()
local select = RunSelect.create(selectHost, { onPlay = function() end, onBack = function() end, onSelect = function() end })
local function startActive()
	return selectHost:FindFirstChild("StartRun", true).Active
end
select.setProgress({ status = "ready", level = 1, stats = { totalDistance = 0 }, worlds = { unlocked = { greenwood = true } } })
select.setWorld("city")
assert(not startActive(), "city must be locked at level 1")
assert(text(selectHost, "WorldStatus"):find("Level 5", 1, true), "locked status should name the requirement")
select.setProgress({ status = "ready", level = 5, stats = { totalDistance = 1500 }, worlds = { unlocked = { greenwood = true, city = true } } })
assert(startActive(), "city must unlock with the profile")
assert(text(selectHost, "WorldStatus"):find("Unlocked", 1, true), "unlocked status")
select.setProgress(nil)
assert(not startActive(), "no profile means locked")
selectHost:Destroy()

local collectionHost = host()
local collection = CollectionScreen.create(collectionHost, { onBack = function() end, onUnlock = function() end, onSelect = function() end })
collection.setProfile({
	status = "ready",
	currencies = { acorns = 1000 },
	animals = { owned = { deer = true, rabbit = true }, selected = "deer" },
})
collection.show()
assert(text(collectionHost, "Species_deer"):find("EQUIPPED", 1, true), "equipped card label")
assert(text(collectionHost, "Species_rabbit"):find("OWNED", 1, true), "owned card label")
collection.showAnimal("rabbit")
assert(text(collectionHost, "AnimalAction") == "EQUIP", "owned animal can equip")
assert(collectionHost:FindFirstChild("AnimalAction", true).Active, "equip button enabled")
collection.showAnimal("deer")
assert(text(collectionHost, "AnimalAction") == "EQUIPPED", "selected animal is labelled")
assert(not collectionHost:FindFirstChild("AnimalAction", true).Active, "selected animal is disabled")
collection.showAnimal("cat")
assert(text(collectionHost, "AnimalAction") == "UNLOCK · 300", "affordable animal purchase label")
assert(collectionHost:FindFirstChild("AnimalAction", true).Active, "purchase button enabled")
collection.setProfile({
	status = "ready",
	currencies = { acorns = 100 },
	animals = { owned = { deer = true }, selected = "deer" },
})
assert(text(collectionHost, "AnimalAction") == "NEED 300", "insufficient funds label")
assert(not collectionHost:FindFirstChild("AnimalAction", true).Active, "purchase disabled without funds")
collection.hide()
collectionHost:Destroy()

local boughtCosmetic, equippedSlot, equippedCosmetic = nil, nil, nil
local customizeHost = host()
local customize = CustomizeScreen.create(customizeHost, {
	onBack = function() end,
	onBuy = function(itemId) boughtCosmetic = itemId end,
	onEquip = function(slot, itemId) equippedSlot = slot; equippedCosmetic = itemId end,
})
customize.setProfile({
	status = "ready",
	currencies = { acorns = 1000 },
	animals = { selected = "deer" },
	cosmetics = { owned = { hat_leaf = true }, selected = { Hat = "hat_leaf" } },
})
customize.show()
assert(text(customizeHost, "Slot_Hat") == "HAT", "cosmetic slot tab")
assert(text(customizeHost, "Item_1"):find("EQUIPPED", 1, true), "equipped cosmetic card")
assert(text(customizeHost, "Item_2"):find("UNLOCK", 1, true), "unowned cosmetic card")
assert(customizeHost:FindFirstChild("Unequip", true).Active, "unequip enabled")
customize.choose(1)
assert(equippedSlot == "Hat" and equippedCosmetic == nil, "equipped cosmetic unequips")
customize.choose(2)
assert(text(customizeHost, "Item_2"):find("CONFIRM", 1, true), "purchase needs confirmation")
customize.choose(2)
assert(boughtCosmetic == "hat_acorn", "confirmed purchase dispatches")
customize.setSlot("Victory")
assert(customize.selectedSlot() == "Victory", "slot switch")
assert(not customizeHost:FindFirstChild("Item_6", true).Visible, "short slot hides extra card")
customize.hide()
customizeHost:Destroy()

local shopHost = host()
local shop = ShopScreen.create(shopHost, { onBack = function() end })
shop.show()
assert(text(shopHost, "EmptyState") == "No acorn packs are configured.", "empty acorn shop")
MonetizationConfig.PRODUCTS[1].productId = 9001
shop.setTab("Acorns")
assert(text(shopHost, "Name") == "Small Acorn Pouch", "configured offer name")
assert(text(shopHost, "Price"):find("R$ 49", 1, true), "configured offer price")
assert(text(shopHost, "Disclosure"):find("1,000 acorns", 1, true), "disclosure rendered")
MonetizationConfig.PRODUCTS[1].productId = 0
shop.setTab("Passes")
assert(text(shopHost, "EmptyState") == "No passes are configured.", "empty pass shop")
shop.hide()
shopHost:Destroy()

local revealHost = host()
local reveal = UnlockRevealScreen.create(revealHost, { onClose = function() end })
reveal.show("Wolf Pup", "Legendary", "ANIMAL UNLOCKED")
assert(reveal.visible(), "reveal visible")
assert(text(revealHost, "Name") == "Wolf Pup", "reveal name")
assert(text(revealHost, "Rarity") == "LEGENDARY", "reveal rarity")
assert(revealHost:FindFirstChild("UnlockReveal", true):GetAttribute("Rarity") == "Legendary", "reveal attribute")
assert(revealHost:FindFirstChild("Shape", true):FindFirstChild("Glyph") ~= nil, "legendary crown shape")
reveal.show("Bear Cub", "Mythic", "ANIMAL UNLOCKED")
assert(#revealHost:FindFirstChild("Shape", true):GetChildren() > 0, "mythic burst shape")
reveal.show("Moonlit", "Secret", "ANIMAL UNLOCKED")
assert(revealHost:FindFirstChild("Shape", true):FindFirstChildWhichIsA("UIGradient") ~= nil, "secret prism gradient")
reveal.hide()
assert(not reveal.visible(), "reveal hides")
revealHost:Destroy()

local progressHost = host()
local progress
progress = ProgressScreen.create(progressHost, {
	onBack = function() end,
	onClaimMissions = function() end,
	onClaimAchievements = function() end,
	onClaimDaily = function() end,
})
progress.setProfile({
	status = "ready", level = 7, missionReadyCount = 2,
	currencies = { acorns = 1234 },
	dailyReward = { claimedToday = false, eligible = true, nextSlot = 3, nextReward = 45 },
	achievements = { ready = 1, entries = { distance_50 = { complete = true, claimed = false } } },
	stats = { bestDistance = 60, totalNearMisses = 0, totalRuns = 1 },
	animals = { standardOwned = 1 },
	worlds = { unlocked = { greenwood = true } },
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
})
progress.show()
assert(text(progressHost, "missionsTab"):find("MISSIONS · 2", 1, true), "mission ready count on tab")
assert(text(progressHost, "ClaimButton") == "CLAIM ALL  ·  2", "mission claim label")
assert(progressHost:FindFirstChild("ClaimButton", true).Active, "mission claim enabled")
assert(progressHost:FindFirstChild("mission_daily_distance", true), "mission row")
assert(progressHost:FindFirstChild("mission_daily_collectibles", true), "ready mission row")
progress.setTab("achievements")
assert(text(progressHost, "achievementsTab"):find("ACHIEVEMENTS · 1", 1, true), "achievement ready count")
assert(progressHost:FindFirstChild("achievement_distance_50", true), "ready achievement row")
progress.setTab("daily")
assert(text(progressHost, "ClaimButton") == "CLAIM DAILY", "daily claim label")
assert(progressHost:FindFirstChild("daily_3", true), "today's daily slot")
progress.setBusy("claim_daily", true)
assert(not progressHost:FindFirstChild("ClaimButton", true).Active, "claim disabled while busy")
progress.setBusy("claim_daily", false)
progress.setStatus("Daily reward saved.")
progress.layout(Vector2.new(390, 844))
assert(progressHost:FindFirstChild("ClaimButton", true).Position.Y.Scale < 0.3, "claim stays above the list on a phone")
progress.hide()
progressHost:Destroy()

local resultsHost = host()
local results = ResultsScreen.create(resultsHost, {})
results.show({
	rows = 300, score = 4200, acorns = 35, bestRows = 250,
	progression = { newBest = true, levelBefore = 2, levelAfter = 3, xpEarned = 120, accountAcornsEarned = 35 },
})
assert(text(resultsHost, "Header") == "LEVEL UP · LEVEL 3", "level-up header")
assert(text(resultsHost, "ProgressLine") == "NEW BEST  ·  LEVEL 3  ·  +120 XP", "results progression line")
results.hide()
resultsHost:Destroy()

local leaderboardHost = host()
local board = LeaderboardScreen.create(leaderboardHost, { onBack = function() end, onScope = function() end })
board.setProfile({ stats = { bestDistance = 4321 } })
board.setEntries({
	{ rank = 1, name = "Ash", rows = 1200, isSelf = false },
	{ rank = 2, name = "Birch", rows = 640, isSelf = true },
}, { persistent = true, stale = false })
board.show()
assert(text(leaderboardHost, "PersonalText") == "YOUR BEST   4,321 rows", "personal best rows")
local firstRow = leaderboardHost:FindFirstChild("Rank_1", true)
assert(firstRow, "first board row")
assert(text(firstRow, "Rows") == "1,200", "thousands separators on board rows")
board.setEntries({}, { persistent = false })
assert(leaderboardHost:FindFirstChild("Empty", true).Visible, "empty board state")
assert(text(leaderboardHost, "BoardNote"):find("Session board", 1, true), "session-local disclosure")
board.setScope("weekly")
assert(text(leaderboardHost, "Subtitle"):find("this week", 1, true), "weekly subtitle")
board.layout(Vector2.new(390, 844))
board.hide()
leaderboardHost:Destroy()

print("[ui] ok=true lobby=true worlds=true shop=true collection=true customize=true reveal=true progress=true results=true leaderboard=true")