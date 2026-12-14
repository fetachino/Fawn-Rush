--!nonstrict
-- UI hub: screen construction, navigation, transitions and profile-backed accessibility settings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local WorldUnlock = require(Shared.Simulation.WorldUnlock)
local AnimalConfig = require(Shared.Config.AnimalConfig)
local CosmeticConfig = require(Shared.Config.CosmeticConfig)
local SettingsRules = require(Shared.Progression.SettingsRules)

local Theme = require(script.Parent.Parent.UI.Theme)
local LobbyScreen = require(script.Parent.Parent.UI.Screens.Lobby)
local RunSelect = require(script.Parent.Parent.UI.Screens.RunSelect)
local Collection = require(script.Parent.Parent.UI.Screens.Collection)
local Customize = require(script.Parent.Parent.UI.Screens.Customize)
local Shop = require(script.Parent.Parent.UI.Screens.Shop)
local Settings = require(script.Parent.Parent.UI.Screens.Settings)
local HUD = require(script.Parent.Parent.UI.Screens.HUD)
local ResultsScreen = require(script.Parent.Parent.UI.Screens.Results)
local ProgressScreen = require(script.Parent.Parent.UI.Screens.Progress)
local UnlockRevealScreen = require(script.Parent.Parent.UI.Screens.UnlockReveal)
local LeaderboardScreen = require(script.Parent.Parent.UI.Screens.Leaderboard)

local SessionController = require(script.Parent.SessionController)
local LeaderboardController = require(script.Parent.LeaderboardController)
local AudioController = require(script.Parent.AudioController)
local ProfileController = require(script.Parent.ProfileController)
local InputController = require(script.Parent.InputController)

local UIController = {}

local playerGui = nil
local screenGui = nil
local safeFrame = nil
local uiScale = nil
local lobby = nil
local runSelect = nil
local collection = nil
local customize = nil
local shop = nil
local settings = nil
local hud = nil
local results = nil
local progressScreen = nil
local unlockReveal = nil
local leaderboard = nil
local pendingAnimalReveal = nil
local pendingCosmeticReveal = nil
local busyToken = 0
local activeScreen = nil
local settingsState = { reducedMotion = false, textScale = SettingsRules.DEFAULT_TEXT_SCALE }
local settingsSaveToken = 0
local screens = {}
local screenScales = {}
local transitionTokens = {}
local transitionTweens = {}
local sessionConnections = {}
local cameraViewportConnection = nil
local currentCameraConnection = nil
local pendingStartRequest = nil
local pendingStartAccepted = false
local profileNotice = false
local gamepadConnectedConnection = nil

local function cancelTransition(frame: GuiObject)
	local running = transitionTweens[frame]
	transitionTweens[frame] = nil
	if running then
		for _, tween in ipairs(running) do
			tween:Cancel()
		end
	end
end

