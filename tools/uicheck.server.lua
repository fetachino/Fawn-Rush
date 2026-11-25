-- Edit-mode construction smoke test for client screens. `run-in-roblox` cannot run Play mode,
-- but it can require client ModuleScripts, build their instances and exercise public APIs.
--   run-in-roblox --place FawnRush.rbxl --script tools/uicheck.server.lua
local StarterPlayer = game:GetService("StarterPlayer")
local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
local Lobby = require(client.UI.Screens.Lobby)
local RunSelect = require(client.UI.Screens.RunSelect)
local ResultsScreen = require(client.UI.Screens.Results)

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

local resultsHost = host()
local results = ResultsScreen.create(resultsHost, {})
results.show({
	rows = 300, score = 4200, acorns = 35, bestRows = 250,
	progression = { newBest = true, levelBefore = 2, levelAfter = 3, xpEarned = 120, accountAcornsEarned = 35 },
})
assert(text(resultsHost, "ProgressLine") == "NEW BEST  ·  LEVEL 3  ·  +120 XP", "results progression line")
results.hide()
resultsHost:Destroy()

print("[ui] ok=true lobby=true worlds=true results=true")