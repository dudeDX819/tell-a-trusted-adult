-- Tell a Trusted Adult - A DTYF Script by dudeDX
task.wait(3)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local RETURN_PLACE_ID = 123104944483519
local SPIN_COST = 500
local TOTAL_LOBBY_PADS = 6

local KILL_KEY = Enum.KeyCode.Delete
local NOCLIP_KEY = Enum.KeyCode.G
local CONFIG_FILE = "TellATrustedAdult_dudeDX.json"
local LOADER_FILE = "TellATrustedAdult_dudeDX_Loader.lua"

-- Platform Detection (Mobile vs PC — PC behavior remains 100% untouched)
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ============================================================================
-- PERSISTENT AUTO-RELOAD ACROSS TELEPORTS
-- ============================================================================
local function getQueueTeleportFn()
	local env = (getgenv and getgenv()) or _G
	return (syn and syn.queue_on_teleport)
		or (env and (env.queue_on_teleport or env.queueonteleport))
		or queue_on_teleport
		or (fluxus and fluxus.queue_on_teleport)
end

local function resolveCurrentScriptSource()
	local env = (getgenv and getgenv()) or _G
	if env and typeof(env.dudeDX_ScriptSource) == "string" and #env.dudeDX_ScriptSource > 500 then
		return env.dudeDX_ScriptSource
	end

	if debug and debug.getinfo then
		for lvl = 1, 5 do
			local ok, info = pcall(debug.getinfo, lvl, "S")
			if ok and info and typeof(info.source) == "string" then
				local raw = info.source
				if string.sub(raw, 1, 1) == "@" then
					local path = string.sub(raw, 2)
					if readfile and isfile and isfile(path) then
						local rOk, fileContent = pcall(readfile, path)
						if rOk and typeof(fileContent) == "string" and #fileContent > 500 then
							return fileContent
						end
					end
				elseif #raw > 500 then
					return raw
				end
			end
		end
	end

	if readfile and isfile and isfile(LOADER_FILE) then
		local rOk, fileContent = pcall(readfile, LOADER_FILE)
		if rOk and typeof(fileContent) == "string" and #fileContent > 500 then
			return fileContent
		end
	end

	return nil
end

local function saveLoaderToWorkspace(src)
	if typeof(src) ~= "string" or #src <= 500 then
		return false
	end
	local env = (getgenv and getgenv()) or _G
	if env then
		env.dudeDX_ScriptSource = src
	end
	if writefile then
		local ok = pcall(writefile, LOADER_FILE, src)
		return ok
	end
	return false
end

saveLoaderToWorkspace(resolveCurrentScriptSource())

if getgenv then
	getgenv().dudeDX_AutoReloadEnabled = true
end

local teleportQueued = false
local function scheduleTeleportReExecution(forceRequeue)
	local env = (getgenv and getgenv()) or _G
	if env and env.dudeDX_AutoReloadEnabled == false then
		return
	end
	if teleportQueued and not forceRequeue then
		return
	end

	local qFn = getQueueTeleportFn()
	if not qFn then
		return
	end

	local src = resolveCurrentScriptSource()
	if src then
		saveLoaderToWorkspace(src)
	end

	local payload = nil
	if readfile and isfile and isfile(LOADER_FILE) then
		payload = string.format(
			'task.spawn(function() if not game:IsLoaded() then game.Loaded:Wait() end local p = game:GetService("Players") while not p.LocalPlayer do task.wait(0.1) end task.wait(0.5) if isfile and readfile and isfile(%q) then loadstring(readfile(%q))() end end)',
			LOADER_FILE,
			LOADER_FILE
		)
	elseif src then
		payload = string.format(
			'task.spawn(function() if not game:IsLoaded() then game.Loaded:Wait() end local p = game:GetService("Players") while not p.LocalPlayer do task.wait(0.1) end task.wait(0.5) loadstring(%q)() end)',
			src
		)
	end

	if payload then
		local ok = pcall(qFn, payload)
		if ok then
			teleportQueued = true
		end
	end
end

scheduleTeleportReExecution(false)

local CLASS_OPTIONS = { "Janitor", "Electrician", "Night Guard", "Medium" }
local CLASS_REMOTE_ALIASES = {
	["Janitor"] = "janitor",
	["Electrician"] = "electrician",
	["Night Guard"] = "nightguard",
	["Medium"] = "medium",
}

-- Default Settings (First Execution)
local DEFAULT_CONFIG = {
	ToggleGuiKey = "RightControl",
	AutoSpin = false,
	ChosenClasses = { Medium = true },
	AutoStart = false,
	RemoveMicrotransactions = true, -- Locked ON
	AutoPlay = false,
	AutoRestart = false,
	EspMaster = false,
	ViewItems = false,
	ViewLuckyBlocks = false,
	ViewCats = false,
	ViewAnomalies = false,
	ViewPlayers = false,
	NoclipEnabled = false,
	Fullbright = false,
	InfiniteStamina = false,
}

local Config = {}
for k, v in pairs(DEFAULT_CONFIG) do
	if typeof(v) == "table" then
		local copy = {}
		for tk, tv in pairs(v) do
			copy[tk] = tv
		end
		Config[k] = copy
	else
		Config[k] = v
	end
end

local function resolveKeyCode(keyName)
	if typeof(keyName) == "string" and Enum.KeyCode[keyName] then
		return Enum.KeyCode[keyName]
	end
	return Enum.KeyCode.RightControl
end

local function sanitizeChosenClasses(raw)
	local cleaned = {}
	if typeof(raw) == "table" then
		for _, opt in ipairs(CLASS_OPTIONS) do
			if raw[opt] == true then
				cleaned[opt] = true
			end
		end
		for _, v in ipairs(raw) do
			if typeof(v) == "string" and table.find(CLASS_OPTIONS, v) then
				cleaned[v] = true
			end
		end
	elseif typeof(raw) == "string" and table.find(CLASS_OPTIONS, raw) then
		cleaned[raw] = true
	end
	return cleaned
end

local function hasAnyChosenClass()
	for _, opt in ipairs(CLASS_OPTIONS) do
		if Config.ChosenClasses[opt] == true then
			return true
		end
	end
	return false
end

local function formatChosenClassesSummary()
	local selected = {}
	for _, opt in ipairs(CLASS_OPTIONS) do
		if Config.ChosenClasses[opt] == true then
			table.insert(selected, opt)
		end
	end
	if #selected == 0 then
		return "None"
	elseif #selected <= 2 then
		return table.concat(selected, ", ")
	else
		return tostring(#selected) .. " selected"
	end
end

local function loadConfig()
	if isfile and readfile and isfile(CONFIG_FILE) then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(readfile(CONFIG_FILE))
		end)
		if ok and typeof(decoded) == "table" then
			for k, defaultVal in pairs(DEFAULT_CONFIG) do
				if k == "ChosenClasses" then
					if decoded.ChosenClasses ~= nil then
						Config.ChosenClasses = sanitizeChosenClasses(decoded.ChosenClasses)
					elseif decoded.ChosenClass ~= nil then
						Config.ChosenClasses = sanitizeChosenClasses(decoded.ChosenClass)
					end
				elseif decoded[k] ~= nil and typeof(decoded[k]) == typeof(defaultVal) then
					Config[k] = decoded[k]
				end
			end
		end
	end
	if not Enum.KeyCode[Config.ToggleGuiKey] or Config.ToggleGuiKey == "Delete" then
		Config.ToggleGuiKey = "RightControl"
	end
	Config.RemoveMicrotransactions = true
end

local function saveConfig()
	Config.RemoveMicrotransactions = true
	if writefile then
		pcall(function()
			writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
		end)
	end
end

loadConfig()

-- ============================================================================
-- ENVIRONMENT DETECTION (Folder-Based instead of PlaceId)
-- ============================================================================
local function hasMatchFolders()
	if workspace:FindFirstChild("Pickups")
		or workspace:FindFirstChild("Anomalies")
		or workspace:FindFirstChild("AnomalyVisuals")
		or workspace:FindFirstChild("LuckyBlocks")
		or workspace:FindFirstChild("Cats")
		or workspace:FindFirstChild("Lift")
		or workspace:FindFirstChild("EscapeHall") then
		return true
	end

	local map = workspace:FindFirstChild("Map")
	if map and (map:FindFirstChild("Lift")
		or map:FindFirstChild("Exit")
		or map:FindFirstChild("EscapeHall")
		or map:FindFirstChild("Pickups")) then
		return true
	end

	return false
end

local function detectIsLobby()
	if workspace:FindFirstChild("Lobby") then
		return true
	end
	if hasMatchFolders() then
		return false
	end

	local deadline = os.clock() + 1.5
	while os.clock() < deadline do
		if workspace:FindFirstChild("Lobby") then
			return true
		end
		if hasMatchFolders() then
			return false
		end
		task.wait(0.1)
	end

	return true
end

local isLobby = detectIsLobby()

-- ============================================================================
-- TIMING CONSTANTS (TUNED FAST AUTO PLAY)
-- ============================================================================
local LOBBY_PAD_PICK_DELAY = 0.85
local PRE_INTERACT_WAIT = 0.05     -- Replication settle after teleporting to item
local HOLD_E_SECONDS = 0.14        -- Fallback hold if fireproximityprompt isn't used
local POST_PICKUP_DELAY = 0.01     -- Delay after pickup confirmed before teleporting to lift
local DROP_SETTLE_DELAY = 0.15     -- Max frame-polled settle at back of lift floor before firing Drop
local POST_DROP_SETTLE = 0.015     -- Settle after drop confirmed before next item
local DROP_CONFIRM_TIMEOUT = 0.18  -- Max wait for server to register dropped item
local BETWEEN_ITEMS = 0.01         -- Loop breather between items
local NEAR_FLOOR_DISTANCE = 18     -- Radius around lift floor considered "collected"
local DOOR_MOVE_THRESHOLD = 0.5
local BACK_OF_LIFT_RATIO = 0.34    -- How far back from floor center toward rear wall
local DOWN_WALL_STANDOFF = 2.0     -- Studs pulled inward toward lift floor (clear of wall, well inside prompt range)
local CLEANUP_INTERVAL = 0.2

-- Runtime State
local state = "farm"
local running = true
local guiVisible = true
local bindingToggleKey = false
local handlingResults = false
local dropCounter = 0
local connections = {}
local mainThread
local voteHoldThread
local doorWatchThread
local escapeWatchThread
local cleanupThread
local autoSpinThread
local coinWatchThread
local playPadThread
local screenGui
local mainFrameRef
local modalUnlockerRef
local topCursorRef
local mobileOpenBtnRef
local mobileNoclipBtnRef
local savedGameMouseIcon = nil
local guardedDownPrompt = nil

-- Fun Tab State (Noclip, Fullbright & Infinite Stamina)
local noclipActive = false
local noclipStepConn = nil
local noclipAttachmentRef = nil
local noclipLinearVelRef = nil
local noclipAntiGravRef = nil
local NOCLIP_FLY_SPEED = 45

local fullbrightConn = nil
local savedLightingProps = nil
local savedAtmosphereStates = setmetatable({}, { __mode = "k" })

local infStaminaConn = nil
local savedStaminaDrain = nil

local playerCharacters = {}
local hookedEspFolders = setmetatable({}, { __mode = "k" })
local espObjects = {}

local function destroySafe(inst)
	if not inst or not inst.Parent then
		return
	end
	pcall(function()
		inst:Destroy()
	end)
end

local function removeESPFor(inst)
	local data = espObjects[inst]
	if not data then
		return
	end
	if data.conns then
		for _, c in ipairs(data.conns) do
			if c.Connected then
				c:Disconnect()
			end
		end
	end
	if data.chams then
		for _, cham in ipairs(data.chams) do
			destroySafe(cham)
		end
	end
	destroySafe(data.highlight)
	destroySafe(data.billboard)
	espObjects[inst] = nil
end

local function clearESPByCategory(category)
	for inst, data in pairs(espObjects) do
		if not category or data.category == category then
			removeESPFor(inst)
		end
	end
end

local function clearAllESP()
	clearESPByCategory(nil)
end

local function restoreFirstPersonMouse()
	if isLobby or isMobile then
		return
	end
	pcall(function()
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		if savedGameMouseIcon ~= nil then
			UserInputService.MouseIcon = savedGameMouseIcon
		end
	end)
end

local function forceRobloxCursorOnTop()
	if isLobby or isMobile then
		return
	end
	pcall(function()
		if savedGameMouseIcon == nil and UserInputService.MouseIcon ~= "" then
			savedGameMouseIcon = UserInputService.MouseIcon
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		UserInputService.MouseIcon = ""
	end)
	if topCursorRef then
		local pos = UserInputService:GetMouseLocation()
		topCursorRef.Position = UDim2.fromOffset(pos.X, pos.Y)
		topCursorRef.Visible = true
	end
end

local function setGuiVisible(visible)
	guiVisible = visible
	if mainFrameRef then
		mainFrameRef.Visible = visible
	end

	if isMobile then
		if mobileOpenBtnRef then
			mobileOpenBtnRef.Visible = not visible
		end
		return
	end

	if modalUnlockerRef then
		modalUnlockerRef.Visible = (not isLobby) and visible
	end
	if topCursorRef then
		topCursorRef.Visible = (not isLobby) and visible
	end

	if not isLobby then
		if visible then
			forceRobloxCursorOnTop()
		else
			restoreFirstPersonMouse()
		end
	end
end

-- Forward declarations for Fun Tab cleanup
local disableNoclipMode
local disableFullbright
local disableInfiniteStamina

local function cleanup(isReExecReplacement)
	if not running then
		return
	end
	running = false
	guiVisible = false
	state = "farm"

	if not isReExecReplacement and getgenv then
		getgenv().dudeDX_AutoReloadEnabled = false
	end

	if disableNoclipMode then
		pcall(disableNoclipMode)
	end
	if disableFullbright then
		pcall(disableFullbright)
	end
	if disableInfiniteStamina then
		pcall(disableInfiniteStamina)
	end

	for _, conn in ipairs(connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(connections)
	table.clear(playerCharacters)
	clearAllESP()

	local currThread = coroutine.running()
	if playPadThread and playPadThread ~= currThread then
		pcall(task.cancel, playPadThread)
	end
	playPadThread = nil

	if autoSpinThread and autoSpinThread ~= currThread then
		pcall(task.cancel, autoSpinThread)
	end
	autoSpinThread = nil

	if coinWatchThread and coinWatchThread ~= currThread then
		pcall(task.cancel, coinWatchThread)
	end
	coinWatchThread = nil

	if voteHoldThread and voteHoldThread ~= currThread then
		pcall(task.cancel, voteHoldThread)
	end
	voteHoldThread = nil

	if doorWatchThread and doorWatchThread ~= currThread then
		pcall(task.cancel, doorWatchThread)
	end
	doorWatchThread = nil

	if escapeWatchThread and escapeWatchThread ~= currThread then
		pcall(task.cancel, escapeWatchThread)
	end
	escapeWatchThread = nil

	if cleanupThread and cleanupThread ~= currThread then
		pcall(task.cancel, cleanupThread)
	end
	cleanupThread = nil

	if mainThread and mainThread ~= currThread then
		pcall(task.cancel, mainThread)
	end
	mainThread = nil

	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Q, false, game)

	if screenGui then
		destroySafe(screenGui)
		screenGui = nil
	end
	mainFrameRef = nil
	modalUnlockerRef = nil
	topCursorRef = nil
	mobileOpenBtnRef = nil
	mobileNoclipBtnRef = nil
	guardedDownPrompt = nil

	if not isLobby and not isMobile then
		restoreFirstPersonMouse()
	end

	if not isReExecReplacement then
		print("[dudeDX] Script wiped")
	end
