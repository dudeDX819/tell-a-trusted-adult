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
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local C = {
	RETURN_PLACE_ID = 123104944483519,
	SPIN_COST = 500,
	TOTAL_LOBBY_PADS = 6,
	KILL_KEY = Enum.KeyCode.Delete,
	NOCLIP_KEY = Enum.KeyCode.G,
	CONFIG_FILE = "TellATrustedAdult_dudeDX.json",
	LOADER_FILE = "TellATrustedAdult_dudeDX_Loader.lua",
	NOCLIP_FLY_SPEED = 45,
}

local TIMING = {
	LOBBY_PAD_PICK_DELAY = 0.85,
	PRE_INTERACT_WAIT = 0.05,
	HOLD_E_SECONDS = 0.14,
	POST_PICKUP_DELAY = 0.01,
	DROP_SETTLE_DELAY = 0.22,
	POST_DROP_SETTLE = 0.015,
	BACK_OF_LIFT_RATIO = 0.40,
	DOWN_WALL_STANDOFF = 2.0,
	DOOR_MOVE_THRESHOLD = 0.5,
	CLEANUP_INTERVAL = 0.2,
}

local CLASS_OPTIONS = {
	"Intern", "Courier", "Janitor", "Electrician", "Medic", "Thief", "Photographer",
	"Appraiser", "Ventriloquist", "Hoarder", "Radio Operator", "Night Guard",
	"Hunter", "Gambler", "Smuggler", "Medium", "Undertaker", "Lift Operator",
	"Exorcist", "The Hollow", "The Soldier",
}

local CLASS_REMOTE_ALIASES = {
	Intern = "Intern", Courier = "Courier", Janitor = "Janitor", Electrician = "Electrician",
	Medic = "Medic", Thief = "Thief", Photographer = "Photographer", Appraiser = "Appraiser",
	Ventriloquist = "Ventriloquist", Hoarder = "Hoarder", ["Radio Operator"] = "RadioOperator",
	["Night Guard"] = "NightGuard", Hunter = "Hunter", Gambler = "Gambler", Smuggler = "Smuggler",
	Medium = "Medium", Undertaker = "Undertaker", ["Lift Operator"] = "LiftOperator",
	Exorcist = "Exorcist", ["The Hollow"] = "Hollow", ["The Soldier"] = "Soldier",
}

local SCRAP_SLOTS = {
	-- Standard Scrap
	Statue = 3, ["Marble Bust"] = 3,
	GoldBar = 2, ["Gold Bar"] = 2,
	Dumbbell = 2,
	Safe = 2,
	Boombox = 2,
	-- GalaxyLoot
	Sun = 3, ["The Sun"] = 3,
	BlackHole = 3, ["Black Hole"] = 3,
	Saturn = 2,
	Jupiter = 2,
	BigMeteor = 2, ["Fallen Star"] = 2,
}

local DEFAULT_CONFIG = {
	ToggleGuiKey = "RightControl",
	AutoSpin = false,
	ChosenClasses = { Medium = true },
	AutoStart = false,
	RemoveMicrotransactions = true,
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

local ESP_COLORS = {
	ITEM_GREEN = Color3.fromRGB(65, 235, 110),
	ITEM_GOLD = Color3.fromRGB(255, 205, 45),
	ITEM_MAGENTA = Color3.fromRGB(240, 65, 255),
	LUCKY_CYAN = Color3.fromRGB(45, 225, 255),
	CAT_WHITE = Color3.fromRGB(255, 255, 255),
	ANOMALY_RED = Color3.fromRGB(245, 55, 55),
	PLAYER_BLUE = Color3.fromRGB(65, 145, 255),
}

local FULLBRIGHT_PROPS = {
	Brightness = 2.5,
	ClockTime = 14,
	FogEnd = 100000,
	FogStart = 0,
	GlobalShadows = false,
	OutdoorAmbient = Color3.fromRGB(200, 200, 200),
	Ambient = Color3.fromRGB(185, 185, 185),
	ExposureCompensation = 0.25,
}

local MICROTRANSACTION_GUI_NAMES = { Shop = true, ShopButton = true, SkinMode = true }
local IGNORED_ANOMALY_NAMES = { skin = true, lead = true, reflection = true }
local MATCH_WS_FOLDERS = { "Pickups", "Anomalies", "AnomalyVisuals", "LuckyBlocks", "Cats", "Lift", "EscapeHall" }
local MATCH_MAP_FOLDERS = { "Lift", "Exit", "EscapeHall", "Pickups" }
local LOBBY_REMOTE_NAMES = { "ReturnToLobby", "BackToLobby", "Lobby", "Leave", "Exit", "Quit", "MainMenu", "Menu" }
local LOBBY_KEYWORDS = { "lobby", "leave", "return" }
local SOLID_CHAR_PARTS = { HumanoidRootPart = true, Torso = true, UpperTorso = true, LowerTorso = true, Head = true }

local function getEnv() return (getgenv and getgenv()) or _G end
local function destroySafe(inst) if inst and inst.Parent then pcall(function() inst:Destroy() end) end end
local function disconnectConn(conn)
	if conn and conn.Connected then conn:Disconnect() end
	return nil
end
local function hasAnyToken(str, tokens)
	for _, tok in ipairs(tokens) do
		if string.find(str, tok, 1, true) then return true end
	end
	return false
end
local function getRemotes(waitTimeout)
	local rem = ReplicatedStorage:FindFirstChild("Remotes")
	return (rem or not waitTimeout) and rem or ReplicatedStorage:WaitForChild("Remotes", waitTimeout)
end
local function readValidFile(path)
	if not (readfile and isfile and isfile(path)) then return nil end
	local ok, content = pcall(readfile, path)
	return (ok and typeof(content) == "string" and #content > 500) and content or nil
end
local function getQueueTeleportFn()
	local env = getEnv()
	return (syn and syn.queue_on_teleport) or (env and (env.queue_on_teleport or env.queueonteleport)) or queue_on_teleport or (fluxus and fluxus.queue_on_teleport)
end

local function resolveCurrentScriptSource()
	local env = getEnv()
	if env and typeof(env.dudeDX_ScriptSource) == "string" and #env.dudeDX_ScriptSource > 500 then return env.dudeDX_ScriptSource end
	if debug and debug.getinfo then
		for lvl = 1, 5 do
			local ok, info = pcall(debug.getinfo, lvl, "S")
			if ok and info and typeof(info.source) == "string" then
				local raw = info.source
				if string.sub(raw, 1, 1) == "@" then
					local content = readValidFile(string.sub(raw, 2))
					if content then return content end
				elseif #raw > 500 then
					return raw
				end
			end
		end
	end
	return readValidFile(C.LOADER_FILE)
end

local function saveLoaderToWorkspace(src)
	if typeof(src) ~= "string" or #src <= 500 then return false end
	local env = getEnv()
	if env then env.dudeDX_ScriptSource = src end
	return writefile and pcall(writefile, C.LOADER_FILE, src) or false
end

saveLoaderToWorkspace(resolveCurrentScriptSource())
if getgenv then getgenv().dudeDX_AutoReloadEnabled = true end

local teleportQueued = false
local function scheduleTeleportReExecution(forceRequeue)
	local env = getEnv()
	if (env and env.dudeDX_AutoReloadEnabled == false) or (teleportQueued and not forceRequeue) then return end
	local qFn = getQueueTeleportFn()
	if not qFn then return end
	local src = resolveCurrentScriptSource()
	if src then saveLoaderToWorkspace(src) end
	local payload = (readfile and isfile and isfile(C.LOADER_FILE))
		and string.format('task.spawn(function() if not game:IsLoaded() then game.Loaded:Wait() end local p = game:GetService("Players") while not p.LocalPlayer do task.wait(0.1) end task.wait(0.5) if isfile and readfile and isfile(%q) then loadstring(readfile(%q))() end end)', C.LOADER_FILE, C.LOADER_FILE)
		or (src and string.format('task.spawn(function() if not game:IsLoaded() then game.Loaded:Wait() end local p = game:GetService("Players") while not p.LocalPlayer do task.wait(0.1) end task.wait(0.5) loadstring(%q)() end)', src))
	if payload and pcall(qFn, payload) then teleportQueued = true end
end
scheduleTeleportReExecution(false)

local Config = {}
for k, v in pairs(DEFAULT_CONFIG) do
	if typeof(v) == "table" then
		local copy = {}
		for tk, tv in pairs(v) do copy[tk] = tv end
		Config[k] = copy
	else
		Config[k] = v
	end
end

local function resolveKeyCode(keyName)
	return (typeof(keyName) == "string" and Enum.KeyCode[keyName]) or Enum.KeyCode.RightControl
end
local function sanitizeChosenClasses(raw)
	local cleaned = {}
	if typeof(raw) == "table" then
		for _, opt in ipairs(CLASS_OPTIONS) do if raw[opt] == true then cleaned[opt] = true end end
		for _, v in ipairs(raw) do if typeof(v) == "string" and table.find(CLASS_OPTIONS, v) then cleaned[v] = true end end
	elseif typeof(raw) == "string" and table.find(CLASS_OPTIONS, raw) then
		cleaned[raw] = true
	end
	return cleaned
end
local function hasAnyChosenClass()
	for _, opt in ipairs(CLASS_OPTIONS) do if Config.ChosenClasses[opt] == true then return true end end
	return false
end
local function formatChosenClassesSummary()
	local sel = {}
	for _, opt in ipairs(CLASS_OPTIONS) do if Config.ChosenClasses[opt] == true then table.insert(sel, opt) end end
	return #sel == 0 and "None" or (#sel <= 2 and table.concat(sel, ", ") or (tostring(#sel) .. " selected"))
end

local function loadConfig()
	if isfile and readfile and isfile(C.CONFIG_FILE) then
		local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(C.CONFIG_FILE)) end)
		if ok and typeof(decoded) == "table" then
			for k, dv in pairs(DEFAULT_CONFIG) do
				if k == "ChosenClasses" then
					if decoded.ChosenClasses ~= nil then Config.ChosenClasses = sanitizeChosenClasses(decoded.ChosenClasses)
					elseif decoded.ChosenClass ~= nil then Config.ChosenClasses = sanitizeChosenClasses(decoded.ChosenClass) end
				elseif decoded[k] ~= nil and typeof(decoded[k]) == typeof(dv) then
					Config[k] = decoded[k]
				end
			end
		end
	end
	if not Enum.KeyCode[Config.ToggleGuiKey] or Config.ToggleGuiKey == "Delete" then Config.ToggleGuiKey = "RightControl" end
	Config.RemoveMicrotransactions = true
end
local function saveConfig()
	Config.RemoveMicrotransactions = true
	if writefile then pcall(function() writefile(C.CONFIG_FILE, HttpService:JSONEncode(Config)) end) end
end
loadConfig()

local function hasMatchFolders()
	for _, n in ipairs(MATCH_WS_FOLDERS) do if Workspace:FindFirstChild(n) then return true end end
	local map = Workspace:FindFirstChild("Map")
	if map then for _, n in ipairs(MATCH_MAP_FOLDERS) do if map:FindFirstChild(n) then return true end end end
	return false
end
local function detectIsLobby()
	if Workspace:FindFirstChild("Lobby") then return true end
	if hasMatchFolders() then return false end
	local deadline = os.clock() + 1.5
	while os.clock() < deadline do
		if Workspace:FindFirstChild("Lobby") then return true end
		if hasMatchFolders() then return false end
		task.wait(0.1)
	end
	return true
end

local isLobby = detectIsLobby()
local state, running, guiVisible, bindingToggleKey, handlingResults, handsFull, dropCounter = "farm", true, true, false, false, false, 0
local connections, Threads = {}, {}
local UI: { [string]: any } = {}
local savedGameMouseIcon, guardedDownPrompt, coinWatchConn, cachedDropRemote = nil, nil, nil, nil
local buyCountdownState = { lastSec = nil, lastTick = nil, completed = false }
local Fun = { noclipActive = false, noclipStepConn = nil, att = nil, lv = nil, vf = nil, fullbrightConn = nil, savedLighting = nil, savedAtmo = setmetatable({}, { __mode = "k" }), infStaminaConn = nil, savedDrain = nil }
local playerCharacters, hookedEspFolders, espObjects = {}, setmetatable({}, { __mode = "k" }), {}