local function cleanup()
	if pendingStartRequest then
		SessionController.cancelStartRequest(pendingStartRequest)
		pendingStartRequest = nil
	end
	pendingStartAccepted = false

	for _, connection in ipairs(sessionConnections) do
		connection:Disconnect()
	end
	table.clear(sessionConnections)
	LeaderboardController.stop()

	local frames = {}
	for frame in pairs(transitionTweens) do
		frames[#frames + 1] = frame
	end
	for _, frame in ipairs(frames) do
		cancelTransition(frame)
	end
	table.clear(transitionTokens)

	if cameraViewportConnection then
		cameraViewportConnection:Disconnect()
		cameraViewportConnection = nil
	end
	if currentCameraConnection then
		currentCameraConnection:Disconnect()
		currentCameraConnection = nil
	end
	if gamepadConnectedConnection then
		gamepadConnectedConnection:Disconnect()
		gamepadConnectedConnection = nil
	end

	local selected = GuiService.SelectedObject
	if selected and screenGui and selected:IsDescendantOf(screenGui) then
		GuiService.SelectedObject = nil
	end
	activeScreen = nil
end

local function isVisibleInScreen(instance: Instance, frame: GuiObject): boolean
	local current = instance
	while current and current ~= frame do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end
	return current == frame
end

local function focusScreen(api)
	if not UserInputService.GamepadEnabled then
		GuiService.SelectedObject = nil
		return
	end

	local frame = api and api.instance
	if not frame then
		GuiService.SelectedObject = nil
		return
	end

	local priorities = {
		LobbyScreen = { "PlayButton" },
		RunSelectScreen = { "StartRun", "PreviousWorld", "NextWorld", "Back" },
		CollectionScreen = { "Back", "Species_deer" },
		CustomizeScreen = { "Back" },
		ShopScreen = { "Back", "AcornsTab" },
		SettingsScreen = { "Back", "ReducedMotion", "TextScaleDown" },
		ResultsScreen = { "RetryButton", "LobbyButton" },
	}

	local function canSelect(instance: Instance?): boolean
		return instance ~= nil
			and instance:IsA("GuiButton")
			and instance.Active
			and instance.Selectable
			and isVisibleInScreen(instance, frame)
	end

	for _, name in ipairs(priorities[frame.Name] or {}) do
		local candidate = frame:FindFirstChild(name, true)
		if canSelect(candidate) then
			GuiService.SelectedObject = candidate
			return
		end
	end
	for _, candidate in ipairs(frame:GetDescendants()) do
		if canSelect(candidate) then
			GuiService.SelectedObject = candidate
			return
		end
	end
	GuiService.SelectedObject = nil
end

local function originOf(frame: GuiObject): UDim2
	return UDim2.new(frame.Position.X.Scale, frame.Position.X.Offset, frame.Position.Y.Scale, frame.Position.Y.Offset)
end

local function animateScreen(api, visible: boolean, payload)
	if not api then return end
	local frame = api.instance
	if not frame then
		if visible then api.show(payload) else api.hide() end
		return
	end
	transitionTokens[frame] = (transitionTokens[frame] or 0) + 1
	local token = transitionTokens[frame]
	cancelTransition(frame)
	local origin = originOf(frame)
	if frame:GetAttribute("HomePositionSet") ~= true then
		frame:SetAttribute("HomePositionXScale", origin.X.Scale)
		frame:SetAttribute("HomePositionXOffset", origin.X.Offset)
		frame:SetAttribute("HomePositionYScale", origin.Y.Scale)
		frame:SetAttribute("HomePositionYOffset", origin.Y.Offset)
		frame:SetAttribute("HomePositionSet", true)
	end
	local home = UDim2.new(
		frame:GetAttribute("HomePositionXScale") or 0,
		frame:GetAttribute("HomePositionXOffset") or 0,
		frame:GetAttribute("HomePositionYScale") or 0,
		frame:GetAttribute("HomePositionYOffset") or 0
	)
	local scale = screenScales[frame]

	if visible then
		api.show(payload)
		frame.Visible = true
		if Theme.reducedMotion then
			frame.Position = home
			if scale then scale.Scale = 1 end
			return
		end
		frame.Position = home + UDim2.fromOffset(0, 14)
		if scale then scale.Scale = 0.98 end
		local tween = TweenService:Create(frame, TweenInfo.new(Theme.duration("base"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = home })
		local running = { tween }
		if scale then
			local scaleTween = TweenService:Create(scale, TweenInfo.new(Theme.duration("base"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
			running[#running + 1] = scaleTween
		scaleTween:Play()
		end
		transitionTweens[frame] = running
		tween.Completed:Connect(function()
			if transitionTokens[frame] == token and transitionTweens[frame] == running then
				transitionTweens[frame] = nil
			end
		end)
		tween:Play()
	else
		if not frame.Visible then
			api.hide()
			frame.Position = home
			if scale then scale.Scale = 1 end
			return
		end
		if Theme.reducedMotion then
			api.hide()
			frame.Position = home
			if scale then scale.Scale = 1 end
			return
		end
		local tween = TweenService:Create(frame, TweenInfo.new(Theme.duration("fast"), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = home + UDim2.fromOffset(0, 10) })
		local running = { tween }
		if scale then
			local scaleTween = TweenService:Create(scale, TweenInfo.new(Theme.duration("fast"), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.99 })
			running[#running + 1] = scaleTween
			scaleTween:Play()
		end
		transitionTweens[frame] = running
		tween.Completed:Connect(function(playbackState)
			if transitionTokens[frame] == token and playbackState == Enum.PlaybackState.Completed then
				transitionTweens[frame] = nil
				api.hide()
				frame.Position = home
				if scale then scale.Scale = 1 end
			end
		end)
		tween:Play()
	end
end

local function changeScreen(api, payload)
	for _, screen in ipairs(screens) do
		if screen ~= api then
			animateScreen(screen, false)
		end
	end
	activeScreen = api
	animateScreen(api, true, payload)
	focusScreen(api)
end

local function updateScale()
	local camera = Workspace.CurrentCamera
	if not camera or not uiScale or not safeFrame then return end
	local viewport = camera.ViewportSize
	local scale = Theme.scaleFor(viewport)
	local topLeftInset, bottomRightInset = GuiService:GetGuiInset()
	local insets = {
		left = topLeftInset.X,
		top = topLeftInset.Y,
		right = bottomRightInset.X,
		bottom = bottomRightInset.Y,
	}

	uiScale.Scale = scale
	safeFrame.Position = UDim2.fromOffset(insets.left + 12, insets.top + 12)
	safeFrame.Size = UDim2.fromOffset(
		math.max(0, viewport.X - insets.left - insets.right - 24) / scale,
		math.max(0, viewport.Y - insets.top - insets.bottom - 24) / scale
	)
	if lobby then lobby.layout(viewport, insets) end
	if runSelect then runSelect.layout(viewport, insets) end
	if collection then collection.layout(viewport, insets) end
	if customize then customize.layout(viewport, insets) end
	if shop then shop.layout(viewport, insets) end
	if settings then settings.layout(viewport, insets) end
	if hud then hud.layout(viewport, insets) end
	if results then results.layout(viewport, insets) end
	if progressScreen then progressScreen.layout(viewport, insets) end
	if unlockReveal then unlockReveal.layout(viewport, insets) end
	if leaderboard then leaderboard.layout(viewport, insets) end
end

local function applyWorldChip()
	if not lobby then return end
	local world = WorldConfig.get(SessionController.selectedWorld)
	local progress = ProfileController.get()
	local unlocked = progress ~= nil and WorldUnlock.isUnlocked(world.id, WorldUnlock.progressOf(progress))
	local playable = (not GameConfig.WORLD_UNLOCK_ENFORCED) or unlocked
	lobby.setWorld(world, playable, WorldUnlock.describe(world.id))
end

local function applySettings(values)
	local clean = SettingsRules.normalize(values)
	settingsState.reducedMotion = clean.reducedMotion
	settingsState.textScale = clean.textScale
	Theme.setReducedMotion(clean.reducedMotion)
	Theme.setTextScale(clean.textScale)
	if screenGui then Theme.applyTextScale(screenGui) end
	if settings then settings.setSettings(settingsState) end
end

local function persistSettings()
	settingsSaveToken += 1
	local token = settingsSaveToken
	task.delay(0.25, function()
		if token ~= settingsSaveToken or not ProfileController.isReady() then return end
		ProfileController.updateSettings(settingsState.reducedMotion, settingsState.textScale)
	end)
end

local function applyProfile(snapshot, status, reason)
	if type(snapshot) == "table" and snapshot.settings ~= nil then
		applySettings(snapshot.settings)
		updateScale()
	end
	if lobby then
		lobby.setProfile(snapshot)
	end
	if runSelect then
		runSelect.setProgress(snapshot)
	end
	if progressScreen then
		progressScreen.setProfile(snapshot)
	end
	if collection then
		collection.setProfile(snapshot)
	end
	if customize then
		customize.setProfile(snapshot)
	end
	if leaderboard then
		leaderboard.setProfile(snapshot)
	end
	if type(snapshot) == "table" and type(snapshot.animals) == "table" and type(snapshot.animals.selected) == "string" then
		SessionController.selectedAnimal = snapshot.animals.selected
	end
	applyWorldChip()
	if status ~= "ready" and reason and lobby and lobby.visible() and not pendingStartRequest then
		lobby.setStatus(reason == "profile_unavailable"
			and "Progress unavailable. Rejoin to try again."
			or "Loading your progress…")
		profileNotice = true
	elseif status == "ready" and profileNotice then
		profileNotice = false
		if lobby and lobby.visible() and not pendingStartRequest then
			lobby.setStatus(nil)
		end
	end
end

local UI_ACTION = {
	claim_daily = "claim_daily",
	claim_missions_ready = "claim_missions",
	claim_achievements_ready = "claim_achievements",
}

local function requestDaily()
	if not ProfileController.isReady() or ProfileController.isPending("claim_daily") then
		return
	end
	lobby.setDailyBusy(true)
	if progressScreen then progressScreen.setBusy("claim_daily", true) end
	ProfileController.claimDaily()
	task.delay(5, function()
		if not ProfileController.isPending("claim_daily") then return end
		ProfileController.clearPending("claim_daily")
		lobby.setDailyBusy(false)
		if progressScreen then
			progressScreen.setBusy("claim_daily", false)
			progressScreen.setStatus("No response from the server. Check your connection and try again.", true)
		end
		lobby.setStatus("No response from the server. Check your connection and try again.")
	end)
end

local function requestProgressClaim(uiAction: string, remoteAction: string, method)
	if not ProfileController.isReady() or ProfileController.isPending(remoteAction) then
		return
	end
	progressScreen.setBusy(uiAction, true)
	progressScreen.setStatus("Claiming…")
	method()
	task.delay(5, function()
		if not ProfileController.isPending(remoteAction) then return end
		ProfileController.clearPending(remoteAction)
		progressScreen.setBusy(uiAction, false)
		progressScreen.setStatus("No response from the server. Check your connection and try again.", true)
	end)
end

local function requestAnimal(action: string, method)
	if not ProfileController.isReady() or ProfileController.isPending(action) then
		return
	end
	collection.setBusy(true)
	collection.setStatus("Saving…")
	method()
	task.delay(5, function()
		if not ProfileController.isPending(action) then return end
		ProfileController.clearPending(action)
		collection.setBusy(false)
		collection.setStatus("No response from the server. Check your connection and try again.", true)
	end)
end

local function requestCosmetic(action: string, method)
	if not ProfileController.isReady() or ProfileController.isPending(action) then
		return
	end
	customize.setBusy(true)
	customize.setStatus("Saving…")
	method()
	task.delay(5, function()
		if not ProfileController.isPending(action) then return end
		ProfileController.clearPending(action)
		customize.setBusy(false)
		customize.setStatus("No response from the server. Check your connection and try again.", true)
	end)
end

local function profileMessage(): string
	return ProfileController.status() == "unavailable"
		and "Progress unavailable. Rejoin to try again."
		or "Your progress is still loading. Try again in a moment."
end

local function goHome()
	lobby.setStatus(nil)
	changeScreen(lobby)
	applyWorldChip()
end

local function requestLeaderboard(scope: string)
	leaderboard.setLoading(true)
	LeaderboardController.request(scope, function(entries, meta)
		if not leaderboard.visible() or leaderboard.selectedScope() ~= scope then return end
		leaderboard.setEntries(entries, meta)
	end)
end

local function openLeaderboard()
	leaderboard.setProfile(ProfileController.get())
	leaderboard.setScope("global")
	changeScreen(leaderboard)
	requestLeaderboard("global")
end

local function startRun(worldId: string?)
	if pendingStartRequest ~= nil then
		return
	end
	if not ProfileController.isReady() then
		lobby.setStatus(profileMessage())
		profileNotice = true
		return
	end
	if worldId and WorldConfig.exists(worldId) then
		SessionController.selectedWorld = worldId
	end
	if activeScreen == runSelect then
		changeScreen(lobby)
	end
	busyToken += 1
	local token = busyToken
	lobby.setStatus(nil)
	lobby.setBusy(true)
	local requestId, requestError = SessionController.requestStart(worldId or SessionController.selectedWorld)
	if not requestId then
		busyToken += 1
		lobby.setBusy(false)
		local message = requestError == "invalid_world"
			and "That world is unavailable. Choose another world."
			or "A run is already in progress."
		lobby.setStatus(message)
		lobby.setStartState("failure")
		return
	end
	pendingStartRequest = requestId
	pendingStartAccepted = false

	-- A missing server response must never leave the primary action permanently loading.
	task.delay(4, function()
		if token ~= busyToken or pendingStartRequest ~= requestId then
			return
		end
		SessionController.cancelStartRequest(requestId)
		pendingStartRequest = nil
		local accepted = pendingStartAccepted
		pendingStartAccepted = false
		lobby.setBusy(false)
		if lobby.visible() then
			local message = accepted
				and "The server accepted the run, but the course has not loaded. Check your connection."
				or "The server has not confirmed the run. Check your connection and try again."
			lobby.setStatus(message)
			lobby.setStartState("failure")
		end
	end)
end

local function buildRoot()
	playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FawnRushUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 10
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	safeFrame = Instance.new("Frame")
	safeFrame.Name = "SafeFrame"
	safeFrame.BackgroundTransparency = 1
	safeFrame.Position = UDim2.fromOffset(12, 12)
	safeFrame.Size = UDim2.new(1, -24, 1, -24)
	safeFrame.Parent = screenGui

	uiScale = Instance.new("UIScale")
	uiScale.Parent = safeFrame
	screenGui.Destroying:Connect(cleanup)
end

function UIController.init()
	buildRoot()

	lobby = LobbyScreen.create(safeFrame, {
		onPlay = function() startRun(SessionController.selectedWorld) end,
		onWorlds = function() changeScreen(runSelect, SessionController.selectedWorld) end,
		onCollection = function()
			if not ProfileController.isReady() then
				lobby.setStatus(profileMessage())
				profileNotice = true
				return
			end
			collection.setProfile(ProfileController.get())
			changeScreen(collection)
		end,
		onCustomize = function()
			if not ProfileController.isReady() then
				lobby.setStatus(profileMessage())
				profileNotice = true
				return
			end
			customize.setProfile(ProfileController.get())
			customize.setStatus(nil)
			changeScreen(customize)
		end,
		onShop = function() changeScreen(shop) end,
		onLeaderboard = openLeaderboard,
		onSettings = function() settings.setSettings(settingsState); changeScreen(settings) end,
		onProgress = function()
			if not ProfileController.isReady() then
				lobby.setStatus(profileMessage())
				profileNotice = true
				return
			end
			progressScreen.setProfile(ProfileController.get())
			progressScreen.setStatus(nil)
			changeScreen(progressScreen)
		end,
		onDaily = requestDaily,
	})

	runSelect = RunSelect.create(safeFrame, {
		onSelect = function(worldId: string)
			SessionController.selectedWorld = worldId
			AudioController.setWorld(worldId)
			applyWorldChip()
			runSelect.setWorld(worldId)
		end,
		onPlay = startRun,
		onBack = goHome,
	})
	progressScreen = ProgressScreen.create(safeFrame, {
		onBack = goHome,
		onClaimMissions = function()
			requestProgressClaim("claim_missions", "claim_missions_ready", ProfileController.claimMissions)
		end,
		onClaimAchievements = function()
			requestProgressClaim("claim_achievements", "claim_achievements_ready", ProfileController.claimAchievements)
		end,
		onClaimDaily = requestDaily,
	})
	collection = Collection.create(safeFrame, {
		onBack = goHome,
		onUnlock = function(animalId: string)
			pendingAnimalReveal = animalId
			requestAnimal("unlock_animal", function()
				ProfileController.unlockAnimal(animalId)
			end)
		end,
		onSelect = function(animalId: string)
			requestAnimal("select_animal", function()
				ProfileController.selectAnimal(animalId)
			end)
		end,
	})
	customize = Customize.create(safeFrame, {
		onBack = goHome,
		onBuy = function(itemId: string)
			pendingCosmeticReveal = itemId
			requestCosmetic("buy_cosmetic", function()
				ProfileController.buyCosmetic(itemId)
			end)
		end,
		onEquip = function(slot: string, itemId: string?)
			requestCosmetic("equip_cosmetic", function()
				ProfileController.equipCosmetic(slot, itemId)
			end)
		end,
	})
	shop = Shop.create(safeFrame, {
		onBack = goHome,
		onPurchase = function(offer)
			local localPlayer = Players.LocalPlayer
			if not localPlayer or not offer then return end
			pcall(function()
				if offer.gamepassId and offer.gamepassId > 0 then
					MarketplaceService:PromptGamePassPurchase(localPlayer, offer.gamepassId)
				elseif offer.productId and offer.productId > 0 then
					MarketplaceService:PromptProductPurchase(localPlayer, offer.productId)
				end
			end)
		end,
	})
	settings = Settings.create(safeFrame, {
		onBack = goHome,
		onReducedMotion = function(enabled: boolean)
			settingsState.reducedMotion = enabled
			Theme.setReducedMotion(enabled)
			persistSettings()
		end,
		onTextScale = function(scale: number)
			settingsState.textScale = scale
			Theme.setTextScale(scale)
			Theme.applyTextScale(screenGui)
			updateScale()
			persistSettings()
		end,
	})
	settings.setSettings(settingsState)

	hud = HUD.create(safeFrame, {
		onPad = function(dir, pressed) InputController.setPad(dir, pressed) end,
		onJump = function() InputController.queueJump() end,
	})
	unlockReveal = UnlockRevealScreen.create(safeFrame, {})
	leaderboard = LeaderboardScreen.create(safeFrame, {
		onBack = goHome,
		onScope = requestLeaderboard,
	})

	results = ResultsScreen.create(safeFrame, {
		onRetry = function()
			changeScreen(lobby)
			startRun(SessionController.selectedWorld)
		end,
		onLobby = function()
			SessionController.returnToLobby()
		end,
	})

	screens = { lobby, runSelect, progressScreen, collection, customize, shop, settings, hud, results, leaderboard }
	for _, screen in ipairs(screens) do
		local frame = screen.instance
		if frame then
			local scale = Instance.new("UIScale")
			scale.Scale = 1
			scale.Parent = frame
			screenScales[frame] = scale
			frame.Visible = false
		end
	end
	changeScreen(lobby)
	applyProfile(ProfileController.get(), ProfileController.status(), ProfileController.reason())
	updateScale()

	local function watchCamera(camera)
		if cameraViewportConnection then
			cameraViewportConnection:Disconnect()
			cameraViewportConnection = nil
		end
		if camera then
			cameraViewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
		end
	end
	watchCamera(Workspace.CurrentCamera)
	if gamepadConnectedConnection then
		gamepadConnectedConnection:Disconnect()
	end
	gamepadConnectedConnection = UserInputService.GamepadConnected:Connect(function()
		if activeScreen then
			focusScreen(activeScreen)
		end
	end)
	if currentCameraConnection then
		currentCameraConnection:Disconnect()
	end
	currentCameraConnection = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watchCamera(Workspace.CurrentCamera)
		updateScale()
	end)
end

function UIController.start()
	sessionConnections[#sessionConnections + 1] = SessionController.signals.startResult:Connect(function(payload)
		if pendingStartRequest ~= payload.requestId then
			return
		end
		if payload.success then
			pendingStartAccepted = true
			if lobby.visible() then
				lobby.setStatus("Run accepted. Loading the course…")
			end
			return
		end

		pendingStartRequest = nil
		pendingStartAccepted = false
		busyToken += 1
		lobby.setBusy(false)
		local message
		if payload.reason == "locked" then
			message = "That world is locked. Choose another world."
		elseif payload.reason == "already_running" then
			message = "A run is already in progress."
		elseif payload.reason == "invalid_world" then
			message = "That world is unavailable. Choose another world."
		else
			message = "The run could not start. Please try again."
		end
		lobby.setStatus(message)
		if lobby.visible() then
			lobby.setStartState("failure")
		end
	end)

	sessionConnections[#sessionConnections + 1] = SessionController.signals.runStarted:Connect(function()
		busyToken += 1
		pendingStartRequest = nil
		pendingStartAccepted = false
		changeScreen(hud)
	end)

	sessionConnections[#sessionConnections + 1] = SessionController.signals.stateUpdated:Connect(function(payload)
		hud.update(payload)
	end)

	sessionConnections[#sessionConnections + 1] = SessionController.signals.runEnded:Connect(function(payload)
		changeScreen(results, payload)
	end)

	sessionConnections[#sessionConnections + 1] = SessionController.signals.returnedToLobby:Connect(function()
		busyToken += 1
		pendingStartRequest = nil
		pendingStartAccepted = false
		changeScreen(lobby)
		applyWorldChip()
	end)

	sessionConnections[#sessionConnections + 1] = ProfileController.updated:Connect(applyProfile)
	sessionConnections[#sessionConnections + 1] = ProfileController.result:Connect(function(payload)
		if payload.action == "buy_cosmetic" or payload.action == "equip_cosmetic" then
			customize.setBusy(false)
			if payload.success then
				if payload.action == "buy_cosmetic" and pendingCosmeticReveal then
					local item = CosmeticConfig.get(pendingCosmeticReveal)
					if item and unlockReveal then unlockReveal.show(item.name, item.rarity, "COSMETIC UNLOCKED") end
				end
				pendingCosmeticReveal = nil
				customize.setStatus(payload.action == "buy_cosmetic" and "Unlocked. Equip it free." or "Loadout saved.")
				return
			end
			pendingCosmeticReveal = nil
			local reason = payload.reason
			local message = reason == "insufficient_funds" and "Not enough acorns for this cosmetic."
				or reason == "already_owned" and "You already own this cosmetic."
				or reason == "not_owned" and "Unlock this cosmetic before equipping it."
				or reason == "unknown_cosmetic" and "That cosmetic is no longer available."
				or reason == "slot_mismatch" and "That cosmetic belongs in another slot."
				or reason == "profile_unavailable" and "Progress unavailable. Rejoin to try again."
				or "The cosmetic could not be updated. Try again."
			customize.setStatus(message, true)
			return
		end
		if payload.action == "unlock_animal" or payload.action == "select_animal" then
			collection.setBusy(false)
			if payload.success then
				if payload.action == "unlock_animal" and pendingAnimalReveal then
					local animal = AnimalConfig.animals[pendingAnimalReveal]
					if animal and unlockReveal then unlockReveal.show(animal.name, animal.rarity, "ANIMAL UNLOCKED") end
				end
				pendingAnimalReveal = nil
				collection.setStatus(payload.action == "select_animal" and "Equipped." or "Unlocked!")
				return
			end
			pendingAnimalReveal = nil
			local reason = payload.reason
			local message = reason == "insufficient_funds" and "Not enough acorns for this animal."
				or reason == "already_owned" and "You already own this animal."
				or reason == "animal_not_owned" and "Equip this animal after unlocking it."
				or reason == "not_purchasable" and "This animal is unlocked by a challenge, not acorns."
				or reason == "profile_unavailable" and "Progress unavailable. Rejoin to try again."
				or "The animal could not be updated. Try again."
			collection.setStatus(message, true)
			return
		end
		local uiAction = UI_ACTION[payload.action]
		if not uiAction then return end
		if progressScreen then progressScreen.setBusy(uiAction, false) end
		if payload.action == "claim_daily" then
			lobby.setDailyBusy(false)
			if payload.success then
				lobby.setDailyDetail("Claimed!")
			elseif payload.reason == "already_claimed" then
				lobby.setStatus("Already claimed today. Come back tomorrow.")
			else
				lobby.setStatus("The daily reward could not be claimed. Try again.")
			end
		end
		if payload.success then
			local message = payload.action == "claim_daily" and "Daily reward saved."
				or payload.action == "claim_missions_ready" and "Mission rewards saved."
				or "Achievement rewards saved."
			if progressScreen then progressScreen.setStatus(message) end
			return
		end
		local message
		if payload.reason == "nothing_ready" then
			message = "Nothing is ready to claim yet."
		elseif payload.reason == "already_claimed" then
			message = "That reward was already claimed."
		elseif payload.reason == "profile_unavailable" then
			message = "Progress unavailable. Rejoin to try again."
		elseif payload.reason == "reward_apply_failed" then
			message = "The claim was accepted but rewards failed. Rejoin before retrying."
		else
			message = "The reward could not be claimed. Try again."
		end
		if progressScreen then progressScreen.setStatus(message, true) end
		if payload.action == "claim_daily" then lobby.setStatus(message) end
	end)

	-- A snapshot can arrive while init is still yielding; re-apply the current mirror once.
	applyProfile(ProfileController.get(), ProfileController.status(), ProfileController.reason())
end

function UIController.update() end

function UIController.getScreenGui(): ScreenGui?
	return screenGui
end

return UIController