end

if getgenv then
	if getgenv().KillPickups then
		pcall(getgenv().KillPickups, true)
	end
	getgenv().KillPickups = cleanup
end

table.insert(connections, player.OnTeleport:Connect(function()
	if running then
		scheduleTeleportReExecution(true)
	end
end))

-- ============================================================================
-- SHARED HELPERS
-- ============================================================================
local function getCharacter()
	return player.Character or player.CharacterAdded:Wait()
end

local function getHRP()
	local char = getCharacter()
	return char:WaitForChild("HumanoidRootPart", 5)
end

local function getWorldCFrame(inst)
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.CFrame
	end
	if inst:IsA("Model") then
		if inst.PrimaryPart then
			return inst.PrimaryPart.CFrame
		end
		local part = inst:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
	end
	return nil
end

local function getWorldPosition(inst)
	if not inst then
		return nil
	end
	if inst:IsA("Model") then
		return inst:GetBoundingBox().Position
	end
	local cf = getWorldCFrame(inst)
	return cf and cf.Position or nil
end

local function lookAt(targetPos)
	local hrp = getHRP()
	if not hrp or not targetPos then
		return
	end

	local from = hrp.Position
	local flatTarget = Vector3.new(targetPos.X, from.Y, targetPos.Z)
	if (flatTarget - from).Magnitude >= 0.05 then
		hrp.CFrame = CFrame.lookAt(from, flatTarget)
	end

	local cam = Workspace.CurrentCamera
	if cam then
		local camPos = cam.CFrame.Position
		if (targetPos - camPos).Magnitude >= 0.05 then
			cam.CFrame = CFrame.lookAt(camPos, targetPos)
		end
	end
end

local function teleportToPos(targetPos, lookTargetPos)
	local hrp = getHRP()
	if not hrp or not targetPos then
		return false
	end

	hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 2.6, 0))
	hrp.AssemblyLinearVelocity = Vector3.zero
	if lookTargetPos then
		RunService.Heartbeat:Wait()
		lookAt(lookTargetPos)
	end
	return true
end

local function teleportTo(target, shouldLookAt)
	local targetPos = getWorldPosition(target)
	if not targetPos then
		return false
	end
	return teleportToPos(targetPos, shouldLookAt ~= false and targetPos or nil)
end

local statusCallback = nil
local function setStatus(text)
	if statusCallback then
		statusCallback(text)
	end
end

-- ============================================================================
-- FUN TAB: INFINITE STAMINA (MATCH ONLY — HOOKS PlayerScripts.Movement)
-- ============================================================================
local function getMovementModuleAndConfig()
	local ps = player:FindFirstChild("PlayerScripts")
	local movementScript = ps and ps:FindFirstChild("Movement")
	local movementMod = nil
	if movementScript and movementScript:IsA("ModuleScript") then
		local ok, mod = pcall(require, movementScript)
		if ok and typeof(mod) == "table" then
			movementMod = mod
		end
	end

	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local configScript = sharedFolder and sharedFolder:FindFirstChild("Config")
	local sharedConfig = nil
	if configScript and configScript:IsA("ModuleScript") then
		local ok, cfg = pcall(require, configScript)
		if ok and typeof(cfg) == "table" then
			sharedConfig = cfg
		end
	end

	return movementMod, sharedConfig
end

local function pinMovementStaminaUpvalues(movementMod)
	local maxStam = 100
	if movementMod and typeof(movementMod.maxStamina) == "function" then
		local ok, val = pcall(movementMod.maxStamina)
		if ok and typeof(val) == "number" and val > 0 then
			maxStam = val
		end
	end

	local currentStam = nil
	if movementMod and typeof(movementMod.stamina) == "function" then
		local ok, val = pcall(movementMod.stamina)
		if ok and typeof(val) == "number" then
			currentStam = val
		end
	end

	if debug and debug.getupvalues and debug.setupvalue then
		if movementMod and typeof(movementMod.stamina) == "function" then
			local ok, ups = pcall(debug.getupvalues, movementMod.stamina)
			if ok and typeof(ups) == "table" then
				for idx, val in pairs(ups) do
					if typeof(val) == "number" then
						pcall(debug.setupvalue, movementMod.stamina, idx, maxStam)
					end
				end
			end
		end

		if getconnections then
			local okConns, hbConns = pcall(getconnections, RunService.Heartbeat)
			if okConns and typeof(hbConns) == "table" then
				for _, conn in ipairs(hbConns) do
					local fn = conn.Function
					if typeof(fn) == "function" then
						local infoOk, info = pcall(debug.getinfo, fn, "S")
						if infoOk and info and typeof(info.source) == "string" and string.find(info.source, "Movement", 1, true) then
							local upOk, ups = pcall(debug.getupvalues, fn)
							if upOk and typeof(ups) == "table" then
								for idx, val in pairs(ups) do
									if typeof(val) == "number" and val > 0 and val <= (maxStam + 1) then
										if currentStam == nil or math.abs(val - currentStam) < 0.5 or val < maxStam then
											pcall(debug.setupvalue, fn, idx, maxStam)
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
end

disableInfiniteStamina = function()
	if infStaminaConn and infStaminaConn.Connected then
		infStaminaConn:Disconnect()
		infStaminaConn = nil
	end

	if savedStaminaDrain ~= nil then
		local _, sharedConfig = getMovementModuleAndConfig()
		if sharedConfig and typeof(sharedConfig.Player) == "table" then
			pcall(function()
				sharedConfig.Player.StaminaDrain = savedStaminaDrain
			end)
		end
		savedStaminaDrain = nil
	end
end

local function enableInfiniteStamina()
	if isLobby or not running or not Config.InfiniteStamina then
		return
	end

	if infStaminaConn and infStaminaConn.Connected then
		infStaminaConn:Disconnect()
	end

	local movementMod, sharedConfig = getMovementModuleAndConfig()
	if sharedConfig and typeof(sharedConfig.Player) == "table" and typeof(sharedConfig.Player.StaminaDrain) == "number" then
		if savedStaminaDrain == nil then
			savedStaminaDrain = sharedConfig.Player.StaminaDrain
		end
		pcall(function()
			sharedConfig.Player.StaminaDrain = 0
		end)
	end

	pinMovementStaminaUpvalues(movementMod)

	infStaminaConn = RunService.Heartbeat:Connect(function()
		if not running or isLobby or not Config.InfiniteStamina then
			disableInfiniteStamina()
			return
		end

		if not movementMod then
			movementMod, sharedConfig = getMovementModuleAndConfig()
		end

		if sharedConfig and typeof(sharedConfig.Player) == "table" and sharedConfig.Player.StaminaDrain ~= 0 then
			if savedStaminaDrain == nil and typeof(sharedConfig.Player.StaminaDrain) == "number" then
				savedStaminaDrain = sharedConfig.Player.StaminaDrain
			end
			pcall(function()
				sharedConfig.Player.StaminaDrain = 0
			end)
		end

		pinMovementStaminaUpvalues(movementMod)
	end)
end

-- ============================================================================
-- FUN TAB: FULLBRIGHT (MATCH ONLY — REMOVES ALL SHADOWS & LEAVES MAP BRIGHT)
-- ============================================================================
local function applyFullbrightValues()
	Lighting.Brightness = 2.5
	Lighting.ClockTime = 14
	Lighting.FogEnd = 100000
	Lighting.FogStart = 0
	Lighting.GlobalShadows = false
	Lighting.OutdoorAmbient = Color3.fromRGB(200, 200, 200)
	Lighting.Ambient = Color3.fromRGB(185, 185, 185)
	Lighting.ExposureCompensation = 0.25

	for _, obj in ipairs(Lighting:GetDescendants()) do
		if obj:IsA("Atmosphere") then
			if savedAtmosphereStates[obj] == nil then
				savedAtmosphereStates[obj] = {
					Density = obj.Density,
					Offset = obj.Offset,
					Glare = obj.Glare,
					Haze = obj.Haze,
				}
			end
			obj.Density = 0
			obj.Haze = 0
			obj.Glare = 0
		elseif obj:IsA("ColorCorrectionEffect") or obj:IsA("DepthOfFieldEffect") or obj:IsA("SunRaysEffect") then
			if savedAtmosphereStates[obj] == nil then
				savedAtmosphereStates[obj] = { Enabled = obj.Enabled }
			end
			obj.Enabled = false
		end
	end
end

disableFullbright = function()
	if fullbrightConn and fullbrightConn.Connected then
		fullbrightConn:Disconnect()
		fullbrightConn = nil
	end

	if savedLightingProps then
		pcall(function()
			Lighting.Brightness = savedLightingProps.Brightness
			Lighting.ClockTime = savedLightingProps.ClockTime
			Lighting.FogEnd = savedLightingProps.FogEnd
			Lighting.FogStart = savedLightingProps.FogStart
			Lighting.GlobalShadows = savedLightingProps.GlobalShadows
			Lighting.OutdoorAmbient = savedLightingProps.OutdoorAmbient
			Lighting.Ambient = savedLightingProps.Ambient
			Lighting.ExposureCompensation = savedLightingProps.ExposureCompensation
		end)
		savedLightingProps = nil
	end

	for obj, orig in pairs(savedAtmosphereStates) do
		if obj and obj.Parent then
			pcall(function()
				for prop, val in pairs(orig) do
					obj[prop] = val
				end
			end)
		end
	end
	table.clear(savedAtmosphereStates)
end

local function enableFullbright()
	if isLobby or not running or not Config.Fullbright then
		return
	end

	if not savedLightingProps then
		savedLightingProps = {
			Brightness = Lighting.Brightness,
			ClockTime = Lighting.ClockTime,
			FogEnd = Lighting.FogEnd,
			FogStart = Lighting.FogStart,
			GlobalShadows = Lighting.GlobalShadows,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			Ambient = Lighting.Ambient,
			ExposureCompensation = Lighting.ExposureCompensation,
		}
	end

	applyFullbrightValues()

	if fullbrightConn and fullbrightConn.Connected then
		fullbrightConn:Disconnect()
	end

	fullbrightConn = Lighting.Changed:Connect(function()
		if running and not isLobby and Config.Fullbright then
			applyFullbrightValues()
		end
	end)
end

-- ============================================================================
-- FUN TAB: ZERO-GRAVITY NOCLIP (AVAILABLE IN LOBBY & MATCH — PC KEY G / MOBILE HUD)
-- ============================================================================
local function syncMobileNoclipButtonVisual()
	if not isMobile or not mobileNoclipBtnRef then
		return
	end
	mobileNoclipBtnRef.Visible = Config.NoclipEnabled
	mobileNoclipBtnRef.Text = noclipActive and "Noclip: ON" or "Noclip: OFF"
	mobileNoclipBtnRef.BackgroundColor3 = noclipActive
		and Color3.fromRGB(46, 160, 82)
		or Color3.fromRGB(45, 50, 64)
end

local function clearNoclipConstraints()
	destroySafe(noclipLinearVelRef)
	destroySafe(noclipAntiGravRef)
	destroySafe(noclipAttachmentRef)
	noclipLinearVelRef = nil
	noclipAntiGravRef = nil
	noclipAttachmentRef = nil
end

local function restoreNoclipCharacterState(char)
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")

	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			local name = part.Name
			if name == "HumanoidRootPart"
				or name == "Torso"
				or name == "UpperTorso"
				or name == "LowerTorso"
				or name == "Head" then
				part.CanCollide = true
			end
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end

	if hum then
		hum.PlatformStand = false
		hum.Sit = false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		task.defer(function()
			if hum and hum.Parent and not noclipActive then
				hum:ChangeState(Enum.HumanoidStateType.Running)
			end
		end)
	end

	if hrp then
		hrp.Anchored = false
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	end
end

local function ensureAntiGravityConstraints(hrp)
	if not hrp or not hrp.Parent then
		return
	end

	if not noclipAttachmentRef or noclipAttachmentRef.Parent ~= hrp then
		clearNoclipConstraints()

		local att = Instance.new("Attachment")
		att.Name = "dudeDX_NoclipAtt"
		att.Parent = hrp
		noclipAttachmentRef = att

		local vf = Instance.new("VectorForce")
		vf.Name = "dudeDX_AntiGrav"
		vf.Attachment0 = att
		vf.RelativeTo = Enum.ActuatorRelativeTo.World
		vf.ApplyAtCenterOfMass = true
		vf.Force = Vector3.new(0, hrp.AssemblyMass * Workspace.Gravity, 0)
		vf.Parent = hrp
		noclipAntiGravRef = vf

		local lv = Instance.new("LinearVelocity")
		lv.Name = "dudeDX_ZeroGravVel"
		lv.Attachment0 = att
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.MaxForce = math.huge
		lv.VectorVelocity = Vector3.zero
		lv.Parent = hrp
		noclipLinearVelRef = lv
	else
		if noclipAntiGravRef then
			noclipAntiGravRef.Force = Vector3.new(0, hrp.AssemblyMass * Workspace.Gravity, 0)
		end
	end
end