local function cancelThread(key)
	local t = Threads[key]
	Threads[key] = nil
	if t and t ~= coroutine.running() then pcall(task.cancel, t) end
end
local function setStatus(text)
	if UI.statusCallback then UI.statusCallback(text) end
end

local function clearChams(data)
	if not data or not data.chams then return end
	for _, cham in ipairs(data.chams) do destroySafe(cham) end
	data.chams = nil
end

local function removeESPFor(inst)
	local data = espObjects[inst]
	if not data then return end
	if data.conns then for _, c in ipairs(data.conns) do disconnectConn(c) end end
	clearChams(data)
	destroySafe(data.highlight); destroySafe(data.billboard)
	espObjects[inst] = nil
end
local function clearESPByCategory(category)
	for inst, data in pairs(espObjects) do if not category or data.category == category then removeESPFor(inst) end end
end

local function restoreFirstPersonMouse()
	if isLobby or isMobile then return end
	pcall(function()
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		if savedGameMouseIcon ~= nil then UserInputService.MouseIcon = savedGameMouseIcon end
	end)
end
local function forceRobloxCursorOnTop()
	if isLobby or isMobile then return end
	pcall(function()
		if savedGameMouseIcon == nil and UserInputService.MouseIcon ~= "" then savedGameMouseIcon = UserInputService.MouseIcon end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		UserInputService.MouseIcon = ""
	end)
	if UI.topCursor then
		local pos = UserInputService:GetMouseLocation()
		UI.topCursor.Position = UDim2.fromOffset(pos.X, pos.Y)
		UI.topCursor.Visible = true
	end
end
local function setGuiVisible(visible)
	guiVisible = visible
	if UI.mainFrame then UI.mainFrame.Visible = visible end
	if isMobile then
		if UI.mobileOpenBtn then UI.mobileOpenBtn.Visible = not visible end
		return
	end
	if UI.modalUnlocker then UI.modalUnlocker.Visible = (not isLobby) and visible end
	if UI.topCursor then UI.topCursor.Visible = (not isLobby) and visible end
	if not isLobby then
		if visible then forceRobloxCursorOnTop() else restoreFirstPersonMouse() end
	end
end

local disableNoclipMode, disableFullbright, disableInfiniteStamina, refreshESP

local function cleanup(isReExecReplacement)
	if not running then return end
	running, guiVisible, state, handsFull = false, false, "farm", false
	if not isReExecReplacement and getgenv then getgenv().dudeDX_AutoReloadEnabled = false end
	if disableNoclipMode then pcall(disableNoclipMode) end
	if disableFullbright then pcall(disableFullbright) end
	if disableInfiniteStamina then pcall(disableInfiniteStamina) end
	coinWatchConn = disconnectConn(coinWatchConn)
	for _, conn in ipairs(connections) do disconnectConn(conn) end
	table.clear(connections); table.clear(playerCharacters); clearESPByCategory(nil)
	for _, key in ipairs({ "playPad", "autoSpin", "coinWatch", "voteHold", "doorWatch", "escapeWatch", "cleanup", "main" }) do cancelThread(key) end
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Q, false, game)
	if UI.screenGui then destroySafe(UI.screenGui) end
	table.clear(UI); guardedDownPrompt = nil
	if not isLobby and not isMobile then restoreFirstPersonMouse() end
	if not isReExecReplacement then print("[dudeDX] Script wiped") end
end

if getgenv then
	if getgenv().KillPickups then pcall(getgenv().KillPickups, true) end
	getgenv().KillPickups = cleanup
end
table.insert(connections, player.OnTeleport:Connect(function() if running then scheduleTeleportReExecution(true) end end))

local function getHRP()
	local char = player.Character or player.CharacterAdded:Wait()
	return char:WaitForChild("HumanoidRootPart", 5)
end
local function getBounds(inst)
	if not inst then return nil, nil end
	if inst:IsA("BasePart") then return inst.CFrame, inst.Size end
	if inst:IsA("Model") then return inst:GetBoundingBox() end
	return nil, nil
end
local function getWorldCFrame(inst)
	if not inst then return nil end
	if inst:IsA("BasePart") then return inst.CFrame end
	if inst:IsA("Model") then
		if inst.PrimaryPart then return inst.PrimaryPart.CFrame end
		local p = inst:FindFirstChildWhichIsA("BasePart", true)
		return p and p.CFrame or nil
	end
	return nil
end
local function getWorldPosition(inst)
	if not inst then return nil end
	if inst:IsA("Model") then return inst:GetBoundingBox().Position end
	local cf = getWorldCFrame(inst)
	return cf and cf.Position or nil
end
local function lookAt(targetPos)
	local hrp = getHRP()
	if not hrp or not targetPos then return end
	local from = hrp.Position
	local flat = Vector3.new(targetPos.X, from.Y, targetPos.Z)
	if (flat - from).Magnitude >= 0.05 then hrp.CFrame = CFrame.lookAt(from, flat) end
	local cam = Workspace.CurrentCamera
	if cam and (targetPos - cam.CFrame.Position).Magnitude >= 0.05 then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, targetPos) end
end
local function teleportToPos(targetPos, lookTargetPos)
	local hrp = getHRP()
	if not hrp or not targetPos then return false end
	hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 2.6, 0))
	hrp.AssemblyLinearVelocity = Vector3.zero
	if lookTargetPos then RunService.Heartbeat:Wait(); lookAt(lookTargetPos) end
	return true
end
local function teleportTo(target, shouldLookAt)
	local p = getWorldPosition(target)
	return p and teleportToPos(p, shouldLookAt ~= false and p or nil) or false
end

local function getMovementModuleAndConfig()
	local ps = player:FindFirstChild("PlayerScripts")
	local ms = ps and ps:FindFirstChild("Movement")
	local mMod
	if ms and ms:IsA("ModuleScript") then
		local ok, m = pcall(require, ms)
		if ok and typeof(m) == "table" then mMod = m end
	end
	local sh = ReplicatedStorage:FindFirstChild("Shared")
	local cs = sh and sh:FindFirstChild("Config")
	local sCfg
	if cs and cs:IsA("ModuleScript") then
		local ok, c = pcall(require, cs)
		if ok and typeof(c) == "table" then sCfg = c end
	end
	return mMod, sCfg
end

local function getMaxSlots()
	local maxItems, sh = 6, ReplicatedStorage:FindFirstChild("Shared")
	if sh then
		local cm = sh:FindFirstChild("Config")
		if cm and cm:IsA("ModuleScript") then
			local ok, cfg = pcall(require, cm)
			if ok and cfg and cfg.Player and typeof(cfg.Player.MaxItems) == "number" then maxItems = cfg.Player.MaxItems end
		end
		local clsM = sh:FindFirstChild("ClassConfig")
		if clsM and clsM:IsA("ModuleScript") then
			local ok, cls = pcall(require, clsM)
			if ok and cls and typeof(cls.extraSlots) == "function" then
				local okE, ex = pcall(cls.extraSlots, player)
				if okE and typeof(ex) == "number" then return maxItems + ex end
			end
		end
	end
	return maxItems + (player:GetAttribute("Class") == "Janitor" and 1 or 0) + (tonumber(player:GetAttribute("Up_Pockets")) or 0)
end

local function pinMovementStaminaUpvalues(movementMod)
	if not (debug and debug.getupvalues and debug.setupvalue) then return end
	local maxStam = 100
	if movementMod and typeof(movementMod.maxStamina) == "function" then
		local ok, v = pcall(movementMod.maxStamina)
		if ok and typeof(v) == "number" and v > 0 then maxStam = v end
	end
	local curStam
	if movementMod and typeof(movementMod.stamina) == "function" then
		local ok, v = pcall(movementMod.stamina)
		if ok and typeof(v) == "number" then curStam = v end
		local uok, ups = pcall(debug.getupvalues, movementMod.stamina)
		if uok and typeof(ups) == "table" then
			for idx, val in pairs(ups) do if typeof(val) == "number" then pcall(debug.setupvalue, movementMod.stamina, idx, maxStam) end end
		end
	end
	if getconnections then
		local okC, conns = pcall(getconnections, RunService.Heartbeat)
		if okC and typeof(conns) == "table" then
			for _, conn in ipairs(conns) do
				local fn = conn.Function
				if typeof(fn) == "function" then
					local io, info = pcall(debug.getinfo, fn, "S")
					if io and info and typeof(info.source) == "string" and string.find(info.source, "Movement", 1, true) then
						local uo, ups = pcall(debug.getupvalues, fn)
						if uo and typeof(ups) == "table" then
							for idx, val in pairs(ups) do
								if typeof(val) == "number" and val > 0 and val <= (maxStam + 1) and (curStam == nil or math.abs(val - curStam) < 0.5 or val < maxStam) then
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

disableInfiniteStamina = function()
	Fun.infStaminaConn = disconnectConn(Fun.infStaminaConn)
	if Fun.savedDrain ~= nil then
		local _, sCfg = getMovementModuleAndConfig()
		if sCfg and typeof(sCfg.Player) == "table" then pcall(function() sCfg.Player.StaminaDrain = Fun.savedDrain end) end
		Fun.savedDrain = nil
	end
end
local function enableInfiniteStamina()
	if isLobby or not running or not Config.InfiniteStamina then return end
	Fun.infStaminaConn = disconnectConn(Fun.infStaminaConn)
	local mMod, sCfg = getMovementModuleAndConfig()
	local function zeroDrain()
		if sCfg and typeof(sCfg.Player) == "table" and sCfg.Player.StaminaDrain ~= 0 then
			if Fun.savedDrain == nil and typeof(sCfg.Player.StaminaDrain) == "number" then Fun.savedDrain = sCfg.Player.StaminaDrain end
			pcall(function() sCfg.Player.StaminaDrain = 0 end)
		end
	end
	zeroDrain(); pinMovementStaminaUpvalues(mMod)
	Fun.infStaminaConn = RunService.Heartbeat:Connect(function()
		if not running or isLobby or not Config.InfiniteStamina then
			disableInfiniteStamina()
			return
		end
		if not mMod then mMod, sCfg = getMovementModuleAndConfig() end
		zeroDrain(); pinMovementStaminaUpvalues(mMod)
	end)
end

local function applyFullbrightValues()
	for p, v in pairs(FULLBRIGHT_PROPS) do Lighting[p] = v end
	for _, obj in ipairs(Lighting:GetDescendants()) do
		if obj:IsA("Atmosphere") then
			if Fun.savedAtmo[obj] == nil then Fun.savedAtmo[obj] = { Density = obj.Density, Offset = obj.Offset, Glare = obj.Glare, Haze = obj.Haze } end
			obj.Density, obj.Haze, obj.Glare = 0, 0, 0
		elseif obj:IsA("ColorCorrectionEffect") or obj:IsA("DepthOfFieldEffect") or obj:IsA("SunRaysEffect") then
			if Fun.savedAtmo[obj] == nil then Fun.savedAtmo[obj] = { Enabled = obj.Enabled } end
			obj.Enabled = false
		end
	end
end
disableFullbright = function()
	Fun.fullbrightConn = disconnectConn(Fun.fullbrightConn)
	if Fun.savedLighting then pcall(function() for p, v in pairs(Fun.savedLighting) do Lighting[p] = v end end); Fun.savedLighting = nil end
	for obj, orig in pairs(Fun.savedAtmo) do if obj and obj.Parent then pcall(function() for p, v in pairs(orig) do obj[p] = v end end) end end
	Fun.savedAtmo = setmetatable({}, { __mode = "k" })