local function getNoclipMoveVector()
	local cam = Workspace.CurrentCamera
	if not cam then
		return Vector3.zero
	end

	local camCF = cam.CFrame
	local look = camCF.LookVector
	local right = camCF.RightVector
	local moveDir = Vector3.zero

	if isMobile then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			local humMove = hum.MoveDirection
			if humMove.Magnitude > 0.05 then
				local flatLook = Vector3.new(look.X, 0, look.Z)
				local flatRight = Vector3.new(right.X, 0, right.Z)
				if flatLook.Magnitude > 0.001 then
					flatLook = flatLook.Unit
				end
				if flatRight.Magnitude > 0.001 then
					flatRight = flatRight.Unit
				end
				local forwardAmt = humMove:Dot(flatLook)
				local rightAmt = humMove:Dot(flatRight)
				moveDir += (look * forwardAmt) + (right * rightAmt)
			end
			if hum.Jump then
				moveDir += Vector3.yAxis
			end
		end
	elseif not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
			moveDir += look
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then
			moveDir -= look
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then
			moveDir += right
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then
			moveDir -= right
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			moveDir += Vector3.yAxis
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
			moveDir -= Vector3.yAxis
		end
	end

	if moveDir.Magnitude > 0 then
		return moveDir.Unit * NOCLIP_FLY_SPEED
	end
	return Vector3.zero
end

disableNoclipMode = function()
	noclipActive = false
	syncMobileNoclipButtonVisual()
	if noclipStepConn and noclipStepConn.Connected then
		noclipStepConn:Disconnect()
		noclipStepConn = nil
	end
	clearNoclipConstraints()
	restoreNoclipCharacterState(player.Character)
end

local function enableNoclipMode()
	if not running or not Config.NoclipEnabled then
		return
	end
	if noclipActive then
		return
	end
	noclipActive = true
	syncMobileNoclipButtonVisual()

	if noclipStepConn and noclipStepConn.Connected then
		noclipStepConn:Disconnect()
	end

	noclipStepConn = RunService.Stepped:Connect(function()
		if not running or not Config.NoclipEnabled or not noclipActive then
			disableNoclipMode()
			return
		end

		local char = player.Character
		if not char then
			return
		end

		local hrp = char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")

		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
			end
		end

		if not hrp then
			return
		end

		if hum then
			hum.PlatformStand = true
			hum:ChangeState(Enum.HumanoidStateType.Physics)
		end

		ensureAntiGravityConstraints(hrp)

		local vel = getNoclipMoveVector()
		if noclipLinearVelRef then
			noclipLinearVelRef.VectorVelocity = vel
		end
		hrp.AssemblyLinearVelocity = vel
		hrp.AssemblyAngularVelocity = Vector3.zero
	end)
end

-- ============================================================================
-- LOBBY LOGIC
-- ============================================================================
local function getLobbyCoinsAmountObject()
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local lobbyHud = pg:FindFirstChild("LobbyHud")
	local screen = lobbyHud and lobbyHud:FindFirstChild("Screen")
	local scaled = screen and screen:FindFirstChild("Scaled")
	local coins = scaled and scaled:FindFirstChild("Coins")
	return coins and coins:FindFirstChild("Amount") or nil
end

local function parseCoinsText(rawText)
	local str = tostring(rawText or "")
	local numPart, suffix = string.match(str, "([%d%.]+)%s*([KkMm]?)")
	if not numPart then
		local digits = string.gsub(str, "[^%d]", "")
		return tonumber(digits)
	end
	if suffix == "K" or suffix == "k" then
		local val = tonumber(numPart)
		return val and math.floor(val * 1000) or nil
	elseif suffix == "M" or suffix == "m" then
		local val = tonumber(numPart)
		return val and math.floor(val * 1000000) or nil
	end
	local digits = string.gsub(str, "[^%d]", "")
	return tonumber(digits)
end

local function getLobbyCoinsAmount()
	local amount = getLobbyCoinsAmountObject()
	if not amount then
		return nil
	end

	if amount:IsA("TextLabel") or amount:IsA("TextBox") or amount:IsA("TextButton") then
		return parseCoinsText(amount.Text)
	elseif amount:IsA("ValueBase") then
		return tonumber(amount.Value)
	end

	return nil
end

local function matchAnyChosenClass(packedResult)
	if typeof(packedResult) ~= "table" then
		return nil
	end

	local chosenLowerMap = {}
	for _, opt in ipairs(CLASS_OPTIONS) do
		if Config.ChosenClasses[opt] == true then
			chosenLowerMap[string.lower(opt)] = opt
			local alias = CLASS_REMOTE_ALIASES[opt]
			if alias then
				chosenLowerMap[string.lower(alias)] = opt
			end
		end
	end

	for i = 1, (packedResult.n or #packedResult) do
		local val = packedResult[i]
		if typeof(val) == "string" then
			local matched = chosenLowerMap[string.lower(val)]
			if matched then
				return matched
			end
		elseif typeof(val) == "table" then
			for _, subVal in pairs(val) do
				if typeof(subVal) == "string" then
					local matched = chosenLowerMap[string.lower(subVal)]
					if matched then
						return matched
					end
				end
			end
		end
	end
	return nil
end

local function isOutOfCoinsResponse(packedResult)
	if typeof(packedResult) ~= "table" then
		return false
	end
	local n = packedResult.n or #packedResult
	if n == 0 then
		return true
	end
	for i = 1, n do
		local val = packedResult[i]
		if val == false then
			return true
		end
		if typeof(val) == "string" then
			local lower = string.lower(val)
			if string.find(lower, "coin", 1, true)
				or string.find(lower, "enough", 1, true)
				or string.find(lower, "insufficient", 1, true)
				or string.find(lower, "broke", 1, true)
				or string.find(lower, "afford", 1, true) then
				return true
			end
		end
	end
	return false
end

local syncAutoSpinVisual = nil

local function stopAutoSpin(reasonText)
	if Config.AutoSpin then
		Config.AutoSpin = false
		saveConfig()
	end
	if syncAutoSpinVisual then
		syncAutoSpinVisual(false)
	end
	if reasonText then
		setStatus(reasonText)
	end

	local currentThread = coroutine.running()
	local spinT = autoSpinThread
	autoSpinThread = nil
	if spinT and spinT ~= currentThread then
		pcall(task.cancel, spinT)
	end

	local watchT = coinWatchThread
	coinWatchThread = nil
	if watchT and watchT ~= currentThread then
		pcall(task.cancel, watchT)
	end
end

local function startAutoSpin()
	local currentThread = coroutine.running()
	if autoSpinThread and autoSpinThread ~= currentThread then
		pcall(task.cancel, autoSpinThread)
	end
	autoSpinThread = nil

	if coinWatchThread and coinWatchThread ~= currentThread then
		pcall(task.cancel, coinWatchThread)
	end
	coinWatchThread = nil

	if not hasAnyChosenClass() then
		stopAutoSpin("Select at least one class first!")
		return
	end

	local initialCoins = getLobbyCoinsAmount()
	if initialCoins ~= nil and initialCoins < SPIN_COST then
		stopAutoSpin("Not enough coins (< 500)")
		return
	end

	coinWatchThread = task.spawn(function()
		local hookedObj = nil
		local textConn = nil

		local function verifyCoinsNow()
			if not running or not Config.AutoSpin then
				return
			end
			local currentCoins = getLobbyCoinsAmount()
			if currentCoins ~= nil and currentCoins < SPIN_COST then
				stopAutoSpin("Stopped: Coins below 500")
			end
		end

		while running and Config.AutoSpin do
			local amountObj = getLobbyCoinsAmountObject()
			if amountObj and amountObj ~= hookedObj then
				if textConn and textConn.Connected then
					textConn:Disconnect()
				end
				hookedObj = amountObj
				if amountObj:IsA("TextLabel") or amountObj:IsA("TextBox") or amountObj:IsA("TextButton") then
					textConn = amountObj:GetPropertyChangedSignal("Text"):Connect(verifyCoinsNow)
					table.insert(connections, textConn)
				elseif amountObj:IsA("ValueBase") then
					textConn = amountObj.Changed:Connect(verifyCoinsNow)
					table.insert(connections, textConn)
				end
			end

			verifyCoinsNow()
			task.wait(0.1)
		end

		if textConn and textConn.Connected then
			textConn:Disconnect()
		end
	end)

	autoSpinThread = task.spawn(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:WaitForChild("Remotes", 5)
		local tutorialRemote = remotes and remotes:FindFirstChild("TutorialStep")
		local classRemote = remotes and remotes:FindFirstChild("Class")

		if not classRemote then
			stopAutoSpin("Error: Remotes.Class not found")
			return
		end

		if tutorialRemote and tutorialRemote:IsA("RemoteEvent") then
			pcall(function()
				tutorialRemote:FireServer("ClassesOpen")
			end)
			task.wait(0.15)
		end

		local spins = 0
		while running and Config.AutoSpin do
			if not hasAnyChosenClass() then
				stopAutoSpin("Select at least one class first!")
				return
			end

			local coins = getLobbyCoinsAmount()
			if coins ~= nil and coins < SPIN_COST then
				stopAutoSpin("Stopped: Coins below 500")
				return
			end

			spins += 1
			setStatus(string.format("Spinning #%d (%s)...", spins, formatChosenClassesSummary()))

			local spinOk, spinPacked = pcall(function()
				return table.pack(classRemote:InvokeServer("Spin"))
			end)

			if not running or not Config.AutoSpin then
				return
			end

			if not spinOk then
				stopAutoSpin("Spin failed (invoke error)")
				return
			end

			if isOutOfCoinsResponse(spinPacked) then
				stopAutoSpin("Stopped: Out of coins")
				return
			end

			local unlocked = matchAnyChosenClass(spinPacked)
			if unlocked then
				pcall(function()
					classRemote:InvokeServer("Choose", true)
				end)
				stopAutoSpin("Unlocked " .. unlocked .. "!")
				return
			end

			task.wait(0.15)
			if not running or not Config.AutoSpin then
				return
			end

			local postSpinCoins = getLobbyCoinsAmount()
			if postSpinCoins ~= nil and postSpinCoins < SPIN_COST then
				stopAutoSpin("Stopped: Coins below 500")
				return
			end

			local chooseOk, choosePacked = pcall(function()
				return table.pack(classRemote:InvokeServer("Choose", true))
			end)

			if not running or not Config.AutoSpin then
				return
			end

			if chooseOk then
				local chosenUnlocked = matchAnyChosenClass(choosePacked)
				if chosenUnlocked then
					stopAutoSpin("Unlocked " .. chosenUnlocked .. "!")
					return
				end
			end

			local postChooseCoins = getLobbyCoinsAmount()
			if postChooseCoins ~= nil and postChooseCoins < SPIN_COST then
				stopAutoSpin("Stopped: Coins below 500")
				return
			end

			task.wait(0.25)
		end
	end)
end

local function isPlayerOnPad(pad, ring)
	local checkPoints = {}
	local ringPos = ring and getWorldPosition(ring)
	if ringPos then
		table.insert(checkPoints, ringPos)
	end
	local padPos = getWorldPosition(pad)
	if padPos then
		table.insert(checkPoints, padPos)
	end

	local padRadius = 7.5
	if ring and ring:IsA("BasePart") then
		padRadius = math.max(padRadius, math.max(ring.Size.X, ring.Size.Z) * 0.65 + 2.5)
	elseif pad:IsA("Model") then
		local _, bboxSize = pad:GetBoundingBox()
		padRadius = math.max(padRadius, math.max(bboxSize.X, bboxSize.Z) * 0.55 + 2.0)
	end

	for _, otherPlr in ipairs(Players:GetPlayers()) do
		if otherPlr ~= player and otherPlr.Character then
			local otherHRP = otherPlr.Character:FindFirstChild("HumanoidRootPart")
			if otherHRP then
				local pPos = otherHRP.Position
				for _, pt in ipairs(checkPoints) do
					local flatDist = Vector2.new(pPos.X - pt.X, pPos.Z - pt.Z).Magnitude
					local yDiff = math.abs(pPos.Y - pt.Y)
					if flatDist <= padRadius and yDiff <= 12 then
						return true
					end
				end
			end
		end
	end

	return false
end

local function isPadAvailable(pad)
	local occupied = pad:GetAttribute("Occupied") or pad:GetAttribute("InUse") or pad:GetAttribute("Started")
	if occupied == true then
		return false
	end

	local countAttr = pad:GetAttribute("Players") or pad:GetAttribute("Count") or pad:GetAttribute("PlayerCount")
	if typeof(countAttr) == "number" and countAttr > 0 then
		return false
	end

	for _, child in ipairs(pad:GetChildren()) do
		if child:IsA("BoolValue") and (child.Name == "Occupied" or child.Name == "InUse" or child.Name == "Started") and child.Value then
			return false
		elseif child:IsA("IntValue") or child:IsA("NumberValue") then
			if (child.Name == "Players" or child.Name == "Count" or child.Name == "PlayerCount") and child.Value > 0 then
				return false
			end
		elseif child:IsA("ObjectValue") and child.Value ~= nil and child.Value ~= player then
			return false
		end
	end

	local ring = pad:FindFirstChild("Ring")
	if isPlayerOnPad(pad, ring) then
		return false
	end

	return true
end

local function stopLobbyPadPlay()
	local currentThread = coroutine.running()
	local t = playPadThread
	playPadThread = nil
	if t and t ~= currentThread then
		pcall(task.cancel, t)
	end
end

local function playLobbyPad()
	stopLobbyPadPlay()

	scheduleTeleportReExecution(true)

	playPadThread = task.spawn(function()
		local lobby = workspace:FindFirstChild("Lobby") or workspace:WaitForChild("Lobby", 8)
		local padsFolder = lobby and (lobby:FindFirstChild("Pads") or lobby:WaitForChild("Pads", 8))
		if not padsFolder then
			setStatus("Lobby.Pads not found!")
			return
		end

		local chosenPad = nil
		local chosenIndex = nil

		while running and not chosenPad do
			for i = 1, TOTAL_LOBBY_PADS do
				local pad = padsFolder:FindFirstChild("Pad" .. i)
				if pad and pad:FindFirstChild("Ring") and isPadAvailable(pad) then
					chosenPad = pad
					chosenIndex = i
					break
				end
			end

			if not chosenPad then
				setStatus("All 6 pads have players — waiting for empty pad...")
				task.wait(0.35)
			end
		end

		if not running or not chosenPad or not chosenIndex then
			return
		end

		local ring = chosenPad:FindFirstChild("Ring")
		if not teleportTo(ring, false) then
			setStatus("Failed to teleport to Pad" .. chosenIndex)
			return
		end

		setStatus("Joining Pad" .. chosenIndex .. "...")

		task.wait(LOBBY_PAD_PICK_DELAY * 0.5)
		if not running then
			return
		end

		if not isPadAvailable(chosenPad) then
			setStatus("Pad" .. chosenIndex .. " taken — finding another empty pad...")
			playLobbyPad()
			return
		end

		local hrp = getHRP()
		local ringPos = getWorldPosition(ring)
		if hrp and ringPos then
			hrp.CFrame = CFrame.new(ringPos + Vector3.new(0, 2.5, 0))
			hrp.AssemblyLinearVelocity = Vector3.zero
		end

		task.wait(LOBBY_PAD_PICK_DELAY * 0.5)
		if not running then
			return
		end

		if not isPadAvailable(chosenPad) then
			setStatus("Pad" .. chosenIndex .. " taken — finding another empty pad...")
			playLobbyPad()
			return
		end

		local remotes = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:WaitForChild("Remotes", 5)
		local padRemote = remotes and remotes:FindFirstChild("Pad")
		if padRemote and padRemote:IsA("RemoteEvent") then
			padRemote:FireServer("Pick", chosenIndex, 1)
			setStatus("Joined Pad" .. chosenIndex .. "!")
		else
			setStatus("Teleported to Pad" .. chosenIndex .. " (Remotes.Pad missing)")
		end
	end)
end

-- ============================================================================
-- PLAYER TRACKING & ENTITY HELPERS
-- ============================================================================
local function isAnyPlayerObject(inst)
	if not inst then
		return false
	end

	local cam = Workspace.CurrentCamera
	if cam and (inst == cam or inst:IsDescendantOf(cam)) then
		return true
	end

	local localChar = player.Character
	if localChar and (inst == localChar or inst:IsDescendantOf(localChar)) then
		return true
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and (inst == char or inst:IsDescendantOf(char)) then
			return true
		end
		if inst:IsA("Model") and (inst.Name == plr.Name or inst.Name == tostring(plr.UserId)) then
			return true
		end
	end

	local curr = inst
	while curr and curr ~= workspace do
		if curr:IsA("Model") then
			local owner = playerCharacters[curr]
			if owner and owner.Parent == Players then
				return true
			end
			local plr = Players:GetPlayerFromCharacter(curr)
			if plr and plr.Parent == Players then
				playerCharacters[curr] = plr
				return true
			end
		end
		curr = curr.Parent
	end

	return false
end

local function isUnknownHumanoidModel(model)
	if not model or not model:IsA("Model") or not model.Parent then
		return false
	end
	if isAnyPlayerObject(model) then
		return false
	end
	if model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildWhichIsA("Humanoid", true) then
		return true
	end
	return false
end

local function isInsideFolderNamed(inst, targetName)
	local curr = inst.Parent
	while curr and curr ~= workspace do
		if curr.Name == targetName then
			return true
		end
		curr = curr.Parent
	end
	return false
end

local MICROTRANSACTION_GUI_NAMES = {
	Shop = true,
	ShopButton = true,
	SkinMode = true,
}

local function initMicrotransactionRemoval()
	local pg = player:FindFirstChild("PlayerGui") or player:WaitForChild("PlayerGui", 10)
	if not pg then
		return
	end

	for _, inst in ipairs(pg:GetDescendants()) do
		if MICROTRANSACTION_GUI_NAMES[inst.Name] then
			destroySafe(inst)
		end
	end

	table.insert(connections, pg.DescendantAdded:Connect(function(inst)
		if running and not isLobby and MICROTRANSACTION_GUI_NAMES[inst.Name] then
			task.defer(destroySafe, inst)
		end
	end))
end

local function getLift()
	local map = workspace:FindFirstChild("Map")
	if map and map:FindFirstChild("Lift") then
		return map.Lift
	end
	return workspace:FindFirstChild("Lift")
end

local function getBack()
	local lift = getLift()
	return lift and (lift:FindFirstChild("Back") or lift:FindFirstChild("Back", true))
end

local function purgeLiftRacks()
	local lift = getLift()
	if not lift then
		return
	end
	for _, name in ipairs({ "FlameRack", "RevolverRack" }) do
		local rack = lift:FindFirstChild(name) or lift:FindFirstChild(name, true)
		if rack then
			destroySafe(rack)
		end
	end
end

local function getFloor()
	local lift = getLift()
	return lift and lift:FindFirstChild("Floor")
end

local function getDown()
	local lift = getLift()
	return lift and lift:FindFirstChild("Down")
end

local function syncDownQuotaPromptState(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Parent then
		return
	end
	if not Config.RemoveMicrotransactions then
		return
	end

	local rawText = tostring(prompt.ActionText or "")
	if string.find(string.upper(rawText), "FILL QUOTA", 1, true) then
		if prompt.Enabled then
			prompt.Enabled = false
		end
	elseif rawText == "Go down" then
		if not prompt.Enabled then
			prompt.Enabled = true
		end
	end
end

local function guardDownQuotaPrompt()
	if not running or isLobby or not Config.RemoveMicrotransactions then
		return
	end

	local down = getDown()
	local att = down and down:FindFirstChild("Attachment")
	local prompt = att and att:FindFirstChildWhichIsA("ProximityPrompt")
	if not prompt then
		return
	end

	syncDownQuotaPromptState(prompt)

	if guardedDownPrompt ~= prompt then
		guardedDownPrompt = prompt
		table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
			syncDownQuotaPromptState(prompt)
		end))
		table.insert(connections, prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
			local rawText = tostring(prompt.ActionText or "")
			if string.find(string.upper(rawText), "FILL QUOTA", 1, true) and prompt.Enabled then
				prompt.Enabled = false
			end
		end))
	end