end
local function enableFullbright()
	if isLobby or not running or not Config.Fullbright then return end
	if not Fun.savedLighting then Fun.savedLighting = {}; for p in pairs(FULLBRIGHT_PROPS) do Fun.savedLighting[p] = Lighting[p] end end
	applyFullbrightValues()
	Fun.fullbrightConn = disconnectConn(Fun.fullbrightConn)
	Fun.fullbrightConn = Lighting.Changed:Connect(function() if running and not isLobby and Config.Fullbright then applyFullbrightValues() end end)
end

local function syncMobileNoclipButtonVisual()
	if not isMobile or not UI.mobileNoclipBtn then return end
	UI.mobileNoclipBtn.Visible = Config.NoclipEnabled
	UI.mobileNoclipBtn.Text = Fun.noclipActive and "Noclip: ON" or "Noclip: OFF"
	UI.mobileNoclipBtn.BackgroundColor3 = Fun.noclipActive and Color3.fromRGB(46, 160, 82) or Color3.fromRGB(45, 50, 64)
end
local function clearNoclipConstraints()
	destroySafe(Fun.lv); destroySafe(Fun.vf); destroySafe(Fun.att)
	Fun.lv, Fun.vf, Fun.att = nil, nil, nil
end
local function restoreNoclipCharacterState(char)
	if not char then return end
	local hrp, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			if SOLID_CHAR_PARTS[part.Name] then part.CanCollide = true end
			part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end
	end
	if hum then
		hum.PlatformStand, hum.Sit = false, false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		task.defer(function() if hum and hum.Parent and not Fun.noclipActive then hum:ChangeState(Enum.HumanoidStateType.Running) end end)
	end
	if hrp then hrp.Anchored, hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = false, Vector3.zero, Vector3.zero end
end
local function ensureAntiGravityConstraints(hrp)
	if not hrp or not hrp.Parent then return end
	local force = Vector3.new(0, hrp.AssemblyMass * Workspace.Gravity, 0)
	if not Fun.att or Fun.att.Parent ~= hrp then
		clearNoclipConstraints()
		local att = Instance.new("Attachment"); att.Name, att.Parent = "dudeDX_NoclipAtt", hrp; Fun.att = att
		local vf = Instance.new("VectorForce"); vf.Name, vf.Attachment0, vf.RelativeTo, vf.ApplyAtCenterOfMass, vf.Force, vf.Parent = "dudeDX_AntiGrav", att, Enum.ActuatorRelativeTo.World, true, force, hrp; Fun.vf = vf
		local lv = Instance.new("LinearVelocity"); lv.Name, lv.Attachment0, lv.VelocityConstraintMode, lv.RelativeTo, lv.MaxForce, lv.VectorVelocity, lv.Parent = "dudeDX_ZeroGravVel", att, Enum.VelocityConstraintMode.Vector, Enum.ActuatorRelativeTo.World, math.huge, Vector3.zero, hrp; Fun.lv = lv
	elseif Fun.vf then
		Fun.vf.Force = force
	end
end
local function getNoclipMoveVector()
	local cam = Workspace.CurrentCamera
	if not cam then return Vector3.zero end
	local look, right, dir = cam.CFrame.LookVector, cam.CFrame.RightVector, Vector3.zero
	if isMobile then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			local hm = hum.MoveDirection
			if hm.Magnitude > 0.05 then
				local fl, fr = Vector3.new(look.X, 0, look.Z), Vector3.new(right.X, 0, right.Z)
				if fl.Magnitude > 0.001 then fl = fl.Unit end
				if fr.Magnitude > 0.001 then fr = fr.Unit end
				dir += (look * hm:Dot(fl)) + (right * hm:Dot(fr))
			end
			if hum.Jump then dir += Vector3.yAxis end
		end
	elseif not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += look end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= look end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += right end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= right end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end
	end
	return dir.Magnitude > 0 and (dir.Unit * C.NOCLIP_FLY_SPEED) or Vector3.zero
end
disableNoclipMode = function()
	Fun.noclipActive = false; syncMobileNoclipButtonVisual()
	Fun.noclipStepConn = disconnectConn(Fun.noclipStepConn)
	clearNoclipConstraints(); restoreNoclipCharacterState(player.Character)
end
local function enableNoclipMode()
	if not running or not Config.NoclipEnabled or Fun.noclipActive then return end
	Fun.noclipActive = true; syncMobileNoclipButtonVisual()
	Fun.noclipStepConn = disconnectConn(Fun.noclipStepConn)
	Fun.noclipStepConn = RunService.Stepped:Connect(function()
		if not running or not Config.NoclipEnabled or not Fun.noclipActive then
			disableNoclipMode()
			return
		end
		local char = player.Character
		if not char then return end
		for _, part in ipairs(char:GetDescendants()) do if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end end
		local hrp, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
		if not hrp then return end
		if hum then hum.PlatformStand = true; hum:ChangeState(Enum.HumanoidStateType.Physics) end
		ensureAntiGravityConstraints(hrp)
		local vel = getNoclipMoveVector()
		if Fun.lv then Fun.lv.VectorVelocity = vel end
		hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = vel, Vector3.zero
	end)
end

local function getLobbyCoinsAmountObject()
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("LobbyHud")
	local scr = hud and hud:FindFirstChild("Screen")
	local sc = scr and scr:FindFirstChild("Scaled")
	local coins = sc and sc:FindFirstChild("Coins")
	return coins and coins:FindFirstChild("Amount") or nil
end
local function getLobbyCoinsAmount()
	local obj = getLobbyCoinsAmountObject()
	if not obj then return nil end
	if obj:IsA("TextLabel") or obj:IsA("TextBox") or obj:IsA("TextButton") then
		local str = tostring(obj.Text or "")
		local numStr, suf = string.match(str, "([%d%.]+)%s*([KkMm]?)")
		if numStr then
			local n = tonumber(numStr)
			local l = string.lower(suf)
			if n then
				if l == "k" then return math.floor(n * 1000) end
				if l == "m" then return math.floor(n * 1000000) end
			end
		end
		return tonumber((string.gsub(str, "[^%d]", "")))
	elseif obj:IsA("ValueBase") then
		return tonumber(obj.Value)
	end
	return nil
end

local function matchClassId(classId)
	if typeof(classId) ~= "string" then return nil end
	local lower = string.lower(classId)
	for _, opt in ipairs(CLASS_OPTIONS) do
		if Config.ChosenClasses[opt] == true then
			local alias = CLASS_REMOTE_ALIASES[opt]
			if (alias and string.lower(alias) == lower) or string.lower(opt) == lower then
				return opt
			end
		end
	end
	return nil
end

local function stopAutoSpin(reasonText)
	if Config.AutoSpin then Config.AutoSpin = false; saveConfig() end
	if UI.syncAutoSpinVisual then UI.syncAutoSpinVisual(false) end
	if reasonText then setStatus(reasonText) end
	coinWatchConn = disconnectConn(coinWatchConn)
	cancelThread("autoSpin"); cancelThread("coinWatch")
end

local function startAutoSpin()
	cancelThread("autoSpin")
	cancelThread("coinWatch")
	coinWatchConn = disconnectConn(coinWatchConn)

	if not hasAnyChosenClass() then stopAutoSpin("Select at least one class first!"); return end
	local ic = getLobbyCoinsAmount()
	if ic ~= nil and ic < C.SPIN_COST then stopAutoSpin("Not enough coins (< 500)"); return end

	local function belowCost()
		local c = getLobbyCoinsAmount()
		if c ~= nil and c < C.SPIN_COST then stopAutoSpin("Stopped: Coins below 500"); return true end
		return false
	end

	Threads.coinWatch = task.spawn(function()
		local hooked
		local function check() if running and Config.AutoSpin then belowCost() end end
		while running and Config.AutoSpin do
			local obj = getLobbyCoinsAmountObject()
			if obj and obj ~= hooked then
				coinWatchConn = disconnectConn(coinWatchConn); hooked = obj
				if obj:IsA("TextLabel") or obj:IsA("TextBox") or obj:IsA("TextButton") then
					coinWatchConn = obj:GetPropertyChangedSignal("Text"):Connect(check)
				elseif obj:IsA("ValueBase") then
					coinWatchConn = obj.Changed:Connect(check)
				end
			end
			check(); task.wait(0.1)
		end
		coinWatchConn = disconnectConn(coinWatchConn)
	end)

	Threads.autoSpin = task.spawn(function()
		local rem = getRemotes(5)
		local cls = rem and rem:FindFirstChild("Class")
		if not cls then stopAutoSpin("Error: Remotes.Class not found"); return end

		local spins = 0
		local currentId = tostring(player:GetAttribute("Class") or "")
		while running and Config.AutoSpin do
			if not hasAnyChosenClass() then stopAutoSpin("Select at least one class first!"); return end
			if belowCost() then return end

			spins += 1
			setStatus(string.format("Rolling #%d (%s)...", spins, formatChosenClassesSummary()))

			local ok, res = pcall(function()
				return cls:InvokeServer("Roll", {
					id = currentId,
					slot = 1,
					confirmed = true,
				})
			end)

			if not running or not Config.AutoSpin then return end
			if not ok or typeof(res) ~= "table" then stopAutoSpin("Roll failed (invalid response)"); return end
			if res.ok == false then
				local reason = tostring(res.reason or res.err or "Out of coins / rejected")
				if string.find(string.lower(reason), "slow down", 1, true) then
					setStatus("Rate limited — retrying...")
					task.wait(1.0)
					continue
				end
				stopAutoSpin("Stopped: " .. reason)
				return
			end

			if typeof(res.rolled) == "string" then
				currentId = res.rolled
				local matched = matchClassId(res.rolled)
				if matched then
					stopAutoSpin("Rolled " .. matched .. "!")
					return
				end
			end

			if belowCost() then return end
			task.wait(0.65)
		end
	end)
end

local function isPlayerOnPad(pad, ring)
	local pts = {}
	local rp, pp = ring and getWorldPosition(ring), getWorldPosition(pad)
	if rp then table.insert(pts, rp) end
	if pp then table.insert(pts, pp) end
	local r = 7.5
	if ring and ring:IsA("BasePart") then
		r = math.max(r, math.max(ring.Size.X, ring.Size.Z) * 0.65 + 2.5)
	elseif pad:IsA("Model") then
		local _, sz = pad:GetBoundingBox()
		r = math.max(r, math.max(sz.X, sz.Z) * 0.55 + 2.0)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = plr ~= player and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			for _, pt in ipairs(pts) do
				if Vector2.new(hrp.Position.X - pt.X, hrp.Position.Z - pt.Z).Magnitude <= r and math.abs(hrp.Position.Y - pt.Y) <= 12 then return true end
			end
		end
	end
	return false
end
local function isPadAvailable(pad)
	if (pad:GetAttribute("Occupied") or pad:GetAttribute("InUse") or pad:GetAttribute("Started")) == true then return false end
	local ca = pad:GetAttribute("Players") or pad:GetAttribute("Count") or pad:GetAttribute("PlayerCount")
	if typeof(ca) == "number" and ca > 0 then return false end
	for _, ch in ipairs(pad:GetChildren()) do
		if ch:IsA("BoolValue") and (ch.Name == "Occupied" or ch.Name == "InUse" or ch.Name == "Started") and ch.Value then return false
		elseif (ch:IsA("IntValue") or ch:IsA("NumberValue")) and (ch.Name == "Players" or ch.Name == "Count" or ch.Name == "PlayerCount") and ch.Value > 0 then return false
		elseif ch:IsA("ObjectValue") and ch.Value ~= nil and ch.Value ~= player then return false end
	end
	return not isPlayerOnPad(pad, pad:FindFirstChild("Ring"))