end

local function getExit()
	local map = workspace:FindFirstChild("Map")
	if map and map:FindFirstChild("Exit") then
		return map.Exit
	end
	return workspace:FindFirstChild("Exit")
end

local function getLanding()
	local map = workspace:FindFirstChild("Map")
	local hall = (map and map:FindFirstChild("EscapeHall")) or workspace:FindFirstChild("EscapeHall")
	if hall then
		local landing = hall:FindFirstChild("Landing") or hall:FindFirstChild("Landing", true)
		if landing then
			return landing
		end
	end
	if map then
		local landing = map:FindFirstChild("Landing") or map:FindFirstChild("Landing", true)
		if landing then
			return landing
		end
	end
	return workspace:FindFirstChild("Landing", true)
end

-- Aims character horizontally toward Lift.Back and pitches camera straight downward
local function lookAtBackAndDown()
	local hrp = getHRP()
	if not hrp then
		return
	end

	local back = getBack()
	local backPos = back and getWorldPosition(back)
	local from = hrp.Position

	if backPos then
		local flatTarget = Vector3.new(backPos.X, from.Y, backPos.Z)
		if (flatTarget - from).Magnitude >= 0.05 then
			hrp.CFrame = CFrame.lookAt(from, flatTarget)
		end
	end

	local cam = Workspace.CurrentCamera
	if cam then
		local camPos = cam.CFrame.Position
		local lookDir = hrp.CFrame.LookVector
		local downTarget = camPos + Vector3.new(lookDir.X * 0.15, -1, lookDir.Z * 0.15)
		cam.CFrame = CFrame.lookAt(camPos, downTarget)
	end
end

local function getBackOfFloorPosition(floor)
	if not floor then
		return nil
	end

	local floorCF, floorSize
	if floor:IsA("BasePart") then
		floorCF = floor.CFrame
		floorSize = floor.Size
	elseif floor:IsA("Model") then
		floorCF, floorSize = floor:GetBoundingBox()
	else
		return getWorldPosition(floor)
	end

	local center = floorCF.Position
	local topY = center.Y + (floorSize.Y * 0.5)

	local backDir = -floorCF.LookVector
	local exitFolder = getExit()
	local exitPos = exitFolder and getWorldPosition(exitFolder)
	if exitPos then
		local awayFromExit = Vector3.new(center.X - exitPos.X, 0, center.Z - exitPos.Z)
		if awayFromExit.Magnitude > 0.1 then
			backDir = awayFromExit.Unit
		end
	end

	local sideDir = backDir:Cross(Vector3.yAxis)
	if sideDir.Magnitude > 0.001 then
		sideDir = sideDir.Unit
	else
		sideDir = floorCF.RightVector
	end

	local depthSpan = math.abs(floorCF.RightVector:Dot(backDir)) * floorSize.X
		+ math.abs(floorCF.LookVector:Dot(backDir)) * floorSize.Z
	local widthSpan = math.abs(floorCF.RightVector:Dot(sideDir)) * floorSize.X
		+ math.abs(floorCF.LookVector:Dot(sideDir)) * floorSize.Z

	local backOffset = math.max(2.0, depthSpan * BACK_OF_LIFT_RATIO)

	dropCounter += 1
	local lane = (dropCounter % 3) - 1
	local sideOffset = lane * math.min(2.2, widthSpan * 0.22)

	local dropPos = center + (backDir * backOffset) + (sideDir * sideOffset)
	return Vector3.new(dropPos.X, topY, dropPos.Z)
end

-- Pulls stand position inward onto the lift floor away from the wall-mounted Down button
local function getSafeDownStandPosition(down)
	local downPos = getWorldPosition(down)
	if not downPos then
		return nil, nil
	end

	local floor = getFloor()
	if not floor then
		return downPos, downPos
	end

	local floorCF, floorSize
	if floor:IsA("BasePart") then
		floorCF = floor.CFrame
		floorSize = floor.Size
	elseif floor:IsA("Model") then
		floorCF, floorSize = floor:GetBoundingBox()
	else
		local fPos = getWorldPosition(floor) or downPos
		local inward = Vector3.new(fPos.X - downPos.X, 0, fPos.Z - downPos.Z)
		local dir = inward.Magnitude > 0.05 and inward.Unit or Vector3.zero
		return downPos + dir * DOWN_WALL_STANDOFF, downPos
	end

	local floorCenter = floorCF.Position
	local floorTopY = floorCenter.Y + (floorSize.Y * 0.5)

	local inwardXZ = Vector3.new(floorCenter.X - downPos.X, 0, floorCenter.Z - downPos.Z)
	local distToCenter = inwardXZ.Magnitude
	local standPos
	if distToCenter > 0.05 then
		local pullback = math.min(DOWN_WALL_STANDOFF, distToCenter)
		standPos = Vector3.new(downPos.X, floorTopY, downPos.Z) + inwardXZ.Unit * pullback
	else
		standPos = Vector3.new(floorCenter.X, floorTopY, floorCenter.Z)
	end

	local localOffset = floorCF:PointToObjectSpace(standPos)
	local maxHalfX = math.max(0.5, (floorSize.X * 0.5) - 2.2)
	local maxHalfZ = math.max(0.5, (floorSize.Z * 0.5) - 2.2)
	local clampedLocal = Vector3.new(
		math.clamp(localOffset.X, -maxHalfX, maxHalfX),
		localOffset.Y,
		math.clamp(localOffset.Z, -maxHalfZ, maxHalfZ)
	)
	local safeWorld = floorCF:PointToWorldSpace(clampedLocal)
	return Vector3.new(safeWorld.X, floorTopY, safeWorld.Z), downPos
end

local function isNearFloor(item, floor)
	if not floor then
		return false
	end
	local itemPos = getWorldPosition(item)
	local floorPos = getWorldPosition(floor)
	if not itemPos or not floorPos then
		return false
	end
	return (itemPos - floorPos).Magnitude <= NEAR_FLOOR_DISTANCE
end

local function getItemValue(item)
	local v = item:GetAttribute("Value")
	if typeof(v) == "number" then
		return v
	end
	if typeof(v) == "string" then
		return tonumber(v) or 0
	end
	return 0
end

local function getSortedPickups(folder)
	local list = {}
	for _, item in ipairs(folder:GetChildren()) do
		if item:IsA("Model") or item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	table.sort(list, function(a, b)
		return getItemValue(a) > getItemValue(b)
	end)
	return list
end

-- ============================================================================
-- VISUALS / ESP SYSTEM
-- ============================================================================
local COLOR_ITEM_GREEN   = Color3.fromRGB(65, 235, 110)   -- Green
local COLOR_ITEM_GOLD    = Color3.fromRGB(255, 205, 45)    -- Gold
local COLOR_ITEM_MAGENTA = Color3.fromRGB(240, 65, 255)   -- Magenta
local COLOR_LUCKY_CYAN   = Color3.fromRGB(45, 225, 255)   -- Cyan
local COLOR_CAT_WHITE    = Color3.fromRGB(255, 255, 255)  -- White
local COLOR_ANOMALY_RED  = Color3.fromRGB(245, 55, 55)    -- Red
local COLOR_PLAYER_BLUE  = Color3.fromRGB(65, 145, 255)   -- Blue

local function getPickupRarityColor(item)
	local rarity = item:GetAttribute("Rarity")
	if typeof(rarity) == "string" then
		local lower = string.lower(rarity)
		if lower == "golden" then
			return COLOR_ITEM_GOLD
		elseif lower == "rainbow" then
			return COLOR_ITEM_MAGENTA
		end
	end
	return COLOR_ITEM_GREEN
end

local function findAdorneePart(inst)
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst:FindFirstChild("Head")
			or inst:FindFirstChild("HumanoidRootPart")
			or inst.PrimaryPart
			or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return inst:FindFirstChildWhichIsA("BasePart", true)
end

local function resolveRenderableAdornee(target)
	if not target or not target.Parent then
		return nil
	end
	if target:IsA("Model") or target:IsA("BasePart") then
		if target:IsA("Model") and not target:FindFirstChildWhichIsA("BasePart", true) then
			return nil
		end
		return target
	end
	local subModel = target:FindFirstChildWhichIsA("Model", true)
	if subModel and subModel:FindFirstChildWhichIsA("BasePart", true) then
		return subModel
	end
	return target:FindFirstChildWhichIsA("BasePart", true)
end

local function buildBodyChams(rootTarget, color)
	local chams = {}
	local parts = {}

	local function shouldIncludePart(part)
		if not part:IsA("BasePart") then
			return false
		end
		local lowerName = string.lower(part.Name)
		-- Skip invisible hitboxes, root parts, and sensor/bounding parts
		if lowerName == "humanoidrootpart" or lowerName == "hitbox" or lowerName == "root" or part.Transparency >= 0.95 then
			return false
		end
		return true
	end

	if shouldIncludePart(rootTarget) then
		table.insert(parts, rootTarget)
	end
	for _, desc in ipairs(rootTarget:GetDescendants()) do
		if shouldIncludePart(desc) then
			table.insert(parts, desc)
		end
	end

	for _, part in ipairs(parts) do
		local box = Instance.new("BoxHandleAdornment")
		box.Name = "dudeDX_CatCham"
		box.Adornee = part
		box.AlwaysOnTop = true
		box.ZIndex = 10
		box.Size = part.Size
		box.Color3 = color
		box.Transparency = 0.55
		box.Parent = screenGui or part
		table.insert(chams, box)
	end
	return chams
end