end
local function playLobbyPad()
	cancelThread("playPad"); scheduleTeleportReExecution(true)
	Threads.playPad = task.spawn(function()
		local lobby = Workspace:FindFirstChild("Lobby") or Workspace:WaitForChild("Lobby", 8)
		local pads = lobby and (lobby:FindFirstChild("Pads") or lobby:WaitForChild("Pads", 8))
		if not pads then setStatus("Lobby.Pads not found!"); return end
		local pad, idx
		while running and not pad do
			for i = 1, C.TOTAL_LOBBY_PADS do
				local p = pads:FindFirstChild("Pad" .. i)
				if p and p:FindFirstChild("Ring") and isPadAvailable(p) then pad, idx = p, i; break end
			end
			if not pad then setStatus("All 6 pads have players — waiting for empty pad..."); task.wait(0.35) end
		end
		if not running or not pad then return end
		local ring = pad:FindFirstChild("Ring")
		if not teleportTo(ring, false) then setStatus("Failed to teleport to Pad" .. idx); return end
		setStatus("Joining Pad" .. idx .. "...")
		task.wait(TIMING.LOBBY_PAD_PICK_DELAY * 0.5)
		if not running then return end
		if not isPadAvailable(pad) then setStatus("Pad" .. idx .. " taken — finding another empty pad..."); playLobbyPad(); return end
		local hrp, rp = getHRP(), getWorldPosition(ring)
		if hrp and rp then hrp.CFrame = CFrame.new(rp + Vector3.new(0, 2.5, 0)); hrp.AssemblyLinearVelocity = Vector3.zero end
		task.wait(TIMING.LOBBY_PAD_PICK_DELAY * 0.5)
		if not running then return end
		if not isPadAvailable(pad) then setStatus("Pad" .. idx .. " taken — finding another empty pad..."); playLobbyPad(); return end
		local pr = getRemotes(5); pr = pr and pr:FindFirstChild("Pad")
		if pr and pr:IsA("RemoteEvent") then
			pr:FireServer("Pick", idx, 1)
			setStatus("Joined Pad" .. idx .. "!")
		else
			setStatus("Teleported to Pad" .. idx .. " (Remotes.Pad missing)")
		end
	end)
end

local function isAnyPlayerObject(inst)
	if not inst then return false end
	local cam, lc = Workspace.CurrentCamera, player.Character
	if (cam and (inst == cam or inst:IsDescendantOf(cam))) or (lc and (inst == lc or inst:IsDescendantOf(lc))) then return true end
	for _, plr in ipairs(Players:GetPlayers()) do
		if (plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)))
			or (inst:IsA("Model") and (inst.Name == plr.Name or inst.Name == tostring(plr.UserId))) then return true end
	end
	local curr = inst
	while curr and curr ~= Workspace do
		if curr:IsA("Model") then
			local owner = playerCharacters[curr]
			if owner and owner.Parent == Players then return true end
			local plr = Players:GetPlayerFromCharacter(curr)
			if plr and plr.Parent == Players then playerCharacters[curr] = plr; return true end
		end
		curr = curr.Parent
	end
	return false
end
local function isUnknownHumanoidModel(m)
	return m and m:IsA("Model") and m.Parent and not isAnyPlayerObject(m) and (m:FindFirstChildOfClass("Humanoid") or m:FindFirstChildWhichIsA("Humanoid", true)) ~= nil or false
end
local function isInsideFolderNamed(inst, name)
	local c = inst.Parent
	while c and c ~= Workspace do
		if c.Name == name then return true end
		c = c.Parent
	end
	return false
end

local function initMicrotransactionRemoval()
	local pg = player:FindFirstChild("PlayerGui") or player:WaitForChild("PlayerGui", 10)
	if not pg then return end
	for _, inst in ipairs(pg:GetDescendants()) do if MICROTRANSACTION_GUI_NAMES[inst.Name] then destroySafe(inst) end end
	table.insert(connections, pg.DescendantAdded:Connect(function(inst)
		if running and not isLobby and MICROTRANSACTION_GUI_NAMES[inst.Name] then task.defer(destroySafe, inst) end
	end))
end

local function getMapChild(name)
	local m = Workspace:FindFirstChild("Map")
	return (m and m:FindFirstChild(name)) or Workspace:FindFirstChild(name)
end
local function getLift() return getMapChild("Lift") end
local function getExit() return getMapChild("Exit") end
local function getFloor() local l = getLift(); return l and l:FindFirstChild("Floor") end
local function getDown() local l = getLift(); return l and l:FindFirstChild("Down") end
local function getBack() local l = getLift(); return l and (l:FindFirstChild("Back") or l:FindFirstChild("Back", true)) end

local function isBuyCountdownActive()
	if buyCountdownState.completed then return false, 0 end
	local now = os.clock()
	local pg = player:FindFirstChild("PlayerGui")
	local buyGui = pg and pg:FindFirstChild("Buy")
	local screen = buyGui and buyGui:FindFirstChild("Screen")
	local scaled = screen and screen:FindFirstChild("Scaled")
	local buyInner = scaled and scaled:FindFirstChild("Buy")
	local frame = buyInner and buyInner:FindFirstChild("Frame")

	local uiSec
	if buyGui and (not buyGui:IsA("ScreenGui") or buyGui.Enabled) and frame and (not frame:IsA("GuiObject") or frame.Visible) then
		for _, child in ipairs(frame:GetChildren()) do
			if child:IsA("TextLabel") then
				local numStr = string.match(string.upper(child.Text or ""), "STARTS%s+IN%s+(%d+)")
				if numStr then uiSec = tonumber(numStr); break end
			end
		end
	end

	if uiSec ~= nil then
		if uiSec <= 0 then buyCountdownState.completed = true; return false, 0 end
		if buyCountdownState.lastSec == nil or uiSec ~= buyCountdownState.lastSec then
			buyCountdownState.lastSec, buyCountdownState.lastTick = uiSec, now
			return true, uiSec
		end
	end
	if buyCountdownState.lastSec ~= nil and buyCountdownState.lastTick ~= nil then
		local rem = buyCountdownState.lastSec - (now - buyCountdownState.lastTick)
		if rem <= 0 then buyCountdownState.completed = true; return false, 0 end
		return true, math.ceil(rem)
	end
	return false, nil
end

local function getLanding()
	local map = Workspace:FindFirstChild("Map")
	local hall = (map and map:FindFirstChild("EscapeHall")) or Workspace:FindFirstChild("EscapeHall")
	return (hall and (hall:FindFirstChild("Landing") or hall:FindFirstChild("Landing", true)))
		or (map and (map:FindFirstChild("Landing") or map:FindFirstChild("Landing", true)))
		or Workspace:FindFirstChild("Landing", true)
end
local function purgeLiftRacks()
	local lift = getLift(); if not lift then return end
	for _, n in ipairs({ "FlameRack", "RevolverRack" }) do destroySafe(lift:FindFirstChild(n) or lift:FindFirstChild(n, true)) end
end
local function syncDownQuotaPromptState(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Parent or not Config.RemoveMicrotransactions then return end
	local raw = tostring(prompt.ActionText or "")
	if string.find(string.upper(raw), "FILL QUOTA", 1, true) then
		if prompt.Enabled then prompt.Enabled = false end
	elseif raw == "Go down" and not prompt.Enabled then
		prompt.Enabled = true
	end
end
local function guardDownQuotaPrompt()
	if not running or isLobby or not Config.RemoveMicrotransactions then return end
	local down = getDown(); local att = down and down:FindFirstChild("Attachment")
	local prompt = att and att:FindFirstChildWhichIsA("ProximityPrompt"); if not prompt then return end
	syncDownQuotaPromptState(prompt)
	if guardedDownPrompt ~= prompt then
		guardedDownPrompt = prompt
		table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(function() syncDownQuotaPromptState(prompt) end))
		table.insert(connections, prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
			if string.find(string.upper(tostring(prompt.ActionText or "")), "FILL QUOTA", 1, true) and prompt.Enabled then prompt.Enabled = false end
		end))
	end
end

local function lookAtBackAndDown()
	local hrp = getHRP(); if not hrp then return end
	local back = getBack()
	local bp = back and getWorldPosition(back)
	if bp then
		local flat = Vector3.new(bp.X, hrp.Position.Y, bp.Z)
		if (flat - hrp.Position).Magnitude >= 0.05 then hrp.CFrame = CFrame.lookAt(hrp.Position, flat) end
	end
	local cam = Workspace.CurrentCamera
	if cam then local ld = hrp.CFrame.LookVector; cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + Vector3.new(ld.X * 0.15, -1, ld.Z * 0.15)) end
end
local function getBackOfFloorPosition(floor)
	if not floor then return nil end
	local cf, sz = getBounds(floor); if not cf then return getWorldPosition(floor) end
	local c, topY, backDir = cf.Position, cf.Position.Y + (sz.Y * 0.5), -cf.LookVector
	local exitFolder = getExit()
	local ep = exitFolder and getWorldPosition(exitFolder)
	if ep then local away = Vector3.new(c.X - ep.X, 0, c.Z - ep.Z); if away.Magnitude > 0.1 then backDir = away.Unit end end
	local sideDir = backDir:Cross(Vector3.yAxis); sideDir = sideDir.Magnitude > 0.001 and sideDir.Unit or cf.RightVector
	local depth = math.abs(cf.RightVector:Dot(backDir)) * sz.X + math.abs(cf.LookVector:Dot(backDir)) * sz.Z
	local width = math.abs(cf.RightVector:Dot(sideDir)) * sz.X + math.abs(cf.LookVector:Dot(sideDir)) * sz.Z
	dropCounter += 1
	local dp = c + (backDir * math.max(2.0, depth * TIMING.BACK_OF_LIFT_RATIO)) + (sideDir * (((dropCounter % 3) - 1) * math.min(2.2, width * 0.22)))
	return Vector3.new(dp.X, topY, dp.Z)
end
local function getSafeDownStandPosition(down)
	local dp = getWorldPosition(down); if not dp then return nil, nil end
	local floor = getFloor(); if not floor then return dp, dp end
	local cf, sz = getBounds(floor)
	if not cf then
		local fp = getWorldPosition(floor) or dp
		local inv = Vector3.new(fp.X - dp.X, 0, fp.Z - dp.Z)
		return dp + (inv.Magnitude > 0.05 and inv.Unit or Vector3.zero) * TIMING.DOWN_WALL_STANDOFF, dp
	end
	local c, topY = cf.Position, cf.Position.Y + (sz.Y * 0.5)
	local inv = Vector3.new(c.X - dp.X, 0, c.Z - dp.Z)
	local sp = inv.Magnitude > 0.05 and (Vector3.new(dp.X, topY, dp.Z) + inv.Unit * math.min(TIMING.DOWN_WALL_STANDOFF, inv.Magnitude)) or Vector3.new(c.X, topY, c.Z)
	local loc = cf:PointToObjectSpace(sp)
	local hx, hz = math.max(0.5, (sz.X * 0.5) - 2.2), math.max(0.5, (sz.Z * 0.5) - 2.2)
	local sw = cf:PointToWorldSpace(Vector3.new(math.clamp(loc.X, -hx, hx), loc.Y, math.clamp(loc.Z, -hz, hz)))
	return Vector3.new(sw.X, topY, sw.Z), dp
end
local function isNearFloor(item, floor)
	if not floor then return false end
	local ip = getWorldPosition(item)
	local cf, sz = getBounds(floor)
	if not ip or not cf or not sz then return false end
	local loc = cf:PointToObjectSpace(ip)
	local hx = math.max(0.5, (sz.X * 0.5) - 0.5)
	local hz = math.max(0.5, (sz.Z * 0.5) - 0.5)
	return math.abs(loc.X) <= hx and math.abs(loc.Z) <= hz and loc.Y >= -2 and loc.Y <= 12
end
local function getItemValue(item)
	local v = item:GetAttribute("Value")
	return typeof(v) == "number" and v or (typeof(v) == "string" and tonumber(v) or 0)
end
local function getItemSlots(item)
	local attr = item:GetAttribute("Slots")
	if typeof(attr) == "number" and attr > 0 then return attr end
	local name = tostring(item.Name or "")
	if SCRAP_SLOTS[name] then return SCRAP_SLOTS[name] end
	local stripped = string.gsub(name, "^%a+%s+", "")
	return SCRAP_SLOTS[stripped] or 1
end
local function getSortedPickups(folder)
	local list = {}
	for _, it in ipairs(folder:GetChildren()) do if it:IsA("Model") or it:IsA("BasePart") then table.insert(list, it) end end
	table.sort(list, function(a, b) return getItemValue(a) > getItemValue(b) end)
	return list
end
local function getPickupRarityColor(item)
	local r = item:GetAttribute("Rarity")
	if typeof(r) == "string" then
		local l = string.lower(r)
		if l == "golden" then return ESP_COLORS.ITEM_GOLD elseif l == "rainbow" then return ESP_COLORS.ITEM_MAGENTA end
	end
	return ESP_COLORS.ITEM_GREEN
end

local function findAdorneePart(inst)
	if inst:IsA("BasePart") then return inst end
	if inst:IsA("Model") then return inst:FindFirstChild("Head") or inst:FindFirstChild("HumanoidRootPart") or inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true) end
	return inst:FindFirstChildWhichIsA("BasePart", true)
end
local function resolveRenderableAdornee(t)
	if not t or not t.Parent then return nil end
	if t:IsA("Model") or t:IsA("BasePart") then
		if t:IsA("Model") and not t:FindFirstChildWhichIsA("BasePart", true) then return nil end
		return t
	end
	local sm = t:FindFirstChildWhichIsA("Model", true)
	if sm and sm:FindFirstChildWhichIsA("BasePart", true) then return sm end
	return t:FindFirstChildWhichIsA("BasePart", true)
end
local function buildBodyChams(root, color)
	local chams = {}
	local function add(p)
		if not p:IsA("BasePart") or p.Transparency >= 0.95 then return end
		local ln = string.lower(p.Name)
		if ln == "humanoidrootpart" or ln == "hitbox" or ln == "root" then return end
		local box = Instance.new("BoxHandleAdornment")
		box.Name, box.Adornee, box.AlwaysOnTop, box.ZIndex, box.Size, box.Color3, box.Transparency, box.Parent = "dudeDX_CatCham", p, true, 10, p.Size, color, 0.55, UI.screenGui or p
		table.insert(chams, box)
	end
	add(root); for _, d in ipairs(root:GetDescendants()) do add(d) end
	return #chams > 0 and chams or nil
end
local function createGenericESP(target, category, color, labelText, hasValue, forceChams)
	if not running or isLobby or not Config.EspMaster or not target or not target.Parent then return end
	local adorneeObj = resolveRenderableAdornee(target); if not adorneeObj then return end
	local ex = espObjects[target]
	if ex then
		if ex.category ~= category then
			removeESPFor(target)
		else
			if ex.highlight then ex.highlight.Adornee, ex.highlight.FillColor, ex.highlight.OutlineColor = adorneeObj, color, color end
			if ex.textLabel then ex.textLabel.Text, ex.textLabel.TextColor3 = labelText, color end
			clearChams(ex)
			if forceChams then ex.chams = buildBodyChams(adorneeObj, color) end
			return
		end
	end
	local ap = findAdorneePart(adorneeObj); if not ap then return end
	local hl = Instance.new("Highlight")
	hl.Name, hl.Adornee, hl.DepthMode, hl.FillColor, hl.FillTransparency, hl.OutlineColor, hl.OutlineTransparency, hl.Enabled, hl.Parent = "dudeDX_ESP_" .. category, adorneeObj, Enum.HighlightDepthMode.AlwaysOnTop, color, 0.5, color, 0, true, UI.screenGui or adorneeObj
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Adornee, bb.Size, bb.StudsOffset, bb.AlwaysOnTop, bb.MaxDistance, bb.Parent = "dudeDX_Tag_" .. category, ap, UDim2.new(0, 160, 0, hasValue and 36 or 22), Vector3.new(0, 2.3, 0), true, 600, UI.screenGui or ap
	local txt = Instance.new("TextLabel")
	txt.Size, txt.BackgroundTransparency, txt.Font, txt.TextSize, txt.TextColor3, txt.TextStrokeTransparency, txt.TextStrokeColor3, txt.Text, txt.Parent = UDim2.new(1, 0, 1, 0), 1, Enum.Font.GothamBold, 12, color, 0.25, Color3.fromRGB(0, 0, 0), labelText, bb
	local data = { category = category, highlight = hl, billboard = bb, textLabel = txt, chams = forceChams and buildBodyChams(adorneeObj, color) or nil, conns = {} }
	if hasValue then
		local function upd()
			if not target or not target.Parent or not espObjects[target] then return end
			local c = getPickupRarityColor(target); hl.FillColor, hl.OutlineColor, txt.TextColor3 = c, c, c
			txt.Text = string.format("%s\n$%s", target.Name, tostring(getItemValue(target)))
		end
		table.insert(data.conns, target:GetAttributeChangedSignal("Rarity"):Connect(upd))
		table.insert(data.conns, target:GetAttributeChangedSignal("Value"):Connect(upd))
	end
	table.insert(data.conns, target.AncestryChanged:Connect(function(_, p) if not p then removeESPFor(target) end end))
	espObjects[target] = data
end

local function attachItemESP(it) if Config.EspMaster and Config.ViewItems then createGenericESP(it, "Items", getPickupRarityColor(it), string.format("%s\n$%s", it.Name, tostring(getItemValue(it))), true) end end
local function attachLuckyBlockESP(b) if Config.EspMaster and Config.ViewLuckyBlocks then createGenericESP(b, "LuckyBlocks", ESP_COLORS.LUCKY_CYAN, b.Name, false) end end
local function getCatBodyAdornee(cat)
	if not cat or not cat.Parent then return nil end
	local ref = ReplicatedStorage:FindFirstChild("Cat")
	if ref then
		local function fm(n)
			local m = cat:FindFirstChild(n, true)
			return (m and m:IsA("BasePart")) and ((m.Parent and m.Parent:IsA("Model") and m.Parent ~= Workspace) and m.Parent or m) or nil
		end
		if ref:IsA("Model") and ref.PrimaryPart then local m = fm(ref.PrimaryPart.Name); if m then return m end end
		for _, d in ipairs(ref:GetDescendants()) do if d:IsA("BasePart") then local m = fm(d.Name); if m then return m end end end
	end
	return resolveRenderableAdornee(cat)
end
local function retryAttachESP(entry, flagKey, resolverFn, cat, col, chams)
	task.spawn(function()
		for _ = 1, 15 do
			task.wait(0.1)
			if not running or isLobby or not Config.EspMaster or not Config[flagKey] or not entry.Parent then return end
			local t, n = resolverFn(entry)
			if t then createGenericESP(t, cat, col, n or entry.Name, false, chams); return end
		end
	end)
end
local function attachCatESP(cat)
	if not Config.EspMaster or not Config.ViewCats or not cat or not cat.Parent then return end
	local b = getCatBodyAdornee(cat)
	if b then createGenericESP(b, "Cats", ESP_COLORS.CAT_WHITE, cat.Name, false, true) else retryAttachESP(cat, "ViewCats", getCatBodyAdornee, "Cats", ESP_COLORS.CAT_WHITE, true) end
end
local function resolveAnomalyBodyAndName(t)
	if t:IsA("Model") then
		local i = t:FindFirstChildWhichIsA("Model")
		if i and i:FindFirstChildWhichIsA("BasePart", true) then return i, i.Name end
		if t:FindFirstChildWhichIsA("BasePart", true) then return t, t.Name end
		return nil, t.Name
	elseif t:IsA("Folder") or t:IsA("Configuration") then
		local i = t:FindFirstChildWhichIsA("Model", true)
		if i and i:FindFirstChildWhichIsA("BasePart", true) then return i, i.Name end
		local p = t:FindFirstChildWhichIsA("BasePart", true)
		return p, p and p.Name or t.Name
	elseif t:IsA("BasePart") then
		return t, t.Name
	end
	return nil, t.Name
end
local function isExcludedAnomaly(inst)
	if not inst or not inst.Parent then return true end
	return IGNORED_ANOMALY_NAMES[string.lower(inst.Name)] or isInsideFolderNamed(inst, "Lead") or isInsideFolderNamed(inst, "Reflection") or false
end
local function attachAnomalyVisualESP(entry)
	if not Config.EspMaster or not Config.ViewAnomalies or isAnyPlayerObject(entry) or isExcludedAnomaly(entry) then return end
	local b, n = resolveAnomalyBodyAndName(entry)
	if b then createGenericESP(b, "Anomalies", ESP_COLORS.ANOMALY_RED, n, false) else retryAttachESP(entry, "ViewAnomalies", resolveAnomalyBodyAndName, "Anomalies", ESP_COLORS.ANOMALY_RED, false) end
end
local function attachPlayerESP(plr, char)
	if Config.EspMaster and Config.ViewPlayers and plr and plr ~= player and char then createGenericESP(char, "Players", ESP_COLORS.PLAYER_BLUE, plr.DisplayName or plr.Name, false) end
end
local function hookEspFolder(folder, fn)
	if not folder or hookedEspFolders[folder] then return end
	hookedEspFolders[folder] = true
	table.insert(connections, folder.ChildAdded:Connect(function(ch) if running and not isLobby and Config.EspMaster then task.defer(fn, ch) end end))
end
local function isBackroomsTheme()
	local map = Workspace:FindFirstChild("Map")
	local th = map and map:GetAttribute("Theme")
	return typeof(th) == "string" and string.lower(th) == "backrooms"
end
local function scanBackroomsMonster()
	if not running or isLobby or not Config.EspMaster or not Config.ViewAnomalies then return end
	local m = Workspace:FindFirstChild("Monster")
	if not m then return end
	local backrooms = isBackroomsTheme()
	for inst, d in pairs(espObjects) do
		if inst ~= m and inst:IsDescendantOf(m) and d.category == "Anomalies" then removeESPFor(inst) end
	end
	createGenericESP(m, "Anomalies", ESP_COLORS.ANOMALY_RED, m.Name, false, backrooms)
end
local function hookBackroomsMapAndMonster()
	local map, m = Workspace:FindFirstChild("Map"), Workspace:FindFirstChild("Monster")
	if map and not hookedEspFolders[map] then
		hookedEspFolders[map] = true
		table.insert(connections, map:GetAttributeChangedSignal("Theme"):Connect(function()
			if running and not isLobby then scanBackroomsMonster(); refreshESP() end
		end))
	end
	if m and not hookedEspFolders[m] then
		hookedEspFolders[m] = true
		table.insert(connections, m.DescendantAdded:Connect(function(d)
			if running and not isLobby and Config.EspMaster and Config.ViewAnomalies and (d:IsA("BasePart") or d:IsA("Model")) then
				task.defer(scanBackroomsMonster)
			end
		end))
	end
end
local function isIgnoredAnomalySubModel(inst)
	if isExcludedAnomaly(inst) or (isInsideFolderNamed(inst, "Monster") and not isBackroomsTheme()) then return true end
	local c = inst.Parent
	while c and c ~= Workspace do
		if espObjects[c] and espObjects[c].category == "Anomalies" then return true end
		c = c.Parent
	end
	return false
end
local function refreshFolderESP(enabled, fname, cat, fn)
	if not enabled then clearESPByCategory(cat); return end
	local f = Workspace:FindFirstChild(fname)
	if f then hookEspFolder(f, fn); for _, ch in ipairs(f:GetChildren()) do fn(ch) end end
end