local function createGenericESP(target, category, color, labelText, hasValue, forceWallChams)
	if not running or isLobby or not Config.EspMaster then
		return
	end
	if not target or not target.Parent then
		return
	end

	local adorneeObj = resolveRenderableAdornee(target)
	if not adorneeObj then
		return
	end

	local existing = espObjects[target]
	if existing then
		if existing.category ~= category then
			removeESPFor(target)
		else
			if existing.highlight then
				existing.highlight.Adornee = adorneeObj
				existing.highlight.FillColor = color
				existing.highlight.OutlineColor = color
			end
			if existing.textLabel then
				existing.textLabel.Text = labelText
				existing.textLabel.TextColor3 = color
			end
			return
		end
	end

	local adorneePart = findAdorneePart(adorneeObj)
	if not adorneePart then
		return
	end

	local hl = Instance.new("Highlight")
	hl.Name = "dudeDX_ESP_" .. category
	hl.Adornee = adorneeObj
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = color
	hl.FillTransparency = 0.5
	hl.OutlineColor = color
	hl.OutlineTransparency = 0
	hl.Enabled = true
	hl.Parent = screenGui or adorneeObj

	local bb = Instance.new("BillboardGui")
	bb.Name = "dudeDX_Tag_" .. category
	bb.Adornee = adorneePart
	bb.Size = UDim2.new(0, 160, 0, hasValue and 36 or 22)
	bb.StudsOffset = Vector3.new(0, 2.3, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 600
	bb.Parent = screenGui or adorneePart

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.new(1, 0, 1, 0)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.GothamBold
	txt.TextSize = 12
	txt.TextColor3 = color
	txt.TextStrokeTransparency = 0.25
	txt.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	txt.Text = labelText
	txt.Parent = bb

	local data = {
		category = category,
		highlight = hl,
		billboard = bb,
		textLabel = txt,
		chams = forceWallChams and buildBodyChams(adorneeObj, color) or nil,
		conns = {},
	}

	if hasValue then
		local function refreshItemTag()
			if not target or not target.Parent or not espObjects[target] then
				return
			end
			local c = getPickupRarityColor(target)
			hl.FillColor = c
			hl.OutlineColor = c
			txt.TextColor3 = c
			txt.Text = string.format("%s\n$%s", target.Name, tostring(getItemValue(target)))
		end

		table.insert(data.conns, target:GetAttributeChangedSignal("Rarity"):Connect(refreshItemTag))
		table.insert(data.conns, target:GetAttributeChangedSignal("Value"):Connect(refreshItemTag))
	end

	table.insert(data.conns, target.AncestryChanged:Connect(function(_, parent)
		if not parent then
			removeESPFor(target)
		end
	end))

	espObjects[target] = data
end

local function attachItemESP(item)
	if not Config.EspMaster or not Config.ViewItems then
		return
	end
	local col = getPickupRarityColor(item)
	local text = string.format("%s\n$%s", item.Name, tostring(getItemValue(item)))
	createGenericESP(item, "Items", col, text, true)
end

local function attachLuckyBlockESP(block)
	if not Config.EspMaster or not Config.ViewLuckyBlocks then
		return
	end
	createGenericESP(block, "LuckyBlocks", COLOR_LUCKY_CYAN, block.Name, false)
end

local function getCatBodyAdornee(catEntry)
	if not catEntry or not catEntry.Parent then
		return nil
	end

	local refCat = ReplicatedStorage:FindFirstChild("Cat")
	if refCat then
		if refCat:IsA("Model") and refCat.PrimaryPart then
			local matchingPrimary = catEntry:FindFirstChild(refCat.PrimaryPart.Name, true)
			if matchingPrimary and matchingPrimary:IsA("BasePart") then
				if matchingPrimary.Parent and matchingPrimary.Parent:IsA("Model") and matchingPrimary.Parent ~= workspace then
					return matchingPrimary.Parent
				end
				return matchingPrimary
			end
		end
		for _, desc in ipairs(refCat:GetDescendants()) do
			if desc:IsA("MeshPart") or desc:IsA("BasePart") then
				local match = catEntry:FindFirstChild(desc.Name, true)
				if match and match:IsA("BasePart") then
					if match.Parent and match.Parent:IsA("Model") and match.Parent ~= workspace then
						return match.Parent
					end
					return match
				end
			end
		end
	end

	if catEntry:IsA("Model") and catEntry:FindFirstChildWhichIsA("BasePart", true) then
		return catEntry
	end
	if catEntry:IsA("BasePart") then
		return catEntry
	end
	local subModel = catEntry:FindFirstChildWhichIsA("Model", true)
	if subModel and subModel:FindFirstChildWhichIsA("BasePart", true) then
		return subModel
	end
	return catEntry:FindFirstChildWhichIsA("BasePart", true)
end

local function attachCatESP(cat)
	if not Config.EspMaster or not Config.ViewCats then
		return
	end
	if not cat or not cat.Parent then
		return
	end

	local bodyTarget = getCatBodyAdornee(cat)
	if not bodyTarget then
		task.spawn(function()
			for _ = 1, 15 do
				task.wait(0.1)
				if not running or isLobby or not Config.EspMaster or not Config.ViewCats or not cat.Parent then
					return
				end
				local retryBody = getCatBodyAdornee(cat)
				if retryBody then
					createGenericESP(retryBody, "Cats", COLOR_CAT_WHITE, cat.Name, false, true)
					return
				end
			end
		end)
		return
	end

	createGenericESP(bodyTarget, "Cats", COLOR_CAT_WHITE, cat.Name, false, true)
end

local function attachAnomalyVisualESP(entry)
	if not Config.EspMaster or not Config.ViewAnomalies then
		return
	end
	if not entry or not entry.Parent then
		return
	end
	if isAnyPlayerObject(entry) then
		return
	end
	if string.lower(entry.Name) == "lead" or isInsideFolderNamed(entry, "Lead") then
		return
	end

	local function resolveAnomalyBodyAndName(target)
		if target:IsA("Model") then
			local innerModel = target:FindFirstChildWhichIsA("Model")
			if innerModel and innerModel:FindFirstChildWhichIsA("BasePart", true) then
				return innerModel, innerModel.Name
			end
			if target:FindFirstChildWhichIsA("BasePart", true) then
				return target, target.Name
			end
			return nil, target.Name
		elseif target:IsA("Folder") or target:IsA("Configuration") then
			local innerModel = target:FindFirstChildWhichIsA("Model", true)
			if innerModel and innerModel:FindFirstChildWhichIsA("BasePart", true) then
				return innerModel, innerModel.Name
			end
			local innerPart = target:FindFirstChildWhichIsA("BasePart", true)
			if innerPart then
				return innerPart, innerPart.Name
			end
			return nil, target.Name
		elseif target:IsA("BasePart") then
			return target, target.Name
		end
		return nil, target.Name
	end

	local bodyModel, displayName = resolveAnomalyBodyAndName(entry)
	if bodyModel then
		createGenericESP(bodyModel, "Anomalies", COLOR_ANOMALY_RED, displayName, false)
	else
		task.spawn(function()
			for _ = 1, 15 do
				task.wait(0.1)
				if not running or isLobby or not Config.EspMaster or not Config.ViewAnomalies or not entry.Parent then
					return
				end
				local retryBody, retryName = resolveAnomalyBodyAndName(entry)
				if retryBody then
					createGenericESP(retryBody, "Anomalies", COLOR_ANOMALY_RED, retryName, false)
					return
				end
			end
		end)
	end
end

local function attachPlayerESP(plr, char)
	if not Config.EspMaster or not Config.ViewPlayers then
		return
	end
	if not plr or plr == player or not char then
		return
	end
	createGenericESP(char, "Players", COLOR_PLAYER_BLUE, plr.DisplayName or plr.Name, false)
end

local function hookEspFolder(folder, attachFn)
	if not folder or hookedEspFolders[folder] then
		return
	end
	hookedEspFolders[folder] = true

	table.insert(connections, folder.ChildAdded:Connect(function(child)
		if running and not isLobby and Config.EspMaster then
			task.defer(attachFn, child)
		end
	end))
end

-- Forward declaration to prevent nil-call / shadowing warnings in hookBackroomsMapAndMonster
local refreshESP

local function isBackroomsTheme()
	local map = workspace:FindFirstChild("Map")
	if not map then
		return false
	end
	local theme = map:GetAttribute("Theme")
	return typeof(theme) == "string" and string.lower(theme) == "backrooms"
end

local function scanBackroomsMonster()
	if not running or isLobby or not Config.EspMaster or not Config.ViewAnomalies then
		return
	end
	if not isBackroomsTheme() then
		return
	end

	local monster = workspace:FindFirstChild("Monster")
	if not monster then
		return
	end

	-- Clean up any old per-part ESP tags accidentally attached to children of Monster
	for inst, data in pairs(espObjects) do
		if inst ~= monster and inst:IsDescendantOf(monster) and data.category == "Anomalies" then
			removeESPFor(inst)
		end
	end

	-- BoxHandleAdornment chams exclusively for the Backrooms monster, single core "Monster" tag
	createGenericESP(monster, "Anomalies", COLOR_ANOMALY_RED, monster.Name, false, true)
end

local function hookBackroomsMapAndMonster()
	local map = workspace:FindFirstChild("Map")
	if map and not hookedEspFolders[map] then
		hookedEspFolders[map] = true
		table.insert(connections, map:GetAttributeChangedSignal("Theme"):Connect(function()
			if not running or isLobby then
				return
			end
			if isBackroomsTheme() then
				scanBackroomsMonster()
			else
				refreshESP()
			end
		end))
	end

	local monster = workspace:FindFirstChild("Monster")
	if monster and not hookedEspFolders[monster] then
		hookedEspFolders[monster] = true
		table.insert(connections, monster.DescendantAdded:Connect(function(desc)
			if running and not isLobby and Config.EspMaster and Config.ViewAnomalies and isBackroomsTheme() then
				if desc:IsA("BasePart") or desc:IsA("Model") then
					task.defer(function()
						removeESPFor(monster)
						scanBackroomsMonster()
					end)
				end
			end
		end))
	end
end

local function isIgnoredAnomalySubModel(inst)
	if not inst or not inst.Parent then
		return true
	end
	local lowerName = string.lower(inst.Name)
	if lowerName == "skin" or lowerName == "lead" then
		return true
	end
	if isInsideFolderNamed(inst, "Lead") then
		return true
	end
	if isInsideFolderNamed(inst, "Monster") and not isBackroomsTheme() then
		return true
	end
	local curr = inst.Parent
	while curr and curr ~= workspace do
		if espObjects[curr] and espObjects[curr].category == "Anomalies" then
			return true
		end
		curr = curr.Parent
	end
	return false
end

refreshESP = function()
	if isLobby or not Config.EspMaster then
		clearAllESP()
		return
	end

	if Config.ViewItems then
		local pickupsFolder = workspace:FindFirstChild("Pickups")
		if pickupsFolder then
			hookEspFolder(pickupsFolder, attachItemESP)
			for _, item in ipairs(pickupsFolder:GetChildren()) do
				attachItemESP(item)
			end
		end
	else
		clearESPByCategory("Items")
	end

	if Config.ViewLuckyBlocks then
		local luckyFolder = workspace:FindFirstChild("LuckyBlocks")
		if luckyFolder then
			hookEspFolder(luckyFolder, attachLuckyBlockESP)
			for _, block in ipairs(luckyFolder:GetChildren()) do
				attachLuckyBlockESP(block)
			end
		end
	else
		clearESPByCategory("LuckyBlocks")
	end

	if Config.ViewCats then
		local catsFolder = workspace:FindFirstChild("Cats")
		if catsFolder then
			hookEspFolder(catsFolder, attachCatESP)
			for _, cat in ipairs(catsFolder:GetChildren()) do
				attachCatESP(cat)
			end
		end
	else
		clearESPByCategory("Cats")
	end

	if Config.ViewAnomalies then
		hookBackroomsMapAndMonster()
		scanBackroomsMonster()

		local anomalyVisualsFolder = workspace:FindFirstChild("AnomalyVisuals")
		if anomalyVisualsFolder then
			hookEspFolder(anomalyVisualsFolder, attachAnomalyVisualESP)
			for _, child in ipairs(anomalyVisualsFolder:GetChildren()) do
				attachAnomalyVisualESP(child)
			end
		end

		for _, inst in ipairs(workspace:GetDescendants()) do
			if inst.Name == "AnomalyVisuals" and inst:IsA("Folder") then
				hookEspFolder(inst, attachAnomalyVisualESP)
				for _, child in ipairs(inst:GetChildren()) do
					attachAnomalyVisualESP(child)
				end
			elseif not isInsideFolderNamed(inst, "AnomalyVisuals") and not isInsideFolderNamed(inst, "Anomalies") and not isIgnoredAnomalySubModel(inst) then
				if inst.Name == "Monster" and (inst:IsA("Model") or inst:IsA("BasePart")) then
					createGenericESP(inst, "Anomalies", COLOR_ANOMALY_RED, inst.Name, false, isBackroomsTheme())
				elseif isUnknownHumanoidModel(inst) then
					createGenericESP(inst, "Anomalies", COLOR_ANOMALY_RED, inst.Name, false)
				end
			end
		end
	else
		clearESPByCategory("Anomalies")
	end

	if Config.ViewPlayers then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= player and plr.Character then
				attachPlayerESP(plr, plr.Character)
			end
		end
	else
		clearESPByCategory("Players")
	end
end

local function registerPlayer(plr)
	if plr.Character then
		playerCharacters[plr.Character] = plr
		removeESPFor(plr.Character)
		if not isLobby and Config.EspMaster and Config.ViewPlayers and plr ~= player then
			task.defer(attachPlayerESP, plr, plr.Character)
		end
	end
	table.insert(connections, plr.CharacterAdded:Connect(function(char)
		playerCharacters[char] = plr
		removeESPFor(char)
		if not isLobby and Config.EspMaster and Config.ViewPlayers and plr ~= player then
			task.wait(0.1)
			if running and char.Parent then
				attachPlayerESP(plr, char)
			end
		end
	end))
	table.insert(connections, plr.CharacterRemoving:Connect(function(char)
		playerCharacters[char] = nil
		removeESPFor(char)
	end))
end

local function initPlayerTracking()
	for _, plr in ipairs(Players:GetPlayers()) do
		registerPlayer(plr)
	end
	table.insert(connections, Players.PlayerAdded:Connect(registerPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(function(plr)
		for char, owner in pairs(playerCharacters) do
			if owner == plr then
				playerCharacters[char] = nil
				removeESPFor(char)
			end
		end
	end))
end

-- ============================================================================
-- AUTO PLAY (FAST BACK-OF-LIFT DROP + QUOTA GUARD + VOTE + ESCAPE + RESULTS)
-- ============================================================================
local function triggerReturnToLobby()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local lobbyRemoteNames = {
			"ReturnToLobby",
			"BackToLobby",
			"Lobby",
			"Leave",
			"Exit",
			"Quit",
			"MainMenu",
			"Menu",
		}
		for _, rName in ipairs(lobbyRemoteNames) do
			local rem = remotes:FindFirstChild(rName)
			if rem then
				if rem:IsA("RemoteEvent") then
					pcall(function()
						rem:FireServer()
					end)
				elseif rem:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							rem:InvokeServer()
						end)
					end)
				end
			end
		end

		for _, child in ipairs(remotes:GetChildren()) do
			local lower = string.lower(child.Name)
			if string.find(lower, "lobby", 1, true)
				or string.find(lower, "leave", 1, true)
				or string.find(lower, "return", 1, true) then
				if child:IsA("RemoteEvent") then
					pcall(function()
						child:FireServer()
					end)
				elseif child:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							child:InvokeServer()
						end)
					end)
				end
			end
		end
	end

	local pg = player:FindFirstChild("PlayerGui")
	if pg then
		for _, desc in ipairs(pg:GetDescendants()) do
			if desc:IsA("TextButton") or desc:IsA("ImageButton") then
				local lowerName = string.lower(desc.Name)
				local lowerText = desc:IsA("TextButton") and string.lower(desc.Text or "") or ""
				if string.find(lowerName, "lobby", 1, true)
					or string.find(lowerName, "return", 1, true)
					or string.find(lowerName, "leave", 1, true)
					or string.find(lowerText, "lobby", 1, true)
					or string.find(lowerText, "return", 1, true)
					or string.find(lowerText, "leave", 1, true) then
					if firesignal then
						pcall(firesignal, desc.MouseButton1Click)
						pcall(firesignal, desc.Activated)
					end
				end
			end
		end
	end

	pcall(function()
		TeleportService:Teleport(RETURN_PLACE_ID, player)
	end)
end

local function handleResultsEventFired()
	if not running or isLobby or not Config.AutoPlay or handlingResults then
		return
	end
	handlingResults = true

	scheduleTeleportReExecution(true)

	task.spawn(function()
		if Config.AutoRestart then
			setStatus("Results fired → firing PlayAgain...")
			task.wait(0.2)
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local playAgain = remotes and remotes:FindFirstChild("PlayAgain")
			if playAgain and playAgain:IsA("RemoteEvent") then
				pcall(function()
					playAgain:FireServer()
				end)
				setStatus("Fired PlayAgain!")
			else
				setStatus("Remotes.PlayAgain not found!")
			end
			task.wait(2.0)
			handlingResults = false
		else
			setStatus("Results fired → returning to lobby...")
			task.wait(0.2)
			triggerReturnToLobby()
			task.wait(1.0)
			if running and not isLobby and not Config.AutoRestart then
				triggerReturnToLobby()
			end
			task.wait(2.5)
			handlingResults = false
		end
	end)
end

local function findProximityPrompt(inst)
	return inst:FindFirstChildWhichIsA("ProximityPrompt", true)
end

local function isHoldingAnyItem()
	local char = player.Character
	if char then
		if char:FindFirstChildWhichIsA("Tool") then
			return true
		end
		for _, child in ipairs(char:GetChildren()) do
			if child:GetAttribute("Value") ~= nil or child:GetAttribute("Rarity") ~= nil then
				return true
			end
		end
	end
	local bp = player:FindFirstChild("Backpack")
	if bp and bp:FindFirstChildWhichIsA("Tool") then
		return true
	end
	return false
end

local function isItemPickedUp(item, pickupsFolder)
	if not item or not item.Parent then
		return true
	end
	if pickupsFolder and not item:IsDescendantOf(pickupsFolder) then
		return true
	end
	local char = player.Character
	if char and item:IsDescendantOf(char) then
		return true
	end
	return false
end

local function tryPickup(item, pickupsFolder)
	task.wait(PRE_INTERACT_WAIT)

	for attempt = 1, 2 do
		if not running or state ~= "farm" or not Config.AutoPlay or isItemPickedUp(item, pickupsFolder) then
			return true
		end

		local prompt = findProximityPrompt(item)
		local focusPos = (prompt and prompt.Parent and getWorldPosition(prompt.Parent)) or getWorldPosition(item)

		local hrp = getHRP()
		if hrp and focusPos then
			if (hrp.Position - focusPos).Magnitude > 6 then
				hrp.CFrame = CFrame.new(focusPos + Vector3.new(0, 2.5, 0))
				hrp.AssemblyLinearVelocity = Vector3.zero
				RunService.Heartbeat:Wait()
			end
			lookAt(focusPos)
		end

		if prompt and fireproximityprompt then
			local waitStart = os.clock()
			while not prompt.Enabled and (os.clock() - waitStart) < 0.25 do
				RunService.Heartbeat:Wait()
			end

			local hold = prompt.HoldDuration or 0
			fireproximityprompt(prompt)
			if hold > 0 then
				task.wait(hold + 0.02)
			else
				RunService.Heartbeat:Wait()
			end
		else
			VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
			task.wait(HOLD_E_SECONDS)
			VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
		end

		local confirmDeadline = os.clock() + 0.14
		while os.clock() < confirmDeadline do
			if isItemPickedUp(item, pickupsFolder) then
				return true
			end
			RunService.Heartbeat:Wait()
		end

		if attempt == 1 then
			task.wait(0.03)
		end
	end

	return isItemPickedUp(item, pickupsFolder)
end

local cachedDropRemote
local function getDropRemote()
	if cachedDropRemote and cachedDropRemote.Parent then
		return cachedDropRemote
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local drop = remotes and remotes:FindFirstChild("Drop")
	if drop and drop:IsA("RemoteEvent") then
		cachedDropRemote = drop
		return drop
	end
	return nil
end

local function fireDropOnce()
	local drop = getDropRemote()
	if drop then
		drop:FireServer()
		return
	end
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Q, false, game)
	RunService.Heartbeat:Wait()
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Q, false, game)
end

local function isItemDroppedOnLift(item, pickupsFolder, floor, beforeCount)
	if not isHoldingAnyItem() then
		if not item or not item.Parent then
			return true
		end
		if pickupsFolder and item:IsDescendantOf(pickupsFolder) then
			if not floor or isNearFloor(item, floor) then
				return true
			end
		end
		if pickupsFolder and #pickupsFolder:GetChildren() > beforeCount then
			return true
		end
		local char = player.Character
		if char and not item:IsDescendantOf(char) and not item:IsDescendantOf(player.Backpack) then
			return true
		end
	end
	return false
end

-- Frame-polled settle so Quota met interrupts immediately on the exact frame
local function waitSettleOrVoteBreak(duration)
	local deadline = os.clock() + duration
	while running and Config.AutoPlay and os.clock() < deadline do
		if state == "vote" and not isHoldingAnyItem() then
			return false
		end
		RunService.Heartbeat:Wait()
	end
	return running and Config.AutoPlay
end

local function dropAtBackOfLift(item, pickupsFolder, floor)
	local beforeCount = pickupsFolder and #pickupsFolder:GetChildren() or 0
	local backPos = getBackOfFloorPosition(floor)

	if backPos then
		teleportToPos(backPos, nil)
		RunService.Heartbeat:Wait()
		lookAtBackAndDown()
	end

	if not waitSettleOrVoteBreak(DROP_SETTLE_DELAY) then
		return
	end

	if state == "vote" and not isHoldingAnyItem() then
		return
	end

	if backPos then
		local hrp = getHRP()
		if hrp then
			hrp.CFrame = CFrame.new(backPos + Vector3.new(0, 2.55, 0))
			hrp.AssemblyLinearVelocity = Vector3.zero
			RunService.Heartbeat:Wait()
			lookAtBackAndDown()
		end
	end

	fireDropOnce()

	local start = os.clock()
	local retried = false
	while running and Config.AutoPlay and (os.clock() - start) < DROP_CONFIRM_TIMEOUT do
		if state == "vote" and not isHoldingAnyItem() then
			return
		end
		if isItemDroppedOnLift(item, pickupsFolder, floor, beforeCount) then
			if state ~= "vote" then
				task.wait(POST_DROP_SETTLE)
			end
			return
		end
		if not retried and (os.clock() - start) >= 0.08 then
			retried = true
			lookAtBackAndDown()
			fireDropOnce()
		end
		RunService.Heartbeat:Wait()
	end

	if state ~= "vote" then
		task.wait(POST_DROP_SETTLE)
	end
end

local function flushHeldItemBeforeVote()
	if not running or not Config.AutoPlay or not isHoldingAnyItem() then
		return
	end

	local floor = getFloor()
	local backPos = getBackOfFloorPosition(floor)
	if backPos then
		teleportToPos(backPos, nil)
		RunService.Heartbeat:Wait()
		lookAtBackAndDown()

		local settleEnd = os.clock() + DROP_SETTLE_DELAY
		while running and Config.AutoPlay and os.clock() < settleEnd do
			if not isHoldingAnyItem() then
				return
			end
			RunService.Heartbeat:Wait()
		end
		if not running or not Config.AutoPlay or not isHoldingAnyItem() then
			return
		end
		local hrp = getHRP()
		if hrp then
			hrp.CFrame = CFrame.new(backPos + Vector3.new(0, 2.55, 0))
			hrp.AssemblyLinearVelocity = Vector3.zero
			RunService.Heartbeat:Wait()
			lookAtBackAndDown()
		end
	end

	fireDropOnce()

	local deadline = os.clock() + 0.14
	while running and Config.AutoPlay and os.clock() < deadline do
		if not isHoldingAnyItem() then
			return
		end
		RunService.Heartbeat:Wait()
	end

	if isHoldingAnyItem() then
		lookAtBackAndDown()
		fireDropOnce()
		RunService.Heartbeat:Wait()
	end
end

local function processPickup(item, pickupsFolder)
	if not running or state ~= "farm" or not Config.AutoPlay or not item or not item.Parent then
		return
	end

	if not teleportTo(item, true) then
		return
	end
	if not running or state ~= "farm" or not Config.AutoPlay then
		return
	end

	if not tryPickup(item, pickupsFolder) then
		return
	end

	if POST_PICKUP_DELAY > 0 then
		task.wait(POST_PICKUP_DELAY)
	end
	if not running or not Config.AutoPlay then
		return
	end

	dropAtBackOfLift(item, pickupsFolder, getFloor())
end

local function stopVoteHold()
	local currentThread = coroutine.running()
	local t = voteHoldThread
	voteHoldThread = nil
	if t and t ~= currentThread then
		pcall(task.cancel, t)
	end
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
end

local function startVoteHold()
	stopVoteHold()
	if not Config.AutoPlay then
		return
	end

	voteHoldThread = task.spawn(function()
		flushHeldItemBeforeVote()

		if not running or state ~= "vote" or not Config.AutoPlay then
			return
		end

		local down = getDown()
		if not down then
			return
		end

		local standPos, downPos = getSafeDownStandPosition(down)
		if standPos and downPos then
			teleportToPos(standPos, downPos)
		else
			teleportTo(down, true)
		end

		-- Immediate press right after replication settle so we don't wait for the loop check
		RunService.Heartbeat:Wait()
		if running and state == "vote" and Config.AutoPlay then
			local initPrompt = findProximityPrompt(down)
			if initPrompt and initPrompt.Enabled then
				if fireproximityprompt then
					fireproximityprompt(initPrompt)
				else
					VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
				end
			end
		end

		while running and state == "vote" and Config.AutoPlay do
			down = getDown()
			if not down then
				break
			end

			local safeStand, curDownPos = getSafeDownStandPosition(down)
			local hrp = getHRP()
			if hrp and safeStand and curDownPos then
				local flatDist = Vector2.new(hrp.Position.X - safeStand.X, hrp.Position.Z - safeStand.Z).Magnitude
				if flatDist > 3.5 or (hrp.Position - curDownPos).Magnitude > 8 then
					teleportToPos(safeStand, curDownPos)
					RunService.Heartbeat:Wait()
				else
					lookAt(curDownPos)
				end
			end

			local prompt = findProximityPrompt(down)
			if prompt and fireproximityprompt then
				if not prompt.Enabled then
					RunService.Heartbeat:Wait()
				else
					local hold = math.max(prompt.HoldDuration or 0, 0.25)
					fireproximityprompt(prompt)
					task.wait(hold + 0.02)
				end
			else
				VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
				task.wait(0.25)
			end
		end

		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	end)
end

local function stopDoorWatch()
	local currentThread = coroutine.running()
	local t = doorWatchThread
	doorWatchThread = nil
	if t and t ~= currentThread then
		pcall(task.cancel, t)
	end
end

local function startDoorWatch()
	stopDoorWatch()

	doorWatchThread = task.spawn(function()
		local exitFolder = getExit()
		if not exitFolder then
			state = "farm"
			return
		end

		local doorL = exitFolder:FindFirstChild("DoorL")
		local doorR = exitFolder:FindFirstChild("DoorR")
		if not doorL and not doorR then
			state = "farm"
			return
		end

		local baseL = doorL and doorL.Position
		local baseR = doorR and doorR.Position

		while running and state == "waitDoors" do
			local moved = false

			if doorL and doorL.Parent and baseL then
				if (doorL.Position - baseL).Magnitude >= DOOR_MOVE_THRESHOLD then
					moved = true
				end
			end
			if doorR and doorR.Parent and baseR then
				if (doorR.Position - baseR).Magnitude >= DOOR_MOVE_THRESHOLD then
					moved = true
				end
			end

			if moved then
				state = "farm"
				break
			end

			task.wait(0.05)
		end
	end)
end

local function stopEscapeWatch()
	local currentThread = coroutine.running()
	local t = escapeWatchThread
	escapeWatchThread = nil
	if t and t ~= currentThread then
		pcall(task.cancel, t)
	end
end

local function startEscapeWatch()
	stopEscapeWatch()
	stopDoorWatch()
	stopVoteHold()
	if not Config.AutoPlay then
		return
	end

	escapeWatchThread = task.spawn(function()
		local deadline = os.clock() + 10
		while running and state == "escape" and Config.AutoPlay and os.clock() < deadline do
			local landing = getLanding()
			if landing then
				task.wait(0.15)
				if not running or state ~= "escape" or not Config.AutoPlay then
					return
				end
				teleportTo(landing, true)
				task.wait(0.1)
				if running and state == "escape" and Config.AutoPlay and landing.Parent then
					teleportTo(landing, true)
				end
				return
			end
			task.wait(0.05)
		end
	end)
end

local function runCleanupPass()
	purgeLiftRacks()
	guardDownQuotaPrompt()

	for char, owner in pairs(playerCharacters) do
		if not char.Parent or not owner or owner.Parent ~= Players then
			playerCharacters[char] = nil
		end
	end