refreshESP = function()
	if isLobby or not Config.EspMaster then clearESPByCategory(nil); return end
	refreshFolderESP(Config.ViewItems, "Pickups", "Items", attachItemESP)
	refreshFolderESP(Config.ViewLuckyBlocks, "LuckyBlocks", "LuckyBlocks", attachLuckyBlockESP)
	refreshFolderESP(Config.ViewCats, "Cats", "Cats", attachCatESP)
	if Config.ViewAnomalies then
		hookBackroomsMapAndMonster(); scanBackroomsMonster()
		local av = Workspace:FindFirstChild("AnomalyVisuals")
		if av then hookEspFolder(av, attachAnomalyVisualESP); for _, ch in ipairs(av:GetChildren()) do attachAnomalyVisualESP(ch) end end
		for _, inst in ipairs(Workspace:GetDescendants()) do
			if inst:IsA("Folder") and inst.Name == "AnomalyVisuals" then
				hookEspFolder(inst, attachAnomalyVisualESP); for _, ch in ipairs(inst:GetChildren()) do attachAnomalyVisualESP(ch) end
			elseif (inst:IsA("Model") or inst:IsA("BasePart")) and not isInsideFolderNamed(inst, "AnomalyVisuals") and not isInsideFolderNamed(inst, "Anomalies") and not isIgnoredAnomalySubModel(inst) then
				if inst.Name == "Monster" then createGenericESP(inst, "Anomalies", ESP_COLORS.ANOMALY_RED, inst.Name, false, isBackroomsTheme())
				elseif isUnknownHumanoidModel(inst) then createGenericESP(inst, "Anomalies", ESP_COLORS.ANOMALY_RED, inst.Name, false) end
			end
		end
	else
		clearESPByCategory("Anomalies")
	end
	if Config.ViewPlayers then
		for _, plr in ipairs(Players:GetPlayers()) do if plr ~= player and plr.Character then attachPlayerESP(plr, plr.Character) end end
	else
		clearESPByCategory("Players")
	end
end

local function registerPlayer(plr)
	if plr.Character then
		playerCharacters[plr.Character] = plr; removeESPFor(plr.Character)
		if not isLobby and Config.EspMaster and Config.ViewPlayers and plr ~= player then task.defer(attachPlayerESP, plr, plr.Character) end
	end
	table.insert(connections, plr.CharacterAdded:Connect(function(ch)
		playerCharacters[ch] = plr; removeESPFor(ch)
		if not isLobby and Config.EspMaster and Config.ViewPlayers and plr ~= player then
			task.wait(0.1)
			if running and ch.Parent then attachPlayerESP(plr, ch) end
		end
	end))
	table.insert(connections, plr.CharacterRemoving:Connect(function(ch) playerCharacters[ch] = nil; removeESPFor(ch) end))
end
local function initPlayerTracking()
	for _, plr in ipairs(Players:GetPlayers()) do registerPlayer(plr) end
	table.insert(connections, Players.PlayerAdded:Connect(registerPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(function(plr)
		for ch, owner in pairs(playerCharacters) do if owner == plr then playerCharacters[ch] = nil; removeESPFor(ch) end end
	end))
end

local function fireRemoteSafe(rem, fired)
	if not rem or (fired and fired[rem]) then return end
	if fired then fired[rem] = true end
	if rem:IsA("RemoteEvent") then pcall(function() rem:FireServer() end)
	elseif rem:IsA("RemoteFunction") then task.spawn(function() pcall(function() rem:InvokeServer() end) end) end
end
local function triggerReturnToLobby()
	local rem = getRemotes(nil)
	if rem then
		local fired = {}
		for _, n in ipairs(LOBBY_REMOTE_NAMES) do fireRemoteSafe(rem:FindFirstChild(n), fired) end
		for _, ch in ipairs(rem:GetChildren()) do if hasAnyToken(string.lower(ch.Name), LOBBY_KEYWORDS) then fireRemoteSafe(ch, fired) end end
	end
	local pg = player:FindFirstChild("PlayerGui")
	if pg and firesignal then
		for _, d in ipairs(pg:GetDescendants()) do
			if d:IsA("TextButton") or d:IsA("ImageButton") then
				if hasAnyToken(string.lower(d.Name), LOBBY_KEYWORDS) or hasAnyToken(d:IsA("TextButton") and string.lower(d.Text or "") or "", LOBBY_KEYWORDS) then
					pcall(firesignal, d.MouseButton1Click); pcall(firesignal, d.Activated)
				end
			end
		end
	end
	pcall(function() TeleportService:Teleport(C.RETURN_PLACE_ID, player) end)
end
local function handleResultsEventFired()
	if not running or isLobby or not Config.AutoPlay or handlingResults then return end
	handlingResults = true; scheduleTeleportReExecution(true)
	task.spawn(function()
		if Config.AutoRestart then
			setStatus("Results fired → firing PlayAgain..."); task.wait(0.2)
			local pa = getRemotes(nil); pa = pa and pa:FindFirstChild("PlayAgain")
			if pa and pa:IsA("RemoteEvent") then pcall(function() pa:FireServer() end); setStatus("Fired PlayAgain!")
			else setStatus("Remotes.PlayAgain not found!") end
			task.wait(2.0)
		else
			setStatus("Results fired → returning to lobby..."); task.wait(0.2); triggerReturnToLobby(); task.wait(1.0)
			if running and not isLobby and not Config.AutoRestart then triggerReturnToLobby() end
			task.wait(2.5)
		end
		handlingResults = false
	end)
end

local function findProximityPrompt(inst) return inst:FindFirstChildWhichIsA("ProximityPrompt", true) end

local function isQuotaMetByPrompt()
	local down = getDown()
	local prompt = down and findProximityPrompt(down)
	if not prompt then return false end
	local txt = string.upper(tostring(prompt.ActionText or ""))
	if string.find(txt, "FILL QUOTA", 1, true) then return false end
	return txt == "GO DOWN"
end

local function countHeldItems()
	local n, ch, bp = 0, player.Character, player:FindFirstChild("Backpack")
	if ch then for _, c in ipairs(ch:GetChildren()) do if c:IsA("Tool") or c:GetAttribute("Value") ~= nil or c:GetAttribute("Rarity") ~= nil then n += 1 end end end
	if bp then for _, c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then n += 1 end end end
	return n
end
local function isItemPickedUp(item, folder)
	return (not item or not item.Parent) or (folder and not item:IsDescendantOf(folder)) or (player.Character and item:IsDescendantOf(player.Character)) or false
end
local function tryPickup(item, folder)
	task.wait(TIMING.PRE_INTERACT_WAIT)
	for attempt = 1, 2 do
		if not running or state ~= "farm" or not Config.AutoPlay or handsFull or isItemPickedUp(item, folder) then return isItemPickedUp(item, folder) end
		local prompt = findProximityPrompt(item)
		local fp = (prompt and prompt.Parent and getWorldPosition(prompt.Parent)) or getWorldPosition(item)
		local hrp = getHRP()
		if hrp and fp then
			if (hrp.Position - fp).Magnitude > 6 then hrp.CFrame = CFrame.new(fp + Vector3.new(0, 2.5, 0)); hrp.AssemblyLinearVelocity = Vector3.zero; task.wait(0.03) end
			lookAt(fp)
		end
		if prompt and fireproximityprompt then
			local ws = os.clock(); while not prompt.Enabled and (os.clock() - ws) < 0.25 do task.wait(0.03) end
			local hold = prompt.HoldDuration or 0; fireproximityprompt(prompt)
			if hold > 0 then task.wait(hold + 0.02) else task.wait(0.03) end
		else
			VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game); task.wait(TIMING.HOLD_E_SECONDS); VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
		end
		local dl = os.clock() + 0.14
		while os.clock() < dl do if handsFull or isItemPickedUp(item, folder) then return isItemPickedUp(item, folder) end; task.wait(0.02) end
		if attempt == 1 then task.wait(0.03) end
	end
	return isItemPickedUp(item, folder)
end

local function fireDropOnce()
	if not (cachedDropRemote and cachedDropRemote.Parent) then
		local rem = getRemotes(nil)
		local d = rem and rem:FindFirstChild("Drop")
		if d and d:IsA("RemoteEvent") then cachedDropRemote = d end
	end
	if cachedDropRemote then cachedDropRemote:FireServer(); return end
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Q, false, game); task.wait(0.02); VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Q, false, game)
end
local function dropAllAtBackOfLift(floor)
	local bpPos = getBackOfFloorPosition(floor)
	if bpPos then
		teleportToPos(bpPos, nil)
		local hrp = getHRP()
		if hrp then hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end
		task.wait(0.05)
		lookAtBackAndDown()
		task.wait(TIMING.DROP_SETTLE_DELAY)
	end
	local attempts, maxAtt = 0, getMaxSlots() + 8
	while running and Config.AutoPlay and attempts < maxAtt do
		local ch = player.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if ch and not ch:FindFirstChildWhichIsA("Tool") then
			local bp = player:FindFirstChild("Backpack")
			local nt = bp and bp:FindFirstChildWhichIsA("Tool")
			if not nt then break end
			if hum then hum:EquipTool(nt); task.wait(0.06) end
		end
		if countHeldItems() == 0 then break end
		local hrp = getHRP()
		if hrp then hrp.AssemblyLinearVelocity = Vector3.zero end
		attempts += 1
		lookAtBackAndDown()
		fireDropOnce()
		task.wait(TIMING.POST_DROP_SETTLE + 0.05)
	end
	return countHeldItems() == 0
end
local function flushHeldItemBeforeVote() if running and Config.AutoPlay and countHeldItems() > 0 then dropAllAtBackOfLift(getFloor()) end end
local function stopVoteHold() cancelThread("voteHold"); VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game) end

local function startVoteHold()
	stopVoteHold(); if not Config.AutoPlay then return end
	Threads.voteHold = task.spawn(function()
		flushHeldItemBeforeVote(); if not running or state ~= "vote" or not Config.AutoPlay then return end
		local down = getDown(); if not down then state = "farm"; return end
		local sp, dp = getSafeDownStandPosition(down)
		if sp and dp then teleportToPos(sp, dp) else teleportTo(down, true) end
		task.wait(0.05)
		if running and state == "vote" and Config.AutoPlay then
			local ip = findProximityPrompt(down)
			if ip and string.find(string.upper(tostring(ip.ActionText or "")), "FILL QUOTA", 1, true) then
				state = "farm"; stopVoteHold(); setStatus("Quota not met yet — resuming farm"); return
			end
			if ip and ip.Enabled then
				if fireproximityprompt then fireproximityprompt(ip) else VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game) end
			end
		end
		while running and state == "vote" and Config.AutoPlay do
			down = getDown(); if not down then state = "farm"; break end
			local p = findProximityPrompt(down)
			if p and string.find(string.upper(tostring(p.ActionText or "")), "FILL QUOTA", 1, true) then
				state = "farm"; stopVoteHold(); setStatus("Quota not met yet — resuming farm"); break
			end
			local ss, cdp = getSafeDownStandPosition(down); local hrp = getHRP()
			if hrp and ss and cdp then
				if Vector2.new(hrp.Position.X - ss.X, hrp.Position.Z - ss.Z).Magnitude > 3.5 or (hrp.Position - cdp).Magnitude > 8 then
					teleportToPos(ss, cdp); task.wait(0.05)
				else lookAt(cdp) end
			end
			if p and fireproximityprompt then
				if p.Enabled then
					fireproximityprompt(p)
					task.wait(math.max(p.HoldDuration or 0, 0.25) + 0.05)
				else
					task.wait(0.1)
				end
			else
				VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
				task.wait(0.25)
			end
		end
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	end)
end
local function startDoorWatch()
	cancelThread("doorWatch")
	Threads.doorWatch = task.spawn(function()
		local ex = getExit(); local dL, dR = ex and ex:FindFirstChild("DoorL"), ex and ex:FindFirstChild("DoorR")
		if not dL and not dR then state = "farm"; return end
		local bL, bR = dL and dL.Position, dR and dR.Position
		while running and state == "waitDoors" do
			if (dL and dL.Parent and bL and (dL.Position - bL).Magnitude >= TIMING.DOOR_MOVE_THRESHOLD)
				or (dR and dR.Parent and bR and (dR.Position - bR).Magnitude >= TIMING.DOOR_MOVE_THRESHOLD) then
				state = "farm"; break
			end
			task.wait(0.05)
		end
	end)
end
local function startEscapeWatch()
	cancelThread("escapeWatch"); cancelThread("doorWatch"); stopVoteHold(); if not Config.AutoPlay then return end
	Threads.escapeWatch = task.spawn(function()
		local dl = os.clock() + 10
		while running and state == "escape" and Config.AutoPlay and os.clock() < dl do
			local l = getLanding()
			if l then
				task.wait(0.15); if not running or state ~= "escape" or not Config.AutoPlay then return end
				teleportTo(l, true); task.wait(0.1)
				if running and state == "escape" and Config.AutoPlay and l.Parent then teleportTo(l, true) end
				return
			end
			task.wait(0.05)
		end
	end)