end

local function initInGameSystems()
	initPlayerTracking()
	initMicrotransactionRemoval()
	purgeLiftRacks()
	guardDownQuotaPrompt()

	table.insert(connections, workspace.DescendantAdded:Connect(function(inst)
		if not running then
			return
		end

		if inst.Parent == workspace and (inst.Name == "Map" or inst.Name == "Monster") then
			task.defer(function()
				hookBackroomsMapAndMonster()
				if inst.Name == "Monster" and isBackroomsTheme() then
					scanBackroomsMonster()
				end
			end)
		end

		if inst.Name == "FlameRack" or inst.Name == "RevolverRack" then
			local lift = getLift()
			if lift and inst:IsDescendantOf(lift) then
				task.defer(destroySafe, inst)
				return
			end
		end

		if Config.EspMaster then
			if Config.ViewLuckyBlocks and inst.Name == "LuckyBlocks" then
				hookEspFolder(inst, attachLuckyBlockESP)
			elseif Config.ViewCats and inst.Name == "Cats" then
				hookEspFolder(inst, attachCatESP)
			elseif Config.ViewItems and inst.Name == "Pickups" then
				hookEspFolder(inst, attachItemESP)
			elseif Config.ViewAnomalies then
				if inst.Name == "AnomalyVisuals" and inst:IsA("Folder") then
					hookEspFolder(inst, attachAnomalyVisualESP)
					for _, child in ipairs(inst:GetChildren()) do
						task.defer(attachAnomalyVisualESP, child)
					end
				elseif isInsideFolderNamed(inst, "AnomalyVisuals") and inst.Parent and inst.Parent.Name == "AnomalyVisuals" then
					task.defer(attachAnomalyVisualESP, inst)
				elseif not isInsideFolderNamed(inst, "AnomalyVisuals") and not isInsideFolderNamed(inst, "Anomalies") and not isIgnoredAnomalySubModel(inst) then
					if inst.Name == "Monster" and (inst:IsA("Model") or inst:IsA("BasePart")) then
						task.defer(createGenericESP, inst, "Anomalies", COLOR_ANOMALY_RED, inst.Name, false, isBackroomsTheme())
					elseif inst:IsA("Humanoid") and inst.Parent and inst.Parent:IsA("Model") then
						task.defer(function()
							if running and not isLobby and Config.EspMaster and Config.ViewAnomalies and not isIgnoredAnomalySubModel(inst.Parent) and isUnknownHumanoidModel(inst.Parent) then
								createGenericESP(inst.Parent, "Anomalies", COLOR_ANOMALY_RED, inst.Parent.Name, false)
							end
						end)
					elseif isUnknownHumanoidModel(inst) then
						task.defer(createGenericESP, inst, "Anomalies", COLOR_ANOMALY_RED, inst.Name, false)
					end
				end
			end
		end
	end))

	cleanupThread = task.spawn(function()
		while running do
			runCleanupPass()
			task.wait(CLEANUP_INTERVAL)
		end
	end)

	local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if remotes then
		local resultsRemote = remotes:FindFirstChild("Results") or remotes:WaitForChild("Results", 10)
		if resultsRemote and resultsRemote:IsA("RemoteEvent") then
			table.insert(connections, resultsRemote.OnClientEvent:Connect(function()
				handleResultsEventFired()
			end))
		end

		local toast = remotes:FindFirstChild("Toast") or remotes:WaitForChild("Toast", 10)
		if toast and toast:IsA("RemoteEvent") then
			table.insert(connections, toast.OnClientEvent:Connect(function(message)
				if typeof(message) ~= "string" then
					if typeof(message) == "table" then
						message = message.message or message.text or message.msg or message[1]
					end
					if typeof(message) ~= "string" then
						return
					end
				end

				if string.find(message, "The way out", 1, true) or string.find(message, "Up the stairs", 1, true) then
					state = "escape"
					startEscapeWatch()
				elseif string.find(message, "Quota met", 1, true) then
					state = "vote"
					stopDoorWatch()
					startVoteHold()
				elseif string.find(message, "Not enough in the lift, it stays.", 1, true) or message == "Bad" then
					-- Fail-safe: items bounced out of the lift, go grab the next most valuable item
					stopVoteHold()
					state = "farm"
					setStatus("Not enough in lift — grabbing another item!")
				elseif string.find(message, "Vote passed", 1, true) then
					state = "waitSold"
					stopVoteHold()
				elseif string.find(message, "Sold", 1, true) and string.find(message, "coins to everyone", 1, true) then
					state = "waitDoors"
					stopVoteHold()
					startDoorWatch()
				end
			end))
		end
	end

	refreshESP()

	if Config.Fullbright then
		enableFullbright()
	end

	if Config.InfiniteStamina then
		enableInfiniteStamina()
	end

	mainThread = task.spawn(function()
		local pickupsFolder = workspace:WaitForChild("Pickups", 10)
		if not pickupsFolder then
			return
		end

		hookEspFolder(pickupsFolder, attachItemESP)
		refreshESP()

		while running do
			if state == "farm" and Config.AutoPlay then
				local floor = getFloor()
				local children = getSortedPickups(pickupsFolder)

				if #children == 0 then
					task.wait(0.15)
				else
					for _, item in ipairs(children) do
						if not running or state ~= "farm" or not Config.AutoPlay then
							break
						end
						if item.Parent and not isNearFloor(item, floor) then
							processPickup(item, pickupsFolder)
							task.wait(BETWEEN_ITEMS)
						end
					end
				end
				task.wait(0.05)
			else
				task.wait(0.1)
			end
		end
	end)
end

-- ============================================================================
-- GUI BUILDER (PC UNTOUCHED + EXCLUSIVE MOBILE COMPATIBILITY)
-- ============================================================================
local function makeDraggable(dragHandle, targetFrame)
	local dragging, dragStart, startPos, dragInputObj
	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or (isMobile and input.UserInputType == Enum.UserInputType.Touch) then
			dragging = true
			dragInputObj = input
			dragStart = input.Position
			startPos = targetFrame.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or (isMobile and input == dragInputObj and input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or (isMobile and input == dragInputObj) then
			dragging = false
			dragInputObj = nil
		end
	end)
end