end

local function initInGameSystems()
	initPlayerTracking(); initMicrotransactionRemoval(); purgeLiftRacks(); guardDownQuotaPrompt()
	table.insert(connections, Workspace.DescendantAdded:Connect(function(inst)
		if not running then return end
		if inst.Parent == Workspace and (inst.Name == "Map" or inst.Name == "Monster") then
			task.defer(function()
				hookBackroomsMapAndMonster()
				if inst.Name == "Monster" then scanBackroomsMonster() end
			end)
		end
		if inst.Name == "FlameRack" or inst.Name == "RevolverRack" then
			local lift = getLift(); if lift and inst:IsDescendantOf(lift) then task.defer(destroySafe, inst); return end
		end
		if not Config.EspMaster then return end
		if Config.ViewLuckyBlocks and inst.Name == "LuckyBlocks" then hookEspFolder(inst, attachLuckyBlockESP)
		elseif Config.ViewCats and inst.Name == "Cats" then hookEspFolder(inst, attachCatESP)
		elseif Config.ViewItems and inst.Name == "Pickups" then hookEspFolder(inst, attachItemESP)
		elseif Config.ViewAnomalies then
			if inst.Name == "AnomalyVisuals" and inst:IsA("Folder") then
				hookEspFolder(inst, attachAnomalyVisualESP); for _, ch in ipairs(inst:GetChildren()) do task.defer(attachAnomalyVisualESP, ch) end
			elseif isInsideFolderNamed(inst, "AnomalyVisuals") and inst.Parent and inst.Parent.Name == "AnomalyVisuals" then
				task.defer(attachAnomalyVisualESP, inst)
			elseif not isInsideFolderNamed(inst, "AnomalyVisuals") and not isInsideFolderNamed(inst, "Anomalies") and not isIgnoredAnomalySubModel(inst) then
				if inst.Name == "Monster" and (inst:IsA("Model") or inst:IsA("BasePart")) then
					task.defer(createGenericESP, inst, "Anomalies", ESP_COLORS.ANOMALY_RED, inst.Name, false, isBackroomsTheme())
				elseif inst:IsA("Humanoid") and inst.Parent and inst.Parent:IsA("Model") then
					task.defer(function()
						if running and not isLobby and Config.EspMaster and Config.ViewAnomalies and not isIgnoredAnomalySubModel(inst.Parent) and isUnknownHumanoidModel(inst.Parent) then
							createGenericESP(inst.Parent, "Anomalies", ESP_COLORS.ANOMALY_RED, inst.Parent.Name, false)
						end
					end)
				elseif isUnknownHumanoidModel(inst) then
					task.defer(createGenericESP, inst, "Anomalies", ESP_COLORS.ANOMALY_RED, inst.Name, false)
				end
			end
		end
	end))

	Threads.cleanup = task.spawn(function()
		while running do
			purgeLiftRacks(); guardDownQuotaPrompt()
			for ch, owner in pairs(playerCharacters) do if not ch.Parent or not owner or owner.Parent ~= Players then playerCharacters[ch] = nil end end
			task.wait(TIMING.CLEANUP_INTERVAL)
		end
	end)

	local rem = getRemotes(10)
	if rem then
		local rr = rem:FindFirstChild("Results") or rem:WaitForChild("Results", 10)
		if rr and rr:IsA("RemoteEvent") then table.insert(connections, rr.OnClientEvent:Connect(handleResultsEventFired)) end
		local toast = rem:FindFirstChild("Toast") or rem:WaitForChild("Toast", 10)
		if toast and toast:IsA("RemoteEvent") then
			table.insert(connections, toast.OnClientEvent:Connect(function(msg)
				if typeof(msg) ~= "string" then if typeof(msg) == "table" then msg = msg.message or msg.text or msg.msg or msg[1] end; if typeof(msg) ~= "string" then return end end
				if string.find(msg, "The way out", 1, true) or string.find(msg, "Up the stairs", 1, true) then state = "escape"; startEscapeWatch()
				elseif string.find(msg, "Quota met", 1, true) then state = "vote"; cancelThread("doorWatch"); startVoteHold()
				elseif string.find(msg, "Your hands are full", 1, true) or (state == "farm" and msg == "Bad") then handsFull = true; setStatus("Hands full — returning to lift!")
				elseif string.find(msg, "Not enough in the lift, it stays.", 1, true) or msg == "Bad" then stopVoteHold(); state = "farm"; setStatus("Not enough in lift — grabbing another item!")
				elseif string.find(msg, "Vote passed", 1, true) then state = "waitSold"; stopVoteHold()
				elseif string.find(msg, "Sold", 1, true) and string.find(msg, "coins to everyone", 1, true) then state = "waitDoors"; stopVoteHold(); startDoorWatch() end
			end))
		end
	end

	refreshESP()
	if Config.Fullbright then enableFullbright() end
	if Config.InfiniteStamina then enableInfiniteStamina() end

	Threads.main = task.spawn(function()
		local pickups = Workspace:WaitForChild("Pickups", 10); if not pickups then return end
		hookEspFolder(pickups, attachItemESP)
		if Config.EspMaster and Config.ViewItems then for _, it in ipairs(pickups:GetChildren()) do attachItemESP(it) end end
		while running do
			if Config.AutoPlay then
				if (state == "waitDoors" or state == "waitSold") and not isQuotaMetByPrompt() then
					state = "farm"
				end
				if state == "farm" then
					if isQuotaMetByPrompt() then
						state = "vote"
						cancelThread("doorWatch")
						startVoteHold()
					else
						local waiting, sec = isBuyCountdownActive()
						if waiting then
							setStatus("Waiting for round start (" .. tostring(sec) .. "s)..."); task.wait(0.25)
						else
							handsFull = false
							local floor, maxSlots, grabbed = getFloor(), getMaxSlots(), false
							local freeSlots = math.max(0, maxSlots - countHeldItems())
							for _, it in ipairs(getSortedPickups(pickups)) do
								if not running or state ~= "farm" or not Config.AutoPlay or handsFull or isBuyCountdownActive() or freeSlots <= 0 then break end
								if it.Parent and not isNearFloor(it, floor) then
									local needed = getItemSlots(it)
									if needed <= freeSlots and teleportTo(it, true) and tryPickup(it, pickups) then
										grabbed = true
										freeSlots = math.max(0, freeSlots - needed)
										if TIMING.POST_PICKUP_DELAY > 0 then task.wait(TIMING.POST_PICKUP_DELAY) end
									end
								end
							end
							if (handsFull or countHeldItems() > 0) and running and Config.AutoPlay then
								dropAllAtBackOfLift(floor)
								handsFull = false
							elseif not grabbed then
								task.wait(0.15)
							end
							task.wait(0.05)
						end
					end
				else
					task.wait(0.1)
				end
			else
				task.wait(0.1)
			end
		end
	end)
end

local function newUI(class, props, parent, radius)
	local inst = Instance.new(class)
	for k, v in pairs(props) do inst[k] = v end
	if radius then local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, radius); c.Parent = inst end
	inst.Parent = parent; return inst
end
local function makeDraggable(handle, frame)
	local drag, ds, sp, di
	table.insert(connections, handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or (isMobile and i.UserInputType == Enum.UserInputType.Touch) then drag, di, ds, sp = true, i, i.Position, frame.Position end
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(function(i)
		if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or (isMobile and i == di and i.UserInputType == Enum.UserInputType.Touch)) then
			local d = i.Position - ds; frame.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or (isMobile and i == di) then drag, di = false, nil end
	end))
end