local function createGUI()
	local parentGui = (gethui and gethui()) or CoreGui or player:WaitForChild("PlayerGui")
	local existing = parentGui:FindFirstChild("TellATrustedAdult_dudeDX")
	if existing then
		destroySafe(existing)
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TellATrustedAdult_dudeDX"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 2147483647
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = parentGui

	-- PC-only mouse unlockers & custom top cursor (completely omitted on Mobile)
	if not isMobile then
		local modalUnlocker = Instance.new("TextButton")
		modalUnlocker.Name = "MouseUnlocker"
		modalUnlocker.Size = UDim2.new(0, 0, 0, 0)
		modalUnlocker.BackgroundTransparency = 1
		modalUnlocker.Text = ""
		modalUnlocker.Modal = true
		modalUnlocker.Visible = (not isLobby) and guiVisible
		modalUnlocker.Parent = screenGui
		modalUnlockerRef = modalUnlocker

		local topCursor = Instance.new("ImageLabel")
		topCursor.Name = "ForceRobloxCursor"
		topCursor.Size = UDim2.fromOffset(20, 20)
		topCursor.BackgroundTransparency = 1
		topCursor.Image = "rbxasset://textures/Cursors/KeyboardMouse/ArrowFarCursor.png"
		topCursor.ZIndex = 999999
		topCursor.Active = false
		topCursor.Visible = (not isLobby) and guiVisible
		topCursor.Parent = screenGui
		topCursorRef = topCursor
	else
		local openBtn = Instance.new("TextButton")
		openBtn.Name = "MobileOpenGuiButton"
		openBtn.Size = UDim2.new(0, 108, 0, 34)
		openBtn.Position = UDim2.new(0, 16, 0.5, -17)
		openBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 42)
		openBtn.Font = Enum.Font.GothamBold
		openBtn.Text = "Open GUI"
		openBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
		openBtn.TextSize = 12
		openBtn.ZIndex = 500
		openBtn.Visible = not guiVisible
		openBtn.Parent = screenGui
		Instance.new("UICorner", openBtn).CornerRadius = UDim.new(0, 8)

		local openStroke = Instance.new("UIStroke")
		openStroke.Color = Color3.fromRGB(62, 110, 195)
		openStroke.Thickness = 1.5
		openStroke.Parent = openBtn

		makeDraggable(openBtn, openBtn)
		openBtn.MouseButton1Click:Connect(function()
			setGuiVisible(true)
		end)
		mobileOpenBtnRef = openBtn

		local noclipHudBtn = Instance.new("TextButton")
		noclipHudBtn.Name = "MobileNoclipHudButton"
		noclipHudBtn.Size = UDim2.new(0, 116, 0, 36)
		noclipHudBtn.Position = UDim2.new(1, -134, 0.42, 0)
		noclipHudBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 64)
		noclipHudBtn.Font = Enum.Font.GothamBold
		noclipHudBtn.Text = "Noclip: OFF"
		noclipHudBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		noclipHudBtn.TextSize = 12
		noclipHudBtn.ZIndex = 500
		noclipHudBtn.Visible = Config.NoclipEnabled
		noclipHudBtn.Parent = screenGui
		Instance.new("UICorner", noclipHudBtn).CornerRadius = UDim.new(0, 8)

		local noclipStroke = Instance.new("UIStroke")
		noclipStroke.Color = Color3.fromRGB(80, 90, 115)
		noclipStroke.Thickness = 1.5
		noclipStroke.Parent = noclipHudBtn

		makeDraggable(noclipHudBtn, noclipHudBtn)
		noclipHudBtn.MouseButton1Click:Connect(function()
			if not Config.NoclipEnabled then
				return
			end
			if noclipActive then
				disableNoclipMode()
				setStatus("Noclip: OFF")
			else
				enableNoclipMode()
				setStatus("Noclip: ON")
			end
		end)
		mobileNoclipBtnRef = noclipHudBtn
	end

	local guiW = isMobile and 360 or 400
	local guiH = isMobile and 280 or 320

	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(0, guiW, 0, guiH)
	mainFrame.Position = UDim2.new(0.5, -math.floor(guiW * 0.5), 0.5, -math.floor(guiH * 0.5))
	mainFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	mainFrame.BorderSizePixel = 0
	mainFrame.Visible = guiVisible
	mainFrame.Parent = screenGui
	mainFrameRef = mainFrame

	local mainCorner = Instance.new("UICorner")
	mainCorner.CornerRadius = UDim.new(0, 8)
	mainCorner.Parent = mainFrame

	local mainStroke = Instance.new("UIStroke")
	mainStroke.Color = Color3.fromRGB(52, 56, 70)
	mainStroke.Thickness = 1
	mainStroke.Parent = mainFrame

	-- Top Title Bar
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, 34)
	topBar.BackgroundColor3 = Color3.fromRGB(30, 33, 42)
	topBar.BorderSizePixel = 0
	topBar.Parent = mainFrame

	local topCorner = Instance.new("UICorner")
	topCorner.CornerRadius = UDim.new(0, 8)
	topCorner.Parent = topBar

	local topFix = Instance.new("Frame")
	topFix.Size = UDim2.new(1, 0, 0, 8)
	topFix.Position = UDim2.new(0, 0, 1, -8)
	topFix.BackgroundColor3 = Color3.fromRGB(30, 33, 42)
	topFix.BorderSizePixel = 0
	topFix.Parent = topBar

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -70, 1, 0)
	titleLabel.Position = UDim2.new(0, 12, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.Text = "Tell a Trusted Adult - Script by dudeDX"
	titleLabel.TextColor3 = Color3.fromRGB(235, 238, 245)
	titleLabel.TextSize = isMobile and 11 or 13
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = topBar

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 24, 0, 24)
	minBtn.Position = UDim2.new(1, -56, 0.5, -12)
	minBtn.BackgroundColor3 = Color3.fromRGB(45, 49, 62)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.Text = "-"
	minBtn.TextColor3 = Color3.fromRGB(220, 225, 235)
	minBtn.TextSize = 14
	minBtn.Parent = topBar
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 24, 0, 24)
	closeBtn.Position = UDim2.new(1, -28, 0.5, -12)
	closeBtn.BackgroundColor3 = Color3.fromRGB(175, 52, 52)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 12
	closeBtn.Parent = topBar
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 5)

	closeBtn.MouseButton1Click:Connect(function()
		cleanup(false)
	end)

	makeDraggable(topBar, mainFrame)

	-- Body Container
	local bodyFrame = Instance.new("Frame")
	bodyFrame.Name = "Body"
	bodyFrame.Size = UDim2.new(1, 0, 1, -34)
	bodyFrame.Position = UDim2.new(0, 0, 0, 34)
	bodyFrame.BackgroundTransparency = 1
	bodyFrame.Parent = mainFrame

	local minimized = false
	minBtn.MouseButton1Click:Connect(function()
		if isMobile then
			setGuiVisible(false)
		else
			minimized = not minimized
			bodyFrame.Visible = not minimized
			mainFrame.Size = minimized and UDim2.new(0, guiW, 0, 34) or UDim2.new(0, guiW, 0, guiH)
			minBtn.Text = minimized and "+" or "-"
		end
	end)

	-- Tab Bar
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Size = UDim2.new(1, -20, 0, 30)
	tabBar.Position = UDim2.new(0, 10, 0, 8)
	tabBar.BackgroundColor3 = Color3.fromRGB(28, 31, 39)
	tabBar.BorderSizePixel = 0
	tabBar.Parent = bodyFrame
	Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 6)

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Parent = tabBar

	local tabPad = Instance.new("UIPadding")
	tabPad.PaddingLeft = UDim.new(0, 6)
	tabPad.Parent = tabBar

	local contentArea = Instance.new("Frame")
	contentArea.Name = "ContentArea"
	contentArea.Size = UDim2.new(1, -20, 1, -72)
	contentArea.Position = UDim2.new(0, 10, 0, 44)
	contentArea.BackgroundTransparency = 1
	contentArea.Parent = bodyFrame

	-- Status Footer
	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -24, 0, 20)
	statusLabel.Position = UDim2.new(0, 12, 1, -24)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.Text = isLobby and "Status: Ready (Lobby)" or "Status: Ready (Match)"
	statusLabel.TextColor3 = Color3.fromRGB(150, 158, 175)
	statusLabel.TextSize = 11
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = bodyFrame

	statusCallback = function(txt)
		if statusLabel and statusLabel.Parent then
			statusLabel.Text = "Status: " .. tostring(txt)
		end
	end

	local tabs = {}
	local function addTab(tabName)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0, isMobile and 80 or 88, 0, 22)
		btn.BackgroundColor3 = Color3.fromRGB(45, 50, 64)
		btn.Font = Enum.Font.GothamSemibold
		btn.Text = tabName
		btn.TextColor3 = Color3.fromRGB(230, 235, 245)
		btn.TextSize = 12
		btn.Parent = tabBar
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)

		local page = Instance.new("ScrollingFrame")
		page.Name = tabName .. "Page"
		page.Size = UDim2.new(1, 0, 1, 0)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 3
		page.CanvasSize = UDim2.new(0, 0, 0, 0)
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.Visible = false
		page.Parent = contentArea

		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 7)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = page

		local function selectTab()
			for _, t in ipairs(tabs) do
				t.page.Visible = (t.page == page)
				t.btn.BackgroundColor3 = (t.page == page)
					and Color3.fromRGB(62, 110, 195)
					or Color3.fromRGB(38, 42, 54)
			end
		end

		btn.MouseButton1Click:Connect(selectTab)
		table.insert(tabs, { btn = btn, page = page, select = selectTab })
		if #tabs == 1 then
			selectTab()
		end
		return page
	end

	local function addToggle(parentPage, labelText, configKey, onChanged, locked)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 36)
		row.BackgroundColor3 = Color3.fromRGB(30, 33, 42)
		row.BorderSizePixel = 0
		row.Parent = parentPage
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -80, 1, 0)
		lbl.Position = UDim2.new(0, 12, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamSemibold
		lbl.Text = labelText
		lbl.TextColor3 = Color3.fromRGB(228, 232, 240)
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local toggleBtn = Instance.new("TextButton")
		toggleBtn.Size = UDim2.new(0, 56, 0, 24)
		toggleBtn.Position = UDim2.new(1, -66, 0.5, -12)
		toggleBtn.Font = Enum.Font.GothamBold
		toggleBtn.TextSize = 11
		toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		toggleBtn.Parent = row
		Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 5)

		local function updateVisual(val)
			toggleBtn.Text = val and "ON" or "OFF"
			if locked then
				toggleBtn.BackgroundColor3 = Color3.fromRGB(36, 122, 66)
			else
				toggleBtn.BackgroundColor3 = val
					and Color3.fromRGB(46, 160, 82)
					or Color3.fromRGB(70, 75, 90)
			end
		end

		updateVisual(Config[configKey])

		if not locked then
			toggleBtn.MouseButton1Click:Connect(function()
				Config[configKey] = not Config[configKey]
				saveConfig()
				updateVisual(Config[configKey])
				if onChanged then
					onChanged(Config[configKey])
				end
			end)
		end

		return updateVisual
	end

	local function addKeybindRow(parentPage, labelText, configKey)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 36)
		row.BackgroundColor3 = Color3.fromRGB(30, 33, 42)
		row.BorderSizePixel = 0
		row.Parent = parentPage
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -135, 1, 0)
		lbl.Position = UDim2.new(0, 12, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamSemibold
		lbl.Text = labelText
		lbl.TextColor3 = Color3.fromRGB(228, 232, 240)
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local bindBtn = Instance.new("TextButton")
		bindBtn.Size = UDim2.new(0, 112, 0, 24)
		bindBtn.Position = UDim2.new(1, -122, 0.5, -12)
		bindBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 64)
		bindBtn.Font = Enum.Font.GothamBold
		bindBtn.Text = tostring(Config[configKey])
		bindBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
		bindBtn.TextSize = 11
		bindBtn.Parent = row
		Instance.new("UICorner", bindBtn).CornerRadius = UDim.new(0, 5)

		bindBtn.MouseButton1Click:Connect(function()
			if bindingToggleKey then
				return
			end
			bindingToggleKey = true
			bindBtn.Text = "[Press a key...]"
			bindBtn.BackgroundColor3 = Color3.fromRGB(62, 110, 195)

			local captureConn
			captureConn = UserInputService.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Keyboard then
					local kc = input.KeyCode
					if kc ~= Enum.KeyCode.Unknown and kc ~= KILL_KEY and kc ~= NOCLIP_KEY then
						Config[configKey] = kc.Name
						saveConfig()
						bindBtn.Text = kc.Name
						setStatus("GUI toggle key set to " .. kc.Name)
					else
						bindBtn.Text = tostring(Config[configKey])
						if kc == KILL_KEY then
							setStatus("Delete is reserved for wiping the script")
						elseif kc == NOCLIP_KEY then
							setStatus("G is reserved for Noclip toggle")
						end
					end
					bindBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 64)
					if captureConn and captureConn.Connected then
						captureConn:Disconnect()
					end
					task.defer(function()
						bindingToggleKey = false
					end)
				end
			end)
			table.insert(connections, captureConn)
		end)
	end

	local function addNoteLabel(parentPage, noteText)
		local note = Instance.new("TextLabel")
		note.Size = UDim2.new(1, -8, 0, 16)
		note.BackgroundTransparency = 1
		note.Font = Enum.Font.GothamMedium
		note.Text = "  " .. noteText
		note.TextColor3 = Color3.fromRGB(235, 190, 95)
		note.TextSize = 11
		note.TextXAlignment = Enum.TextXAlignment.Left
		note.Parent = parentPage
		return note
	end

	local function addMultiSelectDropdown(parentPage, labelText, options, configKey)
		local container = Instance.new("Frame")
		container.Size = UDim2.new(1, 0, 0, 36)
		container.BackgroundColor3 = Color3.fromRGB(30, 33, 42)
		container.BorderSizePixel = 0
		container.ClipsDescendants = true
		container.Parent = parentPage
		Instance.new("UICorner", container).CornerRadius = UDim.new(0, 6)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.46, -12, 0, 36)
		lbl.Position = UDim2.new(0, 12, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamSemibold
		lbl.Text = labelText
		lbl.TextColor3 = Color3.fromRGB(228, 232, 240)
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = container

		local dropBtn = Instance.new("TextButton")
		dropBtn.Size = UDim2.new(0.52, -10, 0, 24)
		dropBtn.Position = UDim2.new(0.48, 0, 0, 6)
		dropBtn.BackgroundColor3 = Color3.fromRGB(44, 49, 62)
		dropBtn.Font = Enum.Font.GothamSemibold
		dropBtn.Text = formatChosenClassesSummary() .. "  v"
		dropBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
		dropBtn.TextSize = 11
		dropBtn.TextTruncate = Enum.TextTruncate.AtEnd
		dropBtn.Parent = container
		Instance.new("UICorner", dropBtn).CornerRadius = UDim.new(0, 5)

		local open = false
		local optionButtons = {}

		local function refreshOptionVisuals()
			dropBtn.Text = formatChosenClassesSummary() .. (open and "  ^" or "  v")
			for _, item in ipairs(optionButtons) do
				local isSelected = Config[configKey][item.opt] == true
				item.btn.Text = (isSelected and "[✓] " or "[  ] ") .. item.opt
				item.btn.BackgroundColor3 = isSelected
					and Color3.fromRGB(46, 130, 76)
					or Color3.fromRGB(38, 43, 56)
				item.btn.TextColor3 = isSelected
					and Color3.fromRGB(255, 255, 255)
					or Color3.fromRGB(210, 216, 230)
			end
		end

		for idx, opt in ipairs(options) do
			local optBtn = Instance.new("TextButton")
			optBtn.Size = UDim2.new(0.52, -10, 0, 24)
			optBtn.Position = UDim2.new(0.48, 0, 0, 34 + (idx - 1) * 26)
			optBtn.Font = Enum.Font.GothamSemibold
			optBtn.TextSize = 11
			optBtn.TextXAlignment = Enum.TextXAlignment.Left
			optBtn.Visible = false
			optBtn.Parent = container
			Instance.new("UICorner", optBtn).CornerRadius = UDim.new(0, 4)

			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 8)
			pad.Parent = optBtn

			optBtn.MouseButton1Click:Connect(function()
				Config[configKey][opt] = not (Config[configKey][opt] == true)
				saveConfig()
				refreshOptionVisuals()
				setStatus("Target classes: " .. formatChosenClassesSummary())
			end)

			table.insert(optionButtons, { opt = opt, btn = optBtn })
		end

		refreshOptionVisuals()

		dropBtn.MouseButton1Click:Connect(function()
			open = not open
			refreshOptionVisuals()
			container.Size = open
				and UDim2.new(1, 0, 0, 38 + (#options * 26))
				or UDim2.new(1, 0, 0, 36)
			for _, item in ipairs(optionButtons) do
				item.btn.Visible = open
			end
		end)
	end

	-- ========================================================================
	-- PLACE-SPECIFIC TABS
	-- ========================================================================
	if isLobby then
		-- Tab 1: "Main"
		local mainTab = addTab("Main")

		if not isMobile then
			addKeybindRow(mainTab, "GUI Toggle Key", "ToggleGuiKey")
		end

		syncAutoSpinVisual = addToggle(mainTab, "Auto Spin", "AutoSpin", function(enabled)
			if enabled then
				startAutoSpin()
			else
				stopAutoSpin("Auto Spin stopped")
			end
		end)

		addMultiSelectDropdown(
			mainTab,
			"Choose Class",
			CLASS_OPTIONS,
			"ChosenClasses"
		)

		addToggle(mainTab, "Auto Start", "AutoStart", function(enabled)
			if enabled then
				setStatus("Auto Start enabled")
				playLobbyPad()
			else
				stopLobbyPadPlay()
				setStatus("Auto Start disabled")
			end
		end)

		local playBtn = Instance.new("TextButton")
		playBtn.Name = "PlayButton"
		playBtn.Size = UDim2.new(1, 0, 0, 38)
		playBtn.BackgroundColor3 = Color3.fromRGB(40, 168, 78)
		playBtn.Font = Enum.Font.GothamBold
		playBtn.Text = "Play"
		playBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		playBtn.TextSize = 14
		playBtn.Parent = mainTab
		Instance.new("UICorner", playBtn).CornerRadius = UDim.new(0, 6)

		playBtn.MouseButton1Click:Connect(playLobbyPad)

		-- Tab 2: "Fun" (Lobby — Noclip)
		local funTab = addTab("Fun")

		addToggle(funTab, isMobile and "Noclip" or "Noclip (G)", "NoclipEnabled", function(enabled)
			if enabled then
				if isMobile then
					syncMobileNoclipButtonVisual()
					setStatus("On-screen Noclip button enabled")
				else
					setStatus("Noclip ready (Press G to toggle)")
				end
			else
				disableNoclipMode()
				setStatus("Noclip disabled")
			end
		end)

		if Config.AutoSpin then
			startAutoSpin()
		end

		if Config.AutoStart then
			playLobbyPad()
		end
	else
		-- Tab 1: "Main"
		local mainTab = addTab("Main")

		if not isMobile then
			addKeybindRow(mainTab, "GUI Toggle Key", "ToggleGuiKey")
		end

		addToggle(mainTab, "Remove Microtransactions", "RemoveMicrotransactions", nil, true)

		addToggle(mainTab, "Auto Play", "AutoPlay", function(enabled)
			if enabled then
				setStatus("Auto Play enabled")
				if state == "vote" then
					startVoteHold()
				elseif state == "escape" then
					startEscapeWatch()
				end
			else
				stopVoteHold()
				stopEscapeWatch()
				setStatus("Auto Play paused")
			end
		end)

		addToggle(mainTab, "Auto Restart", "AutoRestart", function(enabled)
			setStatus(enabled and "Auto Restart enabled" or "Auto Restart disabled")
		end)

		addNoteLabel(mainTab, "Highly recommended to enable only when solo.")

		-- Tab 2: "Visuals"
		local visualsTab = addTab("Visuals")

		addToggle(visualsTab, "Master switch", "EspMaster", function()
			refreshESP()
		end)

		addToggle(visualsTab, "View Items", "ViewItems", function()
			refreshESP()
		end)

		addToggle(visualsTab, "View Lucky Blocks", "ViewLuckyBlocks", function()
			refreshESP()
		end)

		addToggle(visualsTab, "View Cats", "ViewCats", function()
			refreshESP()
		end)

		addToggle(visualsTab, "View Anomalies", "ViewAnomalies", function()
			refreshESP()
		end)

		addToggle(visualsTab, "View Players", "ViewPlayers", function()
			refreshESP()
		end)

		-- Tab 3: "Fun"
		local funTab = addTab("Fun")

		addToggle(funTab, isMobile and "Noclip" or "Noclip (G)", "NoclipEnabled", function(enabled)
			if enabled then
				if isMobile then
					syncMobileNoclipButtonVisual()
					setStatus("On-screen Noclip button enabled")
				else
					setStatus("Noclip ready (Press G to toggle)")
				end
			else
				disableNoclipMode()
				setStatus("Noclip disabled")
			end
		end)

		addToggle(funTab, "Fullbright", "Fullbright", function(enabled)
			if enabled then
				enableFullbright()
				setStatus("Fullbright enabled")
			else
				disableFullbright()
				setStatus("Fullbright disabled")
			end
		end)

		addToggle(funTab, "Infinite Stamina", "InfiniteStamina", function(enabled)
			if enabled then
				enableInfiniteStamina()
				setStatus("Infinite Stamina enabled")
			else
				disableInfiniteStamina()
				setStatus("Infinite Stamina disabled")
			end
		end)
	end
end

-- ============================================================================
-- STARTUP
-- ============================================================================
table.insert(connections, player.CharacterAdded:Connect(function()
	clearNoclipConstraints()
end))

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if bindingToggleKey then
		return
	end

	if not isMobile and input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == KILL_KEY then
			cleanup(false)
			return
		end

		if not gameProcessed and input.KeyCode == resolveKeyCode(Config.ToggleGuiKey) then
			setGuiVisible(not guiVisible)
			return
		end

		if not gameProcessed and input.KeyCode == NOCLIP_KEY and Config.NoclipEnabled then
			if noclipActive then
				disableNoclipMode()
				setStatus("Noclip: OFF")
			else
				enableNoclipMode()
				setStatus("Noclip: ON")
			end
			return
		end
	end
end))

if not isMobile then
	table.insert(connections, RunService.RenderStepped:Connect(function()
		if running and (not isLobby) and guiVisible then
			forceRobloxCursorOnTop()
		end
	end))
end

createGUI()
setGuiVisible(true)

if not isLobby then
	initInGameSystems()
end

if isMobile then
	print("[dudeDX] Tell a Trusted Adult Mobile GUI loaded")
else
	print("[dudeDX] Tell a Trusted Adult GUI loaded (" .. tostring(Config.ToggleGuiKey) .. " toggles GUI, Delete wipes script)")
end