local function createGUI()
	local parentGui = (gethui and gethui()) or CoreGui or player:WaitForChild("PlayerGui")
	destroySafe(parentGui:FindFirstChild("TellATrustedAdult_dudeDX"))
	local sg = newUI("ScreenGui", { Name = "TellATrustedAdult_dudeDX", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2147483647, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, parentGui)
	UI.screenGui = sg

	if not isMobile then
		UI.modalUnlocker = newUI("TextButton", { Name = "MouseUnlocker", Size = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, Text = "", Modal = true, Visible = (not isLobby) and guiVisible }, sg)
		UI.topCursor = newUI("ImageLabel", { Name = "ForceRobloxCursor", Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Image = "rbxasset://textures/Cursors/KeyboardMouse/ArrowFarCursor.png", ZIndex = 999999, Active = false, Visible = (not isLobby) and guiVisible }, sg)
	else
		local ob = newUI("TextButton", { Name = "MobileOpenGuiButton", Size = UDim2.new(0, 108, 0, 34), Position = UDim2.new(0, 16, 0.5, -17), BackgroundColor3 = Color3.fromRGB(30, 33, 42), Font = Enum.Font.GothamBold, Text = "Open GUI", TextColor3 = Color3.fromRGB(235, 240, 250), TextSize = 12, ZIndex = 500, Visible = not guiVisible }, sg, 8)
		newUI("UIStroke", { Color = Color3.fromRGB(62, 110, 195), Thickness = 1.5 }, ob); makeDraggable(ob, ob); ob.MouseButton1Click:Connect(function() setGuiVisible(true) end); UI.mobileOpenBtn = ob
		local nb = newUI("TextButton", { Name = "MobileNoclipHudButton", Size = UDim2.new(0, 116, 0, 36), Position = UDim2.new(1, -134, 0.42, 0), BackgroundColor3 = Color3.fromRGB(45, 50, 64), Font = Enum.Font.GothamBold, Text = "Noclip: OFF", TextColor3 = Color3.fromRGB(255, 255, 255), TextSize = 12, ZIndex = 500, Visible = Config.NoclipEnabled }, sg, 8)
		newUI("UIStroke", { Color = Color3.fromRGB(80, 90, 115), Thickness = 1.5 }, nb); makeDraggable(nb, nb)
		nb.MouseButton1Click:Connect(function() if Config.NoclipEnabled then if Fun.noclipActive then disableNoclipMode(); setStatus("Noclip: OFF") else enableNoclipMode(); setStatus("Noclip: ON") end end end); UI.mobileNoclipBtn = nb
	end

	local gw, gh = isMobile and 360 or 400, isMobile and 280 or 320
	local mf = newUI("Frame", { Name = "MainFrame", Size = UDim2.new(0, gw, 0, gh), Position = UDim2.new(0.5, -math.floor(gw * 0.5), 0.5, -math.floor(gh * 0.5)), BackgroundColor3 = Color3.fromRGB(22, 24, 30), BorderSizePixel = 0, Visible = guiVisible }, sg, 8)
	newUI("UIStroke", { Color = Color3.fromRGB(52, 56, 70), Thickness = 1 }, mf); UI.mainFrame = mf
	local tb = newUI("Frame", { Name = "TopBar", Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Color3.fromRGB(30, 33, 42), BorderSizePixel = 0 }, mf, 8)
	newUI("Frame", { Size = UDim2.new(1, 0, 0, 8), Position = UDim2.new(0, 0, 1, -8), BackgroundColor3 = Color3.fromRGB(30, 33, 42), BorderSizePixel = 0 }, tb)
	newUI("TextLabel", { Size = UDim2.new(1, -70, 1, 0), Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "Tell a Trusted Adult - Script by dudeDX", TextColor3 = Color3.fromRGB(235, 238, 245), TextSize = isMobile and 11 or 13, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left }, tb)
	local minB = newUI("TextButton", { Size = UDim2.new(0, 24, 0, 24), Position = UDim2.new(1, -56, 0.5, -12), BackgroundColor3 = Color3.fromRGB(45, 49, 62), Font = Enum.Font.GothamBold, Text = "-", TextColor3 = Color3.fromRGB(220, 225, 235), TextSize = 14 }, tb, 5)
	local clsB = newUI("TextButton", { Size = UDim2.new(0, 24, 0, 24), Position = UDim2.new(1, -28, 0.5, -12), BackgroundColor3 = Color3.fromRGB(175, 52, 52), Font = Enum.Font.GothamBold, Text = "X", TextColor3 = Color3.fromRGB(255, 255, 255), TextSize = 12 }, tb, 5)
	clsB.MouseButton1Click:Connect(function() cleanup(false) end); makeDraggable(tb, mf)

	local body = newUI("Frame", { Name = "Body", Size = UDim2.new(1, 0, 1, -34), Position = UDim2.new(0, 0, 0, 34), BackgroundTransparency = 1 }, mf)
	local minimized = false
	minB.MouseButton1Click:Connect(function()
		if isMobile then setGuiVisible(false) else
			minimized = not minimized; body.Visible = not minimized
			mf.Size = minimized and UDim2.new(0, gw, 0, 34) or UDim2.new(0, gw, 0, gh); minB.Text = minimized and "+" or "-"
		end
	end)

	local tabBar = newUI("Frame", { Name = "TabBar", Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0, 8), BackgroundColor3 = Color3.fromRGB(28, 31, 39), BorderSizePixel = 0 }, body, 6)
	newUI("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center }, tabBar)
	newUI("UIPadding", { PaddingLeft = UDim.new(0, 6) }, tabBar)
	local content = newUI("Frame", { Name = "ContentArea", Size = UDim2.new(1, -20, 1, -72), Position = UDim2.new(0, 10, 0, 44), BackgroundTransparency = 1 }, body)
	local sLbl = newUI("TextLabel", { Size = UDim2.new(1, -24, 0, 20), Position = UDim2.new(0, 12, 1, -24), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = isLobby and "Status: Ready (Lobby)" or "Status: Ready (Match)", TextColor3 = Color3.fromRGB(150, 158, 175), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, body)
	UI.statusCallback = function(t) if sLbl and sLbl.Parent then sLbl.Text = "Status: " .. tostring(t) end end

	local tabs = {}
	local function addTab(name)
		local btn = newUI("TextButton", { Size = UDim2.new(0, isMobile and 80 or 88, 0, 22), BackgroundColor3 = Color3.fromRGB(45, 50, 64), Font = Enum.Font.GothamSemibold, Text = name, TextColor3 = Color3.fromRGB(230, 235, 245), TextSize = 12 }, tabBar, 5)
		local page = newUI("ScrollingFrame", { Name = name .. "Page", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, content)
		newUI("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, page)
		local function sel() for _, t in ipairs(tabs) do t.page.Visible = (t.page == page); t.btn.BackgroundColor3 = (t.page == page) and Color3.fromRGB(62, 110, 195) or Color3.fromRGB(38, 42, 54) end end
		btn.MouseButton1Click:Connect(sel); table.insert(tabs, { btn = btn, page = page }); if #tabs == 1 then sel() end; return page
	end
	local function addRow(page, txt, lsz, clips)
		local r = newUI("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Color3.fromRGB(30, 33, 42), BorderSizePixel = 0, ClipsDescendants = clips or false }, page, 6)
		newUI("TextLabel", { Size = lsz, Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamSemibold, Text = txt, TextColor3 = Color3.fromRGB(228, 232, 240), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, r)
		return r
	end
	local function addToggle(page, txt, key, onChg, locked)
		local r = addRow(page, txt, UDim2.new(1, -80, 1, 0))
		local b = newUI("TextButton", { Size = UDim2.new(0, 56, 0, 24), Position = UDim2.new(1, -66, 0.5, -12), Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Color3.fromRGB(255, 255, 255) }, r, 5)
		local function upd(v) b.Text = v and "ON" or "OFF"; b.BackgroundColor3 = locked and Color3.fromRGB(36, 122, 66) or (v and Color3.fromRGB(46, 160, 82) or Color3.fromRGB(70, 75, 90)) end
		upd(Config[key])
		if not locked then b.MouseButton1Click:Connect(function() Config[key] = not Config[key]; saveConfig(); upd(Config[key]); if onChg then onChg(Config[key]) end end) end
		return upd
	end
	local function addKeybindRow(page, txt, key)
		local r = addRow(page, txt, UDim2.new(1, -135, 1, 0))
		local b = newUI("TextButton", { Size = UDim2.new(0, 112, 0, 24), Position = UDim2.new(1, -122, 0.5, -12), BackgroundColor3 = Color3.fromRGB(45, 50, 64), Font = Enum.Font.GothamBold, Text = tostring(Config[key]), TextColor3 = Color3.fromRGB(235, 240, 250), TextSize = 11 }, r, 5)
		b.MouseButton1Click:Connect(function()
			if bindingToggleKey then return end
			bindingToggleKey = true; b.Text, b.BackgroundColor3 = "[Press a key...]", Color3.fromRGB(62, 110, 195)
			local cc; cc = UserInputService.InputBegan:Connect(function(inp)
				if inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
				local kc = inp.KeyCode
				if kc ~= Enum.KeyCode.Unknown and kc ~= C.KILL_KEY and kc ~= C.NOCLIP_KEY then Config[key] = kc.Name; saveConfig(); b.Text = kc.Name; setStatus("GUI toggle key set to " .. kc.Name)
				else b.Text = tostring(Config[key]); setStatus(kc == C.KILL_KEY and "Delete is reserved for wiping the script" or "G is reserved for Noclip toggle") end
				b.BackgroundColor3 = Color3.fromRGB(45, 50, 64); disconnectConn(cc); task.defer(function() bindingToggleKey = false end)
			end)
			table.insert(connections, cc)
		end)
	end
	local function addMultiSelectDropdown(page, txt, opts, key)
		local cont = addRow(page, txt, UDim2.new(0.46, -12, 0, 36), true)
		local db = newUI("TextButton", { Size = UDim2.new(0.52, -10, 0, 24), Position = UDim2.new(0.48, 0, 0, 6), BackgroundColor3 = Color3.fromRGB(44, 49, 62), Font = Enum.Font.GothamSemibold, Text = formatChosenClassesSummary() .. "  v", TextColor3 = Color3.fromRGB(235, 240, 250), TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd }, cont, 5)
		local listFrame = newUI("ScrollingFrame", {
			Size = UDim2.new(0.52, -10, 0, 156),
			Position = UDim2.new(0.48, 0, 0, 34),
			BackgroundColor3 = Color3.fromRGB(24, 27, 34),
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false,
		}, cont, 5)
		newUI("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
		newUI("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 4) }, listFrame)

		local open, btns = false, {}
		local function ref()
			db.Text = formatChosenClassesSummary() .. (open and "  ^" or "  v")
			for _, it in ipairs(btns) do
				local s = Config[key][it.opt] == true
				it.btn.Text = (s and "[✓] " or "[  ] ") .. it.opt
				it.btn.BackgroundColor3 = s and Color3.fromRGB(46, 130, 76) or Color3.fromRGB(38, 43, 56)
				it.btn.TextColor3 = s and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(210, 216, 230)
			end
		end
		for _, opt in ipairs(opts) do
			local ob = newUI("TextButton", { Size = UDim2.new(1, 0, 0, 24), Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, listFrame, 4)
			newUI("UIPadding", { PaddingLeft = UDim.new(0, 8) }, ob)
			ob.MouseButton1Click:Connect(function()
				Config[key][opt] = not (Config[key][opt] == true)
				saveConfig()
				ref()
				setStatus("Target classes: " .. formatChosenClassesSummary())
			end)
			table.insert(btns, { opt = opt, btn = ob })
		end
		ref()
		db.MouseButton1Click:Connect(function()
			open = not open
			ref()
			listFrame.Visible = open
			cont.Size = open and UDim2.new(1, 0, 0, 196) or UDim2.new(1, 0, 0, 36)
		end)
	end
	local function addNoclipToggle(tab)
		addToggle(tab, isMobile and "Noclip" or "Noclip (G)", "NoclipEnabled", function(on)
			if on then if isMobile then syncMobileNoclipButtonVisual(); setStatus("On-screen Noclip button enabled") else setStatus("Noclip ready (Press G to toggle)") end
			else disableNoclipMode(); setStatus("Noclip disabled") end
		end)
	end

	if isLobby then
		local mainTab = addTab("Main")
		if not isMobile then addKeybindRow(mainTab, "GUI Toggle Key", "ToggleGuiKey") end
		UI.syncAutoSpinVisual = addToggle(mainTab, "Auto Spin", "AutoSpin", function(on) if on then startAutoSpin() else stopAutoSpin("Auto Spin stopped") end end)
		addMultiSelectDropdown(mainTab, "Choose Class", CLASS_OPTIONS, "ChosenClasses")
		addToggle(mainTab, "Auto Start", "AutoStart", function(on) if on then setStatus("Auto Start enabled"); playLobbyPad() else cancelThread("playPad"); setStatus("Auto Start disabled") end end)
		local pb = newUI("TextButton", { Name = "PlayButton", Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Color3.fromRGB(40, 168, 78), Font = Enum.Font.GothamBold, Text = "Play", TextColor3 = Color3.fromRGB(255, 255, 255), TextSize = 14 }, mainTab, 6)
		pb.MouseButton1Click:Connect(playLobbyPad)
		addNoclipToggle(addTab("Fun"))
		if Config.AutoSpin then startAutoSpin() end
		if Config.AutoStart then playLobbyPad() end
	else
		local mainTab = addTab("Main")
		if not isMobile then addKeybindRow(mainTab, "GUI Toggle Key", "ToggleGuiKey") end
		addToggle(mainTab, "Remove Microtransactions", "RemoveMicrotransactions", nil, true)
		addToggle(mainTab, "Auto Play", "AutoPlay", function(on)
			stopVoteHold()
			cancelThread("escapeWatch")
			cancelThread("doorWatch")
			handsFull = false
			state = "farm"
			setStatus(on and "Auto Play enabled (farming)" or "Auto Play paused")
		end)
		addToggle(mainTab, "Auto Restart", "AutoRestart", function(on) setStatus(on and "Auto Restart enabled" or "Auto Restart disabled") end)
		newUI("TextLabel", { Size = UDim2.new(1, -8, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, Text = "  Highly recommended to enable only when solo.", TextColor3 = Color3.fromRGB(235, 190, 95), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, mainTab)

		local espTab = addTab("ESP")
		addToggle(espTab, "Enable ESP", "EspMaster", refreshESP)
		addToggle(espTab, "Items", "ViewItems", refreshESP)
		addToggle(espTab, "Lucky Blocks", "ViewLuckyBlocks", refreshESP)
		addToggle(espTab, "Cats", "ViewCats", refreshESP)
		addToggle(espTab, "Anomalies", "ViewAnomalies", refreshESP)
		addToggle(espTab, "Players", "ViewPlayers", refreshESP)

		local funTab = addTab("Fun")
		addNoclipToggle(funTab)
		addToggle(funTab, "Fullbright", "Fullbright", function(on) if on then enableFullbright() else disableFullbright() end end)
		addToggle(funTab, "Infinite Stamina", "InfiniteStamina", function(on) if on then enableInfiniteStamina() else disableInfiniteStamina() end end)
	end
end

table.insert(connections, UserInputService.InputBegan:Connect(function(inp, gp)
	if not running or bindingToggleKey or inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if inp.KeyCode == C.KILL_KEY then cleanup(false); return end
	if gp or UserInputService:GetFocusedTextBox() then return end
	if inp.KeyCode == resolveKeyCode(Config.ToggleGuiKey) then
		setGuiVisible(not guiVisible)
	elseif inp.KeyCode == C.NOCLIP_KEY and Config.NoclipEnabled then
		if Fun.noclipActive then disableNoclipMode(); setStatus("Noclip: OFF") else enableNoclipMode(); setStatus("Noclip: ON") end
	end
end))

if not isMobile and not isLobby then
	table.insert(connections, RunService.RenderStepped:Connect(function()
		if running and guiVisible and UI.topCursor then
			local pos = UserInputService:GetMouseLocation()
			UI.topCursor.Position = UDim2.fromOffset(pos.X, pos.Y)
		end
	end))
end

createGUI()
if not isLobby then initInGameSystems() end