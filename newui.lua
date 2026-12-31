-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Detach previous execution.
if shared.PotentRobRun then
	pcall(shared.PotentRobRun.detach)
end

-- Services.
local playersService = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local replicatedFirst = game:GetService("ReplicatedFirst")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")
local httpService = game:GetService("HttpService")
local tweenService = game:GetService("TweenService")
local soundService = game:GetService("SoundService")

-- Constants (kept in one table to stay below the 200 local variable limit).
local K = {}
K.CONFIG_FOLDER = "PotentRobRun"
K.CONFIG_FILE = K.CONFIG_FOLDER .. "/config.json"
K.WHITE = Color3.new(1, 1, 1)
K.COLOR_BG = Color3.fromRGB(11, 13, 21)
K.COLOR_PANEL = Color3.fromRGB(17, 20, 31)
K.COLOR_ITEM = Color3.fromRGB(24, 28, 42)
K.COLOR_ITEM_HI = Color3.fromRGB(34, 40, 60)
K.COLOR_LINE = Color3.fromRGB(46, 53, 78)
K.COLOR_ACCENT = Color3.fromRGB(34, 211, 238)
K.COLOR_ACCENT2 = Color3.fromRGB(168, 85, 247)
K.COLOR_ON_ACCENT = Color3.fromRGB(8, 12, 22)
K.COLOR_TEXT = Color3.fromRGB(236, 240, 248)
K.COLOR_DIM = Color3.fromRGB(129, 138, 160)
K.COLOR_GOOD = Color3.fromRGB(52, 211, 153)
K.COLOR_WARN = Color3.fromRGB(250, 190, 40)
K.COLOR_BAD = Color3.fromRGB(248, 81, 73)
K.COLOR_CRIMINAL = Color3.fromRGB(255, 45, 55)
K.COLOR_POLICE = Color3.fromRGB(70, 130, 255)
K.COLOR_CITIZEN = Color3.fromRGB(90, 220, 120)
K.COLOR_BAG = Color3.fromRGB(255, 140, 30)
K.COLOR_RICH = Color3.fromRGB(255, 205, 40)
K.COLOR_LOOT = Color3.fromRGB(255, 210, 70)
K.SKELETON_R15 = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
K.SKELETON_R6 = {
	{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
	{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}
K.LOOT_ACTIONS = { Steal = true, Take = true, ["Take Cash"] = true }
K.SEARCH_ACTIONS = { Search = true }

-- Local state.
local localPlayer = playersService.LocalPlayer
local currentCamera = workspace.CurrentCamera
local running = true
local connections = {}
local guiService = game:GetService("GuiService")
local espObjects = {}
local lootCooldown = {}
local frameId = 0
-- status.toggles holds the menu redraw callbacks (a hotkey refreshes its switch), status.noclip the no clip state.
local status = { text = "Idle", looting = false, selling = false, lastFence = nil, toggles = {} }

-- Default config (saved to disk automatically).
local Config = {
	esp = { weapon = true, richest = true, coins = true, enabled = false, box = true, skeleton = true, names = true, health = true, fill = false, tracer = true, ghost = true, criminal = true, police = true, citizen = false, maxDist = 1500 },
	drive = { instantStart = true, auto = false, boost = false, speed = 70, boostMul = 1.7, sellStops = true },
	care = { autoRepair = false },
	loot = { auto = false, minValue = 0, stopForLoot = true, corpses = false, search = false, safes = false, range = 400, speed = 90 },
	sell = { auto = false, onlyWhenFull = true, fullAt = 6, buyAmmo = false, ammoAmount = 60, buyAid = false, keepCash = 0 },
	garage = { buyCars = false },
	bagLoot = { auto = false, common = false, uncommon = false, rare = true, epic = true, exotic = true, legendary = true, unknown = true, minPrice = 0, filterAll = true, closeAfter = true, openDist = 8 },
	combat = { noRecoil = false },
	move = { infJump = false, autoJump = false, jumpDelay = 0.18, wideView = false, viewFov = 100, noclip = false },
	quick = { exitCar = true, exitKey = true, closeBag = true, autoCloseBag = false },
	alert = { enabled = false, radius = 80, police = true, criminals = false, sound = true, volume = 0.6 },
	hud = { playerCount = true },
	world = { bags = false, bagItems = true, items = false, maxDist = 400 },
	gun = { autoFire = false, fireDist = 150, shootKnocked = false, useFov = true, accurate = true },
	silent = { enabled = false, hitChance = 70, fov = 200, head = true, headChance = 40, maxBend = 4, showFov = true, zone = 60, maxAngle = 4, power = 5, wide = false },
	aim = { enabled = false, skipTeam = true, fov = 150, smooth = 0.25, maxSpeed = 90, speed = 220, pullRate = 16, reaction = 0.04, frameCap = 3.6, humanize = true, legit = true, hard = false, strength = 0.5, part = "Head", cops = true, criminals = true, citizens = false, showFov = true },
}

-- Remote cache (resolved lazily so missing remotes never break the script).
local function findRemote(...)
	local node = replicatedStorage
	for _, name in ipairs({ ... }) do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local Remotes = {}
local function loadRemotes()
	Remotes.use = findRemote("RobRunGame", "Use")
	Remotes.action = findRemote("RobRunGame", "Action")
	Remotes.search = findRemote("RobRunGame", "Search")
	Remotes.fence = findRemote("RobRunGame", "Fence")
	Remotes.market = findRemote("RobRunGame", "Market")
end

---Safe call that never throws.
local function safe(fn, ...)
	local ok, result = pcall(fn, ...)
	if ok then
		return result
	end
end

---Persist config to disk.
local function saveConfig()
	if not (writefile and makefolder and isfolder) then
		return
	end

	safe(function()
		if not isfolder(K.CONFIG_FOLDER) then
			makefolder(K.CONFIG_FOLDER)
		end
		writefile(K.CONFIG_FILE, httpService:JSONEncode(Config))
	end)
end

---Merge saved values onto defaults, keeping only keys that exist.
local function mergeConfig(target, source)
	for key, value in pairs(source) do
		if type(target[key]) == "table" and type(value) == "table" then
			mergeConfig(target[key], value)
		elseif target[key] ~= nil and type(target[key]) == type(value) then
			target[key] = value
		end
	end
end

local function loadConfig()
	if not (readfile and isfile) then
		return
	end

	safe(function()
		if not isfile(K.CONFIG_FILE) then
			return
		end
		mergeConfig(Config, httpService:JSONDecode(readfile(K.CONFIG_FILE)))
	end)
end

---Track a connection for cleanup.
local function connect(signal, callback)
	local connection = signal:Connect(callback)
	connections[#connections + 1] = connection
	return connection
end

---Character helpers.
local function getCharacter()
	return localPlayer.Character
end

local function getRoot()
	local character = getCharacter()
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
	local character = getCharacter()
	return character and character:FindFirstChildOfClass("Humanoid")
end

---Returns the chassis and model of the car the player sits in.
local function getSeatedCar()
	local humanoid = getHumanoid()
	local seat = humanoid and humanoid.SeatPart
	if not seat then
		return
	end

	local model = seat.Parent
	local chassis = model:FindFirstChild("Chassis") or (model.Parent and model.Parent:FindFirstChild("Chassis"))
	if chassis then
		return chassis, chassis.Parent
	end
end

---Returns the player's own car chassis if it exists.
local function getOwnCar()
	local cars = workspace:FindFirstChild("RobRunCars")
	if not cars then
		return
	end

	for _, car in ipairs(cars:GetChildren()) do
		if car.Name:find(tostring(localPlayer.UserId)) then
			return car, car:FindFirstChild("Chassis")
		end
	end
end

---Role of a player (Robber or Cop).
local function getRole(player)
	return player:GetAttribute("RobRunRole")
end

---Real hit points. The game does its own hit test on the RobRunBody rig (not on the Head part):
---head sphere = head bone + 0.16 along its X axis (fallback: root + 1.73 up), body = chest capsule.
local boneCache = setmetatable({}, { __mode = "k" })

local function findBone(character, name)
	local body = character:FindFirstChild("RobRunBody")
	if not body then
		return nil
	end

	local bones = boneCache[body]
	if not bones then
		bones = {}
		boneCache[body] = bones
	end

	local bone = bones[name]
	if not (bone and bone.Parent) then
		bone = body:FindFirstChild(name, true)
		bones[name] = bone
	end

	return bone and bone:IsA("Bone") and bone or nil
end

local function getHeadPosition(character)
	local bone = findBone(character, "M_head_1_jnt")
	if bone then
		local cframe = bone.TransformedWorldCFrame
		return cframe.Position + cframe.XVector * 0.16
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		return root.CFrame * Vector3.new(0, 1.73, 0)
	end

	local head = character:FindFirstChild("Head")
	return head and head.Position
end

local function getBodyPosition(character)
	local low, high = findBone(character, "M_spine_1_jnt"), findBone(character, "M_spine_3_jnt")
	if low and high then
		return low.TransformedWorldCFrame.Position:Lerp(high.TransformedWorldCFrame.Position, 0.5)
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

---Skeleton chains over the rig bones (arm_0 clavicle, arm_1 shoulder, arm_2 elbow, arm_3 wrist; leg_1 hip ... foot).
local BONE_CHAINS = {
	{ "M_head_1_jnt", "M_neck_jnt", "M_spine_3_jnt", "M_spine_2_jnt", "M_spine_1_jnt" },
	{ "M_spine_3_jnt", "L_arm_0_jnt", "L_arm_1_jnt", "L_arm_2_jnt", "L_arm_3_jnt" },
	{ "M_spine_3_jnt", "R_arm_0_jnt", "R_arm_1_jnt", "R_arm_2_jnt", "R_arm_3_jnt" },
	{ "M_spine_1_jnt", "L_leg_1_jnt", "L_leg_2_jnt", "L_leg_3_jnt", "L_foot_1_jnt" },
	{ "M_spine_1_jnt", "R_leg_1_jnt", "R_leg_2_jnt", "R_leg_3_jnt", "R_foot_1_jnt" },
}

---Live skeleton segments from the rig bones, or nil when the model has no rig.
local function getBoneSegments(character)
	if not character:FindFirstChild("RobRunBody") then
		return nil
	end

	local segments = {}
	for _, chain in ipairs(BONE_CHAINS) do
		local previous
		for _, name in ipairs(chain) do
			local bone = findBone(character, name)
			if bone then
				local position = bone.TransformedWorldCFrame.Position
				if previous then
					segments[#segments + 1] = { previous, position }
				end
				previous = position
			end
		end
	end

	return #segments > 0 and segments or nil
end

---World point the aim assist / auto fire should aim at for the chosen part.
local function getAimPoint(part, character)
	if part.Name == "Head" then
		return getHeadPosition(character) or part.Position
	end

	return getBodyPosition(character) or part.Position
end

---Step the root towards a position (ignores collisions on purpose).
local function moveTo(position, speed)
	local root = getRoot()
	if not root then
		return false
	end

	local timeout = os.clock() + 25
	while running and root.Parent and os.clock() < timeout do
		local delta = position - root.Position
		if delta.Magnitude < 3 then
			return true
		end

		local step = math.min(delta.Magnitude, speed * 0.016)
		root.CFrame = root.CFrame + delta.Unit * step
		root.AssemblyLinearVelocity = Vector3.zero
		runService.Heartbeat:Wait()
	end

	return false
end

---Instant car exit: fires the game's own GetOut (skips the 0.5s hold prompt) and retries once if still seated.
local function exitCarFast()
	if not Remotes.action then
		return
	end

	Remotes.action:FireServer("GetOut")
	task.delay(0.2, function()
		local humanoid = getHumanoid()
		if humanoid and humanoid.SeatPart then
			Remotes.action:FireServer("GetOut")
		end
	end)
end

---Leave the car before doing on-foot actions (returns as soon as we are out).
local function ensureOnFoot()
	if not getSeatedCar() then
		return
	end

	exitCarFast()
	local deadline = os.clock() + 0.7
	repeat
		task.wait(0.05)
	until not getSeatedCar() or os.clock() > deadline
end

---Use an interactable (hold + confirm, matching the game's own client flow).
local function useObject(part)
	if not (Remotes.use and part and part.Parent) then
		return false
	end

	local hold = part:GetAttribute("UseHold") or 0
	if part:GetAttribute("UseStartEvent") or hold > 0 then
		Remotes.use:FireServer(part, "start")
	end

	if hold > 0 then
		task.wait(hold + 0.1)
	end

	Remotes.use:FireServer(part)
	return true
end

---Open container window state (filled from the Search remote) and the rarity-aware take routine.
local bagState = { slots = {}, full = false }

---Take from an opened container (corpse, safe, stash): only the picked rarities, or everything when the filter is off.
local function takeAllAndClose()
	if not Remotes.search then
		return
	end

	if Config.bagLoot.filterAll and bagState.takeWanted then
		local deadline = os.clock() + 3
		while not bagState.open and os.clock() < deadline do
			task.wait(0.05)
		end
		if bagState.open then
			bagState.takeWanted()
		end
	else
		task.wait(0.4)
		Remotes.search:FireServer("TakeAll")
	end

	task.wait(0.3)
	Remotes.search:FireServer("Close")
end

---Number of carried items (game attribute).
local function getCarried()
	return localPlayer:GetAttribute("RobRunHas") or 0
end

local function getCash()
	return localPlayer:GetAttribute("RobRunMoney") or 0
end

---Collect candidate loot parts under the configured filters.
local function collectLoot()
	local root = getRoot()
	if not root then
		return {}
	end

	local found = {}
	local function consider(part, kind)
		if not part:IsA("BasePart") or lootCooldown[part] and lootCooldown[part] > os.clock() then
			return
		end
		if part:GetAttribute("UseLocked") then
			return
		end

		local distance = (part.Position - root.Position).Magnitude
		if distance > Config.loot.range then
			return
		end

		local value = part:GetAttribute("LootValue") or part:GetAttribute("Value")
		if type(value) == "number" and value < Config.loot.minValue then
			return
		end

		found[#found + 1] = { part = part, distance = distance, kind = kind }
	end

	local city = workspace:FindFirstChild("RobRunPlay")
	city = city and city:FindFirstChild("City")
	local lootFolder = city and city:FindFirstChild("Loot")
	if lootFolder then
		for _, part in ipairs(lootFolder:GetChildren()) do
			if K.LOOT_ACTIONS[part:GetAttribute("UseAction")] then
				consider(part, "loot")
			end
		end
	end

	local worldLoot = workspace:FindFirstChild("RobRunWorldLoot")
	if worldLoot and (Config.loot.corpses or Config.loot.search or Config.loot.safes) then
		for _, part in ipairs(worldLoot:GetDescendants()) do
			if not part:IsA("BasePart") then
				continue
			end

			local action = part:GetAttribute("UseAction")
			local object = tostring(part:GetAttribute("UseObject") or "")
			if K.LOOT_ACTIONS[action] then
				consider(part, "loot")
			elseif K.SEARCH_ACTIONS[action] then
				local isSafe = object == "Safe"
				local isBody = part:GetFullName():lower():find("corpse") or part:GetFullName():lower():find("body")
				if isSafe and Config.loot.safes or isBody and Config.loot.corpses or not isSafe and not isBody and Config.loot.search then
					consider(part, "search")
				end
			end
		end
	end

	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)

	return found
end

---Loot loop.
local function lootLoop()
	while running do
		task.wait(0.25)
		if not Config.loot.auto or status.selling or not getRoot() then
			status.looting = false
			continue
		end

		local targets = collectLoot()
		local target = targets[1]
		if not target then
			status.looting = false
			continue
		end

		status.looting = Config.loot.stopForLoot
		status.text = "Looting " .. target.part.Name
		ensureOnFoot()
		moveTo(target.part.Position + Vector3.new(0, 2.5, 0), Config.loot.speed)
		lootCooldown[target.part] = os.clock() + 6
		status.searching = target.kind == "search"
		useObject(target.part)

		if target.kind == "search" then
			takeAllAndClose()
		end
		status.searching = false
	end
end

---Find nearest fence model.
local function getNearestFence()
	local root = getRoot()
	local city = workspace:FindFirstChild("RobRunPlay")
	city = city and city:FindFirstChild("City")
	if not (root and city) then
		return
	end

	local best, bestDistance
	for _, model in ipairs(city:GetChildren()) do
		if model:IsA("Model") and model.Name:find("^Npc_Fence_%d") then
			local distance = (model:GetPivot().Position - root.Position).Magnitude
			if not bestDistance or distance < bestDistance then
				best, bestDistance = model, distance
			end
		end
	end

	return best, bestDistance
end

---Sell flow: walk to fence, open dialog, confirm sale.
local function sellNow()
	local fence = getNearestFence()
	if not (fence and Remotes.action) then
		return
	end

	status.selling = true
	status.text = "Selling"
	ensureOnFoot()
	moveTo(fence:GetPivot().Position + Vector3.new(0, 2.5, 0), Config.loot.speed)

	for _, descendant in ipairs(fence:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant:GetAttribute("UseAction") then
			useObject(descendant)
			break
		end
	end

	task.wait(1)
	local fenceId = status.lastFence or fence:GetAttribute("FenceId") or fence.Name
	Remotes.action:FireServer("Sell", fenceId)
	task.wait(0.5)
	if Remotes.fence then
		Remotes.fence:FireServer("Close")
	end
	status.selling = false
end

---Market helpers (ammo / first aid).
local function getMarketData()
	local data
	pcall(function()
		local sharedFolder = replicatedFirst:WaitForChild("RobRunShared", 2)
		local module = sharedFolder and sharedFolder:FindFirstChild("BlackMarketData")
		if module and setthreadidentity then
			setthreadidentity(2)
			data = require(module)
			setthreadidentity(8)
		end
	end)

	return data
end

local function findAidId(data)
	if type(data) ~= "table" then
		return
	end

	for id, entry in pairs(data) do
		local name = type(entry) == "table" and tostring(entry.name or ""):lower() or ""
		if type(id) == "string" and (name:find("first aid") or name:find("medkit") or name:find("bandage")) then
			return id
		end
	end
end

local function market(...)
	if not Remotes.market then
		return
	end

	local args = { ... }
	return safe(function()
		return Remotes.market:InvokeServer(unpack(args))
	end)
end

local function shopLoop()
	local data = getMarketData()
	local aidId = findAidId(data)
	local lastShop = 0

	while running do
		task.wait(1)
		if Config.sell.auto and not status.selling then
			local threshold = Config.sell.onlyWhenFull and Config.sell.fullAt or 1
			if getCarried() >= threshold then
				sellNow()
			end
		end

		if os.clock() - lastShop < 12 then
			continue
		end
		lastShop = os.clock()

		local spendable = getCash() - Config.sell.keepCash
		if Config.sell.buyAmmo and spendable > Config.sell.ammoAmount * 6 then
			market("Buy", "pistol_ammo_1", Config.sell.ammoAmount)
		end
		if Config.sell.buyAid and aidId and spendable > 500 then
			market("Buy", aidId, 1)
		end
	end
end

---Car care loop (repair uses the trunk interactable of our own car).
local function careLoop()
	while running do
		task.wait(2)
		if not Config.care.autoRepair or status.selling or status.looting then
			continue
		end

		local car = getOwnCar()
		local repair = car and car:FindFirstChild("TrunkRepair")
		local root = getRoot()
		if repair and root and (repair.Position - root.Position).Magnitude < 40 then
			ensureOnFoot()
			moveTo(repair.Position + Vector3.new(0, 2.5, 0), 60)
			useObject(repair)
		end
	end
end

---Auto drive: steer our car with velocity towards the next stop.
local function driveStep()
	local chassis = getSeatedCar()
	if not chassis then
		return
	end

	local root = getRoot()
	local goal
	if Config.drive.sellStops and getCarried() >= (Config.sell.onlyWhenFull and Config.sell.fullAt or 1) then
		local fence = getNearestFence()
		goal = fence and fence:GetPivot().Position
	end

	if not goal then
		local targets = collectLoot()
		goal = targets[1] and targets[1].part.Position
	end

	if not (goal and root) then
		return
	end

	local flat = Vector3.new(goal.X - chassis.Position.X, 0, goal.Z - chassis.Position.Z)
	if flat.Magnitude < 25 then
		chassis.AssemblyLinearVelocity = Vector3.new(0, chassis.AssemblyLinearVelocity.Y, 0)
		return
	end

	local speed = Config.drive.speed * (Config.drive.boost and Config.drive.boostMul or 1)
	local direction = flat.Unit
	chassis.CFrame = CFrame.lookAt(chassis.Position, chassis.Position + direction)
	chassis.AssemblyLinearVelocity = direction * speed + Vector3.new(0, chassis.AssemblyLinearVelocity.Y, 0)
end

---Instant start: the game's drive script zeroes the throttle for 0.45s + StartDuration after sitting in a car
---(client side only, it is a timer set at seat time). We rewind that timer the moment we sit down.
do
	local lastChassis
	local getupvalues = debug and (debug.getupvalues or nil)
	local function rewind(chassis)
		if not (getconnections and debug and debug.setupvalue) then
			return false
		end

		local now = os.clock()
		for _, conn in ipairs(getconnections(runService.PreSimulation)) do
			local fn = conn.Function
			if type(fn) == "function" then
				local ups = getupvalues and getupvalues(fn) or {}
				local hasChassis, timers = false, {}
				for index, value in pairs(ups) do
					if value == chassis then
						hasChassis = true
					elseif type(value) == "number" and value <= now and now - value < 1 then
						timers[#timers + 1] = index
					end
				end
				if hasChassis and #timers == 1 then
					return pcall(debug.setupvalue, fn, timers[1], 0)
				end
			end
		end
		return false
	end

	connect(runService.Heartbeat, function()
		local chassis = Config.drive.instantStart and getSeatedCar() or nil
		if chassis == lastChassis then
			return
		end
		lastChassis = chassis
		if not chassis then
			return
		end

		-- Fallback when the executor cannot touch upvalues: shorten the start window (0.45s floor remains).
		if not rewind(chassis) and chassis:GetAttribute("StartDuration") then
			chassis:SetAttribute("StartDuration", 0)
		end
	end)
end

local function create(className, props, parent)
	local instance = Instance.new(className)
	for key, value in pairs(props) do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

---ESP overlay: ScreenGui based, shares the game's own viewport coordinates (no Drawing offset).
local espGui
local fovFrame

local function makeFrame(parent, props)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	for key, value in pairs(props) do
		frame[key] = value
	end
	frame.Parent = parent
	return frame
end

local function makeLabel(parent, size, anchor)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = size
	label.TextStrokeTransparency = 0.3
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.AnchorPoint = anchor
	label.Size = UDim2.fromOffset(220, size + 3)
	label.Parent = parent
	return label
end

local function hideEsp(entry)
	entry.holder.Visible = false
end

---Weapon icons: the game's own icon atlas (RobRunIconAtlas) holds every weapon picture, so the ESP shows
---the same image the Black Market shows. Weapon ids look like "kl_545_m2"; atlas keys look like "kl545_m2".
local espWeapon = { names = {
	dp9 = "DP-9", lbr44 = "LBR-44", vulture50 = "Vulture 50", harris500 = "Harris 500", ordr12 = "ORDR-12",
	tag12k = "TAG-12K", mc10 = "MC-10", jp7 = "JP-7", apscalar = "AP Scalar", cb45 = "CB45", kl545 = "KL-545",
	rc556 = "RC 5.56", srreaper = "SR Reaper", drm14 = "DRM-14", starh = "STAR-H", pdw90 = "PDW-90",
} }

---Returns atlas key, readable name for a weapon id.
function espWeapon.parse(id)
	local base, mark = id:match("^(.-)_m(%d+)$")
	base = (base or id):gsub("_", "")
	mark = tonumber(mark) or 1
	local name = espWeapon.names[base] or base:upper()
	return base .. "_m" .. mark, name .. " Mk" .. mark
end

function espWeapon.atlas()
	if espWeapon.module ~= nil then
		return espWeapon.module or nil
	end

	espWeapon.module = false
	pcall(function()
		local shared = replicatedFirst:FindFirstChild("RobRunShared")
		local module = shared and shared:FindFirstChild("RobRunIconAtlas")
		if not module then
			return
		end

		if setthreadidentity then
			setthreadidentity(2)
		end
		local ok, data = pcall(require, module)
		if setthreadidentity then
			setthreadidentity(8)
		end
		if ok and type(data) == "table" and type(data.get) == "function" then
			espWeapon.module = data
		end
	end)

	return espWeapon.module or nil
end

local function createEsp()
	local holder = makeFrame(espGui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	local entry = { holder = holder, lines = {}, seen = 0 }

	entry.outline = makeFrame(holder, { BackgroundTransparency = 1, ZIndex = 1 })
	create("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 3.5, Transparency = 0.35 }, entry.outline)

	entry.box = makeFrame(holder, { BackgroundTransparency = 1, ZIndex = 2 })
	entry.stroke = create("UIStroke", { Thickness = 1.6, LineJoinMode = Enum.LineJoinMode.Miter }, entry.box)

	entry.hpBack = makeFrame(holder, { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, ZIndex = 2 })
	entry.hpFill = makeFrame(entry.hpBack, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = 3 })

	entry.name = makeLabel(holder, 13, Vector2.new(0.5, 1))
	entry.dist = makeLabel(holder, 11, Vector2.new(0.5, 0))
	entry.dist.TextColor3 = Color3.fromRGB(225, 225, 225)
	entry.name.ZIndex, entry.dist.ZIndex = 4, 4

	for index = 1, 20 do
		entry.lines[index] = makeFrame(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 3 })
	end

	entry.tracer = makeFrame(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 2 })

	entry.weaponIcon = Instance.new("ImageLabel")
	entry.weaponIcon.BackgroundTransparency = 1
	entry.weaponIcon.AnchorPoint = Vector2.new(0.5, 0)
	entry.weaponIcon.ScaleType = Enum.ScaleType.Fit
	entry.weaponIcon.ZIndex = 4
	entry.weaponIcon.Visible = false
	entry.weaponIcon.Parent = holder

	return entry
end

local function setLine(line, from, to, color)
	local delta = to - from
	line.Visible = true
	line.BackgroundColor3 = color
	line.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
	line.Size = UDim2.fromOffset(delta.Magnitude, 1.6)
	line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
end

---Gather citizen NPCs.
local citizenCache, citizenStamp = {}, 0
local function getCitizens()
	if os.clock() - citizenStamp < 2 then
		return citizenCache
	end

	citizenStamp = os.clock()
	citizenCache = {}
	local workers = workspace:FindFirstChild("RobRunWorkers")
	if workers then
		for _, model in ipairs(workers:GetChildren()) do
			if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
				citizenCache[#citizenCache + 1] = model
			end
		end
	end

	local city = workspace:FindFirstChild("RobRunPlay")
	city = city and city:FindFirstChild("City")
	if city then
		for _, model in ipairs(city:GetChildren()) do
			if model:IsA("Model") and model.Name:find("^Npc_") and not model.Name:find("Fence") and model:FindFirstChildOfClass("Humanoid") then
				citizenCache[#citizenCache + 1] = model
			end
		end
	end

	return citizenCache
end

---Last known position per player. The game streams far characters out of the client, so a player who is
---too far away has no model at all; the ESP then keeps a "last seen" marker instead of dropping them.
local lastKnown = setmetatable({}, { __mode = "k" })

local function drawGhost(key)
	local data = lastKnown[key]
	if not (Config.esp.ghost and data and os.clock() - data.time < 15) then
		return
	end

	local screen = currentCamera:WorldToViewportPoint(data.position)
	local distance = (currentCamera.CFrame.Position - data.position).Magnitude
	if screen.Z <= 0 or distance > Config.esp.maxDist then
		return
	end

	local entry = espObjects[key]
	if not entry then
		entry = createEsp()
		espObjects[key] = entry
	end

	entry.seen = frameId
	entry.holder.Visible = true
	entry.box.Visible, entry.outline.Visible, entry.hpBack.Visible = false, false, false
	for _, line in ipairs(entry.lines) do
		line.Visible = false
	end

	entry.name.Visible, entry.dist.Visible = true, true
	entry.name.TextColor3 = data.color
	entry.name.Text = data.label .. "  (last seen)"
	entry.name.Position = UDim2.fromOffset(screen.X, screen.Y - 3)
	entry.dist.Text = string.format("%d m", math.floor(distance))
	entry.dist.Position = UDim2.fromOffset(screen.X, screen.Y + 2)

	if Config.esp.tracer then
		setLine(entry.tracer, Vector2.new(currentCamera.ViewportSize.X / 2, 0), Vector2.new(screen.X, screen.Y), data.color)
	else
		entry.tracer.Visible = false
	end
end

local function drawCharacter(key, character, label, color, extra, weaponId)
	local entry = espObjects[key]
	if not entry then
		entry = createEsp()
		espObjects[key] = entry
	end

	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso")
	local head = character:FindFirstChild("Head")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health <= 0 then
		lastKnown[key] = nil
		return
	end
	if not (root and head and humanoid) then
		drawGhost(key)
		return
	end

	local data = lastKnown[key]
	if not data then
		data = {}
		lastKnown[key] = data
	end
	data.position, data.label, data.color, data.time = root.Position, label, color, os.clock()

	local camPos = currentCamera.CFrame.Position
	local distance = (camPos - root.Position).Magnitude
	if distance > Config.esp.maxDist then
		return
	end

	-- Head top and feet are projected separately so the box hugs the body at any angle.
	local hip = humanoid.HipHeight > 0.1 and humanoid.HipHeight + root.Size.Y / 2 or 3
	local top = currentCamera:WorldToViewportPoint((getHeadPosition(character) or head.Position) + Vector3.new(0, 0.6, 0))
	local bottom = currentCamera:WorldToViewportPoint(Vector3.new(root.Position.X, root.Position.Y - hip, root.Position.Z))
	if top.Z <= 0 or bottom.Z <= 0 then
		return
	end

	-- Far targets keep a minimum box size instead of being dropped.
	local height = math.max(math.floor(math.abs(bottom.Y - top.Y) + 0.5), 10)

	local width = math.floor(height * 0.52 + 0.5)
	local centerX = math.floor((top.X + bottom.X) / 2 + 0.5)
	local topY = math.floor(math.min(top.Y, bottom.Y) + 0.5)
	local leftX = centerX - math.floor(width / 2)

	entry.seen = frameId
	entry.holder.Visible = true

	entry.box.Visible = Config.esp.box
	entry.outline.Visible = Config.esp.box
	entry.box.Position = UDim2.fromOffset(leftX, topY)
	entry.box.Size = UDim2.fromOffset(width, height)
	entry.box.BackgroundColor3 = color
	entry.box.BackgroundTransparency = Config.esp.fill and 0.88 or 1
	entry.stroke.Color = color
	entry.outline.Position = entry.box.Position
	entry.outline.Size = entry.box.Size

	local showHealth = Config.esp.health and Config.esp.box
	entry.hpBack.Visible = showHealth
	if showHealth then
		local ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
		entry.hpBack.Position = UDim2.fromOffset(leftX - 6, topY)
		entry.hpBack.Size = UDim2.fromOffset(3, height)
		entry.hpFill.Size = UDim2.fromScale(1, ratio)
		entry.hpFill.BackgroundColor3 = Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(80, 255, 110), ratio)
	end

	entry.name.Visible = Config.esp.names
	entry.dist.Visible = Config.esp.names
	entry.name.TextColor3 = color
	if entry.lastLabel ~= label then
		entry.lastLabel = label
		entry.name.Text = label
	end
	entry.name.Position = UDim2.fromOffset(centerX, topY - 3)
	local meters = math.floor(distance)
	if entry.lastMeters ~= meters then
		entry.lastMeters = meters
		entry.dist.Text = meters .. " m"
	end
	entry.dist.Position = UDim2.fromOffset(centerX, topY + height + 2)

	-- Weapon picture under the distance line (same artwork the Black Market uses). The atlas lookup runs only
	-- when the held weapon changes; every other frame just moves the icon.
	local icon = entry.weaponIcon
	if weaponId then
		if entry.iconFor ~= weaponId then
			entry.iconFor, entry.iconSheet = weaponId, nil
			local atlas = espWeapon.atlas()
			if atlas then
				local ok, sheet, offset, size = pcall(atlas.get, (espWeapon.parse(weaponId)))
				if ok and sheet then
					entry.iconSheet, entry.iconRatio = true, size.X / math.max(size.Y, 1)
					icon.Image, icon.ImageRectOffset, icon.ImageRectSize = sheet, offset, size
				end
			end
		end
		if entry.iconSheet then
			local iconHeight = math.clamp(math.floor(height * 0.35), 18, 34)
			icon.Size = UDim2.fromOffset(math.floor(iconHeight * entry.iconRatio), iconHeight)
			icon.Position = UDim2.fromOffset(centerX, topY + height + 16)
			icon.Visible = true
		else
			icon.Visible = false
		end
	else
		icon.Visible = false
	end

	if Config.esp.tracer then
		setLine(entry.tracer, Vector2.new(currentCamera.ViewportSize.X / 2, 0), Vector2.new(centerX, topY), color)
	else
		entry.tracer.Visible = false
	end

	-- The visible model is the animated RobRunBody rig; the Humanoid parts stay still, so the
	-- skeleton follows the rig bones and only falls back to parts when a model has no rig.
	local drawSkeleton = Config.esp.skeleton and distance <= 300
	local segments = drawSkeleton and getBoneSegments(character) or nil
	local pairsList = character:FindFirstChild("UpperTorso") and K.SKELETON_R15 or K.SKELETON_R6
	for index, line in ipairs(entry.lines) do
		local fromPosition, toPosition
		if drawSkeleton then
			if segments then
				local segment = segments[index]
				if segment then
					fromPosition, toPosition = segment[1], segment[2]
				end
			else
				local pair = pairsList[index]
				local from = pair and character:FindFirstChild(pair[1])
				local to = pair and character:FindFirstChild(pair[2])
				if from and to then
					fromPosition, toPosition = from.Position, to.Position
				end
			end
		end

		if fromPosition and toPosition then
			local a = currentCamera:WorldToViewportPoint(fromPosition)
			local b = currentCamera:WorldToViewportPoint(toPosition)
			if a.Z > 0 and b.Z > 0 then
				setLine(line, Vector2.new(a.X, a.Y), Vector2.new(b.X, b.Y), color)
			else
				line.Visible = false
			end
		else
			line.Visible = false
		end
	end
end

---Wealth / weapon info. A player's bag contents are server-side only (never replicated), so "richest" ranks
---by the public RobRunCoins player attribute (+ cop salary), the only wealth number other clients can read.
local function getWealth(player)
	local coins = player:GetAttribute("RobRunCoins")
	return type(coins) == "number" and coins or 0
end

local function getWeaponName(character)
	local id = character and character:GetAttribute("RobRunWeapon")
	if type(id) ~= "string" or id == "" then
		return nil
	end
	return (id:gsub("_", " "):upper())
end

local function formatMoney(value)
	local text = tostring(math.floor(value))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. formatted:gsub("^,", "")
end

local function espStep()
	frameId = frameId + 1
	currentCamera = workspace.CurrentCamera

	if Config.esp.enabled then
		-- Wealth ranking and name labels change slowly: refresh them twice a second, not every frame.
		local info = espWeapon.info
		if not info then
			info = { stamp = 0, labels = {} }
			espWeapon.info = info
		end
		if os.clock() - info.stamp > 0.5 then
			info.stamp = os.clock()
			info.richest = nil
			local richestValue = 0
			table.clear(info.labels)
			for _, player in ipairs(playersService:GetPlayers()) do
				local wealth = player ~= localPlayer and getWealth(player) or 0
				if wealth > richestValue then
					info.richest, richestValue = player, wealth
				end
			end
		end
		local richest = info.richest

		for _, player in ipairs(playersService:GetPlayers()) do
			if player == localPlayer then
				continue
			end

			local isCop = getRole(player) == "Cop"
			if isCop and not Config.esp.police or not isCop and not Config.esp.criminal then
				continue
			end

			if not player.Character then
				drawGhost(player)
				continue
			end

			local color = isCop and K.COLOR_POLICE or K.COLOR_CRIMINAL
			local label = info.labels[player]
			if not label then
				label = player.DisplayName .. (isCop and "  [POLICE]" or "")
				local wealth = getWealth(player)
				if Config.esp.coins and wealth > 0 then
					label = label .. "  " .. formatMoney(wealth)
				end
				if Config.esp.richest and player == richest then
					label = "★ RICHEST  " .. label
				end
				if player:GetAttribute("RobRunCargo") ~= nil then
					label = label .. "  [CARGO]"
				end
				info.labels[player] = label
			end
			if Config.esp.richest and player == richest then
				color = K.COLOR_RICH
			end

			local weaponId = player.Character:GetAttribute("RobRunWeapon")
			weaponId = type(weaponId) == "string" and weaponId ~= "" and weaponId or nil
			drawCharacter(player, player.Character, label, color, nil, Config.esp.weapon and weaponId or nil)
		end

		if Config.esp.citizen then
			for _, model in ipairs(getCitizens()) do
				drawCharacter(model, model, "Citizen", K.COLOR_CITIZEN)
			end
		end
	end

	for key, entry in pairs(espObjects) do
		if entry.seen ~= frameId then
			hideEsp(entry)
			if frameId - entry.seen > 600 then
				entry.holder:Destroy()
				espObjects[key] = nil
			end
		end
	end
end

---Aim assist (camera based, active only while shooting).
---Screen point the aim assist measures from (touch devices use screen center).
---Same check the game uses for touch mode, so the script never disagrees with it.
local function isTouch()
	return userInputService.TouchEnabled
end

local function getAimOrigin()
	if isTouch() then
		return currentCamera.ViewportSize / 2
	end

	return userInputService:GetMouseLocation() - guiService:GetGuiInset()
end

local silent = { lock = {}, opts = {}, lastShot = 0 }

local lineOfSightParams = RaycastParams.new()
lineOfSightParams.FilterType = Enum.RaycastFilterType.Exclude
lineOfSightParams.RespectCanCollide = true

---True when a bullet could reach the target part. Uses the same rules as the game's own shot (cars use their hull
---shapes, bushes and BulletsPass parts let bullets through), so a driver behind a window still counts as visible.
local function hasLineOfSight(part, character)
	if silent.clear then
		return silent.clear(part, character)
	end

	lineOfSightParams.FilterDescendantsInstances = { localPlayer.Character }
	local origin = currentCamera.CFrame.Position
	local result = workspace:Raycast(origin, getAimPoint(part, character) - origin, lineOfSightParams)
	return not result or result.Instance:IsDescendantOf(character)
end

local teamState = {
	friends = {},
	protected = { "RobRunGettingUp", "RobRunArrested", "RobRunCuffing", "RobRunSurrender", "RobRunHidden" },
}

---Roblox friends are never targets. Unknown status counts as a friend until the lookup answers (about a second).
function teamState.isFriend(player)
	local known = teamState.friends[player.UserId]
	if known ~= nil then
		return known
	end

	teamState.friends[player.UserId] = true
	task.spawn(function()
		local ok, result = pcall(localPlayer.IsFriendsWith, localPlayer, player.UserId)
		teamState.friends[player.UserId] = ok and result == true
	end)

	return true
end

---Players the game would not let a bullet hurt (arrested, cuffed, surrendering, hidden, getting up).
function teamState.isProtected(player)
	for _, name in ipairs(teamState.protected) do
		if player:GetAttribute(name) then
			return true
		end
	end

	return false
end

---Same side as the local player: same party (duo), both Cops, or a Roblox friend. Always skipped.
local function isTeammate(player)
	local party = localPlayer:GetAttribute("RobRunParty")
	if party ~= nil and party == player:GetAttribute("RobRunParty") then
		return true
	end

	if getRole(localPlayer) == "Cop" and getRole(player) == "Cop" then
		return true
	end

	return teamState.isFriend(player)
end

---True when the player is knocked down or KO'd.
local function isKnocked(player)
	return player ~= nil and (player:GetAttribute("RobRunKnockdown") ~= nil or player:GetAttribute("RobRunKO") ~= nil)
end

---Closest valid target. useFov limits to the aim circle, maxDistance caps world distance.
local function getClosestTarget(useFov, maxDistance, requireVisible, extraFilter, opts)
	local fovLimit = opts and opts.fov or Config.aim.fov
	local partName = opts and opts.part or Config.aim.part
	if useFov == nil then
		useFov = true
	end

	local closest, closestCharacter, closestMetric = nil, nil, math.huge
	local origin = getAimOrigin()
	local cameraPosition = currentCamera.CFrame.Position

	local candidates = {}
	for _, player in ipairs(playersService:GetPlayers()) do
		if player ~= localPlayer and player.Character and not isTeammate(player) and not teamState.isProtected(player) then
			local isCop = getRole(player) == "Cop"
			if isCop and Config.aim.cops or not isCop and Config.aim.criminals then
				candidates[#candidates + 1] = { character = player.Character, player = player }
			end
		end
	end
	if Config.aim.citizens then
		for _, model in ipairs(getCitizens()) do
			candidates[#candidates + 1] = { character = model }
		end
	end

	for _, candidate in ipairs(candidates) do
		if isKnocked(candidate.player) and not Config.gun.shootKnocked then
			continue
		end

		local character = candidate.character
		local part = character:FindFirstChild(partName) or character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not (part and humanoid and humanoid.Health > 0) then
			continue
		end

		local aimPoint = getAimPoint(part, character)
		local worldDistance = (aimPoint - cameraPosition).Magnitude
		if maxDistance and worldDistance > maxDistance then
			continue
		end

		local screenPos, onScreen = currentCamera:WorldToViewportPoint(aimPoint)
		if not onScreen then
			continue
		end
		if requireVisible and not hasLineOfSight(part, character) then
			continue
		end
		if extraFilter and not extraFilter(part, character) then
			continue
		end

		local screenDistance = (Vector2.new(screenPos.X, screenPos.Y) - Vector2.new(origin.X, origin.Y)).Magnitude
		if useFov and screenDistance > fovLimit then
			continue
		end

		local metric = useFov and screenDistance or worldDistance
		if metric < closestMetric then
			closest, closestCharacter, closestMetric = part, character, metric
		end
	end

	return closest, closestCharacter
end

---Keep the current target until it is lost, so the aim does not flip between players.
local function acquireTarget(lock, useFov, maxDistance)
	local part, character = lock.part, lock.character
	local valid = part ~= nil and part.Parent ~= nil and character ~= nil and character.Parent ~= nil
	if valid then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local aimPoint = getAimPoint(part, character)
		local distance = (aimPoint - currentCamera.CFrame.Position).Magnitude
		local screenPos, onScreen = currentCamera:WorldToViewportPoint(aimPoint)
		local lockedPlayer = playersService:GetPlayerFromCharacter(character)
		valid = humanoid ~= nil and humanoid.Health > 0 and onScreen
			and not (lockedPlayer and (isTeammate(lockedPlayer) or teamState.isProtected(lockedPlayer)))
			and not (maxDistance and distance > maxDistance)
			and (Config.gun.shootKnocked or not isKnocked(playersService:GetPlayerFromCharacter(character)))

		if valid and useFov then
			local origin = getAimOrigin()
			valid = (Vector2.new(screenPos.X, screenPos.Y) - Vector2.new(origin.X, origin.Y)).Magnitude <= Config.aim.fov * 1.25
		end
		-- Brief line-of-sight loss (pole, car, corner) keeps the lock for 0.3s instead of flipping to another player.
		if valid then
			if hasLineOfSight(part, character) then
				lock.blockedAt = nil
			else
				lock.blockedAt = lock.blockedAt or os.clock()
				valid = os.clock() - lock.blockedAt < 0.3
			end
		end
	end

	if not valid then
		lock.blockedAt = nil
		part, character = getClosestTarget(useFov, maxDistance, true)
		lock.part, lock.character = part, character
	end

	return part, character
end

---Fire state: read passively from the game's own FIRE button (touch), mouse and gamepad.
---The pressed InputObject is tracked and its live UserInputState is polled, so a missed
---release event can never leave "fire" stuck on (that was what kept the aim always active).
local fireInput
local fireReleaseStamp = 0
local autoShotStamp = 0

local function clearFireInput()
	if fireInput then
		fireReleaseStamp = os.clock()
		fireInput = nil
	end
end

local function isFireInputDown()
	if not fireInput then
		return false
	end

	local state = fireInput.UserInputState
	if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		clearFireInput()
		return false
	end

	return true
end

local function bindFireButton(button)
	connect(button.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end

		fireInput = input
	end)
end

-- Global release: fires even when the finger leaves the button before lifting.
connect(userInputService.InputEnded, function(input)
	if input == fireInput then
		clearFireInput()
	end
end)

------------------------------------------------------------------
-- Infinite jump: a new jump in mid-air every jumpDelay seconds while jump is pressed / held.
-- Ground jumps stay with the game; its own limits (no JumpPower while carrying / swimming, disabled Jumping state) are respected.
------------------------------------------------------------------
local jumpHeld = false
local jumpButton
local lastAirJump = 0

local function tryAirJump()
	if not Config.move.infJump or os.clock() - lastAirJump < Config.move.jumpDelay then
		return
	end

	local humanoid = getHumanoid()
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or localPlayer:GetAttribute("RobRunInMenu") ~= false then
		return
	end
	if humanoid.UseJumpPower and humanoid.JumpPower <= 0 then
		return
	end
	if not humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping) then
		return
	end

	local state = humanoid:GetState()
	if state ~= Enum.HumanoidStateType.Freefall and state ~= Enum.HumanoidStateType.Jumping then
		return
	end

	lastAirJump = os.clock()
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
end

local function infiniteJumpStep()
	local humanoid = getHumanoid()

	-- Auto jump: jumps again the moment the character lands, same game limits as a normal jump.
	if Config.move.autoJump and humanoid and humanoid.Health > 0 and not humanoid.SeatPart
		and localPlayer:GetAttribute("RobRunInMenu") == false
		and not (humanoid.UseJumpPower and humanoid.JumpPower <= 0)
		and humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
		and humanoid.FloorMaterial ~= Enum.Material.Air then
		humanoid.Jump = true
	end

	if not Config.move.infJump then
		return
	end

	if jumpHeld or userInputService:IsKeyDown(Enum.KeyCode.Space) or (humanoid and humanoid.Jump) then
		tryAirJump()
	end
end

------------------------------------------------------------------
-- No clip: only our own character stops colliding. The humanoid keeps standing on the floor (it uses its own floor
-- ray), so you walk through walls without falling. Only parts we switched off are switched back on.
------------------------------------------------------------------
status.noclip = { changed = setmetatable({}, { __mode = "k" }), active = false }

do
	local noclip = status.noclip

	---Give collisions back to every part we turned off.
	function noclip.restore()
		for part in pairs(noclip.changed) do
			if part.Parent then
				part.CanCollide = true
			end
		end

		noclip.changed = setmetatable({}, { __mode = "k" })
		noclip.active = false
	end

	---Runs every physics step (Stepped), before the physics of that frame.
	function noclip.step()
		local character = getCharacter()
		local humanoid = getHumanoid()
		local allowed = Config.move.noclip
			and character ~= nil
			and humanoid ~= nil
			and humanoid.Health > 0
			and humanoid.SeatPart == nil
			and localPlayer:GetAttribute("RobRunInMenu") == false

		if not allowed then
			if noclip.active then
				noclip.restore()
			end
			return
		end

		noclip.active = true
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				noclip.changed[part] = true
				part.CanCollide = false
			end
		end
	end
end

-- Hotkey N toggles no clip on PC (ignored while typing in a text box).
connect(userInputService.InputBegan, function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.N then
		return
	end

	Config.move.noclip = not Config.move.noclip
	local render = status.toggles["move.noclip"]
	if render then
		render()
	end
	saveConfig()
end)

local function bindJumpButton(button)
	connect(button.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end

		jumpHeld = true
		tryAirJump()
		local stateConnection
		stateConnection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				stateConnection:Disconnect()
				jumpHeld = false
			end
		end)
	end)
end

---Finds (and re-finds after respawn) the on-screen FIRE and JUMP buttons.
local function fireButtonLoop()
	local bound = {}
	while running do
		local gui = localPlayer:FindFirstChild("PlayerGui")
		local controls = gui and gui:FindFirstChild("RobRunTouchControls")
		local root = controls and controls:FindFirstChild("Root")
		-- FIRE2 is the left-hand layout button added in the game update.
		for _, name in ipairs({ "FIRE", "FIRE2" }) do
			local button = root and root:FindFirstChild(name)
			if button and bound[name] ~= button then
				bound[name] = button
				bindFireButton(button)
			end
		end

		local jump = root and root:FindFirstChild("JUMP")
		if jump and jump ~= jumpButton then
			jumpButton = jump
			bindJumpButton(jump)
		end
		task.wait(1)
	end
end

---The player is pressing fire themselves (FIRE button / left click / gamepad trigger). Script shots do not count.
local function isUserFiring()
	if isFireInputDown() or os.clock() - fireReleaseStamp < 0.12 then
		return true
	end
	if userInputService.MouseEnabled and userInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		return true
	end

	return safe(userInputService.IsGamepadButtonDown, userInputService, Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2) == true
end

local function isFiring()
	return isUserFiring() or os.clock() - autoShotStamp < 0.3
end

---True only while a weapon is equipped. The touch FIRE button turns into HIT (punch) when
---unarmed, so a pressed button alone does not mean shooting.
local function isArmed()
	local held = localPlayer:GetAttribute("RobRunHeld")
	return type(held) == "number" and held > 0
end

---Weapon out, not in a menu / UI, not driving: the same gates the game uses before it lets a shot out.
local function canShoot()
	return isArmed()
		and localPlayer:GetAttribute("RobRunInMenu") == false
		and localPlayer:GetAttribute("RobRunUiOpen") ~= true
		and not localPlayer:GetAttribute("RobRunFilm")
		and localPlayer:GetAttribute("RobRunSurrender") == nil
		and localPlayer:GetAttribute("RobRunArrested") == nil
		and localPlayer:GetAttribute("RobRunKO") == nil
		and localPlayer:GetAttribute("RobRunKnockdown") == nil
		and not getSeatedCar()
end

local aimLock = {}

---Yaw / pitch of a look vector (the convention of the Roblox camera).
function aimLock.angles(look)
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

---Wrap an angle difference into [-pi, pi].
function aimLock.wrap(angle)
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

---Look vector from yaw / pitch.
function aimLock.fromAngles(yaw, pitch)
	local cosPitch = math.cos(pitch)
	return Vector3.new(-math.sin(yaw) * cosPitch, math.sin(pitch), -math.cos(yaw) * cosPitch)
end

aimLock.headRadius = 0.45
aimLock.bodyRadius = 0.8
aimLock.noiseSeed = math.random() * 100

---Smooth pseudo noise in [-1, 1] (sum of slow sines), used so the pull never has a constant gain.
function aimLock.noise(time, seed)
	return (math.sin(time * 1.7 + seed) + math.sin(time * 2.9 + seed * 1.3) * 0.6 + math.sin(time * 0.7 + seed * 2.1) * 0.4) / 2
end

---Fresh pull state (one per caller, so aim assist and auto fire never share timers).
function aimLock.newState()
	return { reactAt = nil, pauseUntil = 0, seed = math.random() * 100 }
end

aimLock.main = aimLock.newState()
aimLock.auto = aimLock.newState()

---Human-like pull towards a point. Reaction delay, eased start, varying gain, a drifting aim point inside the hitbox,
---short pauses, tiny tremor and a hard per-frame cap (always far below the ~5 degree jumps the anti-cheat looks for).
---Returns the new look vector, or nil when the camera must stay untouched this frame.
---@param state table
---@param camCFrame CFrame
---@param aimPoint Vector3
---@param hitRadius number
---@param deltaTime number
---@param strength number
---@param speedLimit number
---@param boost number
---@return Vector3?
function aimLock.pull(state, camCFrame, aimPoint, hitRadius, deltaTime, strength, speedLimit, boost)
	local now = os.clock()
	local dt = math.clamp(deltaTime or 1 / 60, 1 / 240, 0.1)

	-- Reaction delay after the target was (re)acquired.
	if not state.reactAt then
		state.reactAt = now + math.max(Config.aim.reaction, 0) * (1 + math.random() * 0.6)
	end
	if now < state.reactAt or now < state.pauseUntil then
		return nil
	end

	-- Short random release windows, like a hand that lets go for a moment.
	local human = Config.aim.humanize
	if human and math.random() < dt * 0.2 then
		state.pauseUntil = now + 0.08 + math.random() * 0.18
		return nil
	end

	local position = camCFrame.Position
	local distance = math.max((aimPoint - position).Magnitude, 1)
	local seed = state.seed

	-- Slowly drifting aim point inside the hitbox instead of the exact centre.
	local drift = human and hitRadius * 0.55 or 0
	local offset = Vector3.new(
		aimLock.noise(now * 0.6, seed),
		aimLock.noise(now * 0.6, seed + 11) * 0.8,
		aimLock.noise(now * 0.6, seed + 23)
	) * drift
	local toGoal = aimPoint + offset - position
	if toGoal.Magnitude < 0.01 then
		return nil
	end

	local look = camCFrame.LookVector
	local goalLook = toGoal.Unit
	local errorAngle = math.acos(math.clamp(look:Dot(goalLook), -1, 1))

	-- Already inside the hit zone: leave the camera alone (no micro jitter).
	local deadZone = math.clamp(math.atan(hitRadius * 0.5 / distance), math.rad(0.25), math.rad(2))
	if errorAngle < deadZone then
		return nil
	end

	local yaw, pitch = aimLock.angles(look)
	local goalYaw, goalPitch = aimLock.angles(goalLook)
	local errorYaw = aimLock.wrap(goalYaw - yaw)
	local errorPitch = goalPitch - pitch

	-- Eased start: speed ramps up over 0.3 s after the reaction delay, so there is no sudden velocity jump.
	local ramp = math.clamp((now - state.reactAt) / 0.15, 0.35, 1)

	-- Gain changes slowly over time, so camera motion never mirrors the target's motion one to one.
	local gain = (0.35 + 0.65 * math.clamp(strength, 0.1, 1)) * (boost or 1)
	local variance = 1 + aimLock.noise(now * 1.3, seed + 5) * 0.35
	local rate = gain * (human and variance or 1) * math.clamp(Config.aim.pullRate, 2, 40) * ramp
	local alpha = 1 - math.exp(-rate * dt)

	local stepYaw = errorYaw * alpha
	local stepPitch = errorPitch * alpha * (human and 0.7 or 0.9)

	-- Speed cap in deg/s, plus an absolute per-frame cap.
	local capSpeed = math.rad(math.clamp(speedLimit, 30, 600)) * (1 + aimLock.noise(now * 0.9, seed + 9) * 0.2) * ramp
	local capFrame = math.min(capSpeed * dt, math.rad(math.clamp(Config.aim.frameCap, 1, 4.5)) * math.clamp(dt * 60, 1, 2))
	local stepSize = math.sqrt(stepYaw * stepYaw + stepPitch * stepPitch)
	if stepSize > capFrame and stepSize > 0 then
		stepYaw, stepPitch = stepYaw * capFrame / stepSize, stepPitch * capFrame / stepSize
	end

	-- Tiny hand tremor (about 0.05 degrees).
	if human then
		stepYaw = stepYaw + (math.random() - 0.5) * math.rad(0.1)
		stepPitch = stepPitch + (math.random() - 0.5) * math.rad(0.08)
	end

	-- Never overshoot the goal.
	if math.abs(stepYaw) > math.abs(errorYaw) then
		stepYaw = errorYaw
	end
	if math.abs(stepPitch) > math.abs(errorPitch) then
		stepPitch = errorPitch
	end

	return aimLock.fromAngles(yaw + stepYaw, math.clamp(pitch + stepPitch, -1.45, 1.45))
end

-- Last real mouse movement; assist on mouse-lock PC only helps while the player is turning themselves.
connect(userInputService.InputChanged, function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		aimLock.moveAt = os.clock()
	end
end)

local function aimStep(deltaTime)
	if fovFrame then
		local origin = getAimOrigin()
		fovFrame.Visible = (Config.aim.enabled or (Config.gun.autoFire and Config.gun.useFov)) and Config.aim.showFov
		fovFrame.Size = UDim2.fromOffset(Config.aim.fov * 2, Config.aim.fov * 2)
		fovFrame.Position = UDim2.fromOffset(origin.X, origin.Y)
	end

	-- Camera look of the previous frame (after our own write), to measure how far the player turned themselves.
	local camCFrame = currentCamera.CFrame
	local look = camCFrame.LookVector
	local lastLook = aimLock.lastLook
	aimLock.lastLook = look

	if not Config.aim.enabled then
		aimLock.part, aimLock.character, aimLock.blockedAt = nil, nil, nil
		aimLock.main.reactAt = nil
		return
	end

	-- Aim assist only works while the player is actually shooting (FIRE / FIRE2 / left click / gamepad trigger).
	local shooting = isUserFiring() and canShoot()
	if not shooting then
		aimLock.part, aimLock.character, aimLock.blockedAt = nil, nil, nil
		aimLock.main.reactAt = nil
		return
	end

	local mouseLocked = userInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		and userInputService.MouseEnabled
		and #userInputService:GetConnectedGamepads() == 0
	local hard = Config.aim.hard
	local legit = not hard and mouseLocked and Config.aim.legit and lastLook ~= nil
	if mouseLocked and not legit and not hard and os.clock() - (aimLock.moveAt or 0) > 0.25 then
		return
	end

	local target, targetCharacter = acquireTarget(aimLock, true, nil)
	if not target then
		aimLock.main.reactAt = nil
		return
	end

	local aimPoint = getAimPoint(target, targetCharacter)
	local goalLook = (aimPoint - camCFrame.Position).Unit
	local errorAngle = math.acos(math.clamp(look:Dot(goalLook), -1, 1))
	local hitRadius = target.Name == "Head" and aimLock.headRadius or aimLock.bodyRadius

	-- Strong pull and plain pull share the same human-like model; strong only raises the gain and the speed cap.
	if not legit then
		local newLook = aimLock.pull(
			aimLock.main, camCFrame, aimPoint, hitRadius, deltaTime,
			Config.aim.strength, Config.aim.speed * (hard and 1.4 or 1), hard and 1.8 or 1.2
		)
		if not newLook then
			return
		end

		currentCamera.CFrame = CFrame.lookAt(camCFrame.Position, camCFrame.Position + newLook)
		aimLock.lastLook = newLook
		return
	end

	-- Already on the hitbox: leave the camera alone (no micro jitter, never pinned on the point).
	if errorAngle < math.rad(0.3) then
		return
	end

	local yaw, pitch = aimLock.angles(look)
	local goalYaw, goalPitch = aimLock.angles(goalLook)
	local errorYaw = aimLock.wrap(goalYaw - yaw)
	local errorPitch = goalPitch - pitch
	local stepYaw, stepPitch = 0, 0

	-- Legit: only add a share of the player's own turn, in the same direction, so every degree of camera
	-- movement is explained by real mouse input (no standalone pull while the mouse is still).
	local lastYaw, lastPitch = aimLock.angles(lastLook)
	local ownYaw = aimLock.wrap(yaw - lastYaw)
	local ownPitch = pitch - lastPitch
	local ratio = math.clamp(Config.aim.strength, 0.1, 1) * 0.7
	if ownYaw * errorYaw > 0 then
		stepYaw = (errorYaw > 0 and 1 or -1) * math.min(math.abs(errorYaw), math.abs(ownYaw) * ratio)
	end
	if ownPitch * errorPitch > 0 then
		stepPitch = (errorPitch > 0 and 1 or -1) * math.min(math.abs(errorPitch), math.abs(ownPitch) * ratio)
	end

	if stepYaw == 0 and stepPitch == 0 then
		return
	end

	local newLook = aimLock.fromAngles(yaw + stepYaw, math.clamp(pitch + stepPitch, -1.45, 1.45))
	currentCamera.CFrame = CFrame.lookAt(camCFrame.Position, camCFrame.Position + newLook)
	aimLock.lastLook = newLook
end

------------------------------------------------------------------
-- Silent aim: the game builds every shot from workspace.CurrentCamera.CFrame inside its shoot closure, so only
-- that read is handed a CFrame that looks at the target.
-- The real camera never moves. Needs hookmetamethod.
------------------------------------------------------------------

---True when a real bullet can reach the aim point. Mirrors the game's own shot cast: the game raycasts
---WITHOUT RespectCanCollide (invisible / non-solid parts still stop bullets) and only lets bullets through
---parts flagged BulletsPass and the bush meshes. The ray is tested from the camera AND from the shooter's
---head, because the bullet really leaves the weapon, not the camera, so low cover beside the player counts.
---Catch radius in pixels: the FOV slider scaled by Power, so a higher Power also pulls in enemies further from the crosshair.
function silent.fovRadius()
	-- Wide mode: every enemy visible on screen counts, wherever the crosshair points.
	if Config.silent.wide then
		return currentCamera.ViewportSize.Magnitude
	end

	return Config.silent.fov * (0.8 + math.clamp(Config.silent.power, 1, 10) * 0.12)
end

function silent.clear(part, character)
	local own = localPlayer.Character
	if not own then
		return false
	end

	local params = silent.params
	if not params then
		params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.RespectCanCollide = false
		silent.params = params
	end
	if silent.bushes == nil then
		silent.bushes = false
		pcall(function()
			local shared = replicatedFirst:FindFirstChild("RobRunShared")
			local module = shared and shared:FindFirstChild("RobRunBushes")
			if module then
				if setthreadidentity then
					setthreadidentity(2)
				end
				local ok, data = pcall(require, module)
				if setthreadidentity then
					setthreadidentity(8)
				end
				if ok and type(data) == "table" and type(data.is) == "function" then
					silent.bushes = data
				end
			end
		end)
	end

	if silent.cars == nil then
		silent.cars = false
		pcall(function()
			local shared = replicatedFirst:FindFirstChild("RobRunShared")
			local module = shared and shared:FindFirstChild("RobRunCarShots")
			if module then
				if setthreadidentity then
					setthreadidentity(2)
				end
				local ok, data = pcall(require, module)
				if setthreadidentity then
					setthreadidentity(8)
				end
				if ok and type(data) == "table" and type(data.list) == "function" and type(data.cast) == "function" then
					silent.cars = data
				end
			end
		end)
	end

	local aimPoint = getAimPoint(part, character)
	local head = own:FindFirstChild("Head")
	local origins = { currentCamera.CFrame.Position, head and head.Position or nil }
	local fx = workspace:FindFirstChild("RobRunFx")

	-- The game keeps car models out of the normal ray and tests them with their own hull shapes instead.
	local carModels = {}
	if silent.cars then
		local ok, list = pcall(silent.cars.list)
		if ok and type(list) == "table" then
			carModels = list
		end
	end
	local baseFilter = { own }
	if fx then
		baseFilter[#baseFilter + 1] = fx
	end
	for _, car in ipairs(carModels) do
		baseFilter[#baseFilter + 1] = car
	end

	for index = 1, 2 do
		local origin = origins[index]
		if origin then
			params.FilterDescendantsInstances = baseFilter
			local open = false
			for _ = 1, 8 do
				local result = workspace:Raycast(origin, aimPoint - origin, params)
				if not result then
					open = true
					break
				end

				local instance = result.Instance
				if instance:IsDescendantOf(character) then
					open = true
					break
				end
				local passes = instance:GetAttribute("BulletsPass") == true
					or (silent.bushes and instance:IsA("MeshPart") and select(2, pcall(silent.bushes.is, instance)) == true)
				if not passes then
					break
				end
				params:AddToFilter(instance)
			end
			-- Car hulls block bullets exactly like in the game (windows stay open).
			if open and silent.cars and #carModels > 0 then
				local offset = aimPoint - origin
				local distance = offset.Magnitude
				if distance > 0 and select(2, pcall(silent.cars.cast, carModels, origin, offset.Unit, distance)) then
					open = false
				end
			end
			if not open then
				return false
			end
		end
	end

	return true
end

function silent.step()
	local frame = silent.frame
	if frame then
		-- Own circle (blue), independent from the aim assist circle (purple).
		frame.Visible = Config.silent.enabled and Config.aim.showFov and not Config.silent.wide
		if frame.Visible then
			local origin = getAimOrigin()
			frame.Size = UDim2.fromOffset(silent.fovRadius() * 2, silent.fovRadius() * 2)
			frame.Position = UDim2.fromOffset(origin.X, origin.Y)
		end
	end

	local label = silent.statusLabel
	if label then
		local text
		if not Config.silent.enabled then
			text = "Status: off"
		elseif not silent.hooked then
			text = "Status: hook not installed (executor has no hookmetamethod)"
		elseif silent.info == nil and not (silent.getShoot and silent.getShoot()) then
			text = "Status: waiting - shoot once (weapon function not detected yet)"
		else
			text = "Status: ready - " .. (silent.info or "waiting for your first shot")
		end
		if label.Text ~= text then
			label.Text = text
		end
	end

	-- Drop the sticky target when silent aim is off or no shot was fired for a while.
	if not Config.silent.enabled or os.clock() - silent.lastShot > 1.5 then
		silent.lock.part, silent.lock.character = nil, nil
	end
end

---True only when the function reading the camera is the game's own shoot closure and the shot is the
---player's (not our auto fire). The game's camera rig also reads CFrame every frame and writes it back,
---so overriding every read from the combat script used to drag the real camera around.
function silent.fromShoot()
	if silent.ownShot then
		return false
	end

	local shoot = silent.getShoot and silent.getShoot()
	for level = 2, 12 do
		local ok, func, name, source = pcall(debug.info, level, "fns")
		if not ok or func == nil then
			break
		end
		if (shoot and rawequal(func, shoot))
			or (name == "shoot" and type(source) == "string" and source:find("CombatClient", 1, true)) then
			return true
		end
	end

	return false
end

---Builds the CFrame for this one shot. Runs only inside the shoot closure, so it needs no firing flag.
function silent.resolve()
	local lock = silent.lock

	-- Cooling down after a kill, so kills never chain back to back.
	if os.clock() < (silent.pauseUntil or 0) then
		silent.info = "cooling down after a kill"
		return
	end

	local target, targetCharacter = lock.part, lock.character
	local keep = target ~= nil and target.Parent ~= nil and targetCharacter ~= nil and targetCharacter.Parent ~= nil
	if keep then
		local lockedHumanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
		if lockedHumanoid and lockedHumanoid.Health <= 0 then
			silent.pauseUntil = os.clock() + 0.45 + math.random() * 0.45
			lock.part, lock.character = nil, nil
			silent.info = "cooling down after a kill"
			return
		end
	end
	if keep then
		local lockedPlayer = playersService:GetPlayerFromCharacter(targetCharacter)
		keep = not (lockedPlayer and (isTeammate(lockedPlayer) or teamState.isProtected(lockedPlayer)))
	end
	if keep then
		local humanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
		local screenPos, onScreen = currentCamera:WorldToViewportPoint(getAimPoint(target, targetCharacter))
		local origin = getAimOrigin()
		keep = humanoid ~= nil and humanoid.Health > 0 and onScreen
			and (Vector2.new(screenPos.X, screenPos.Y) - Vector2.new(origin.X, origin.Y)).Magnitude <= silent.fovRadius()
			and silent.clear(target, targetCharacter)
	end
	if not keep then
		silent.opts.fov = silent.fovRadius()
		-- Head or body is rolled once per new target, so not every shot is a headshot.
		silent.opts.part = (Config.silent.head and math.random(100) <= Config.silent.headChance) and "Head" or "HumanoidRootPart"
		target, targetCharacter = getClosestTarget(true, nil, false, silent.clear, silent.opts)
		lock.part, lock.character = target, targetCharacter
	end
	if not target then
		silent.info = "no enemy inside the blue circle"
		return
	end

	silent.lastShot = os.clock()
	-- Hit chance is rolled once per shot.
	if math.random(100) > Config.silent.hitChance then
		silent.info = "shot left normal (accuracy roll)"
		return
	end

	-- Smooth correction: leave the shot alone when the crosshair is already inside the hit zone,
	-- otherwise turn it only as far as needed to land inside that zone (not on the exact center).
	local look = currentCamera.CFrame.LookVector
	local position = currentCamera.CFrame.Position
	local toTarget = getAimPoint(target, targetCharacter) - position
	local distance = math.max(toTarget.Magnitude, 1)
	local direction = toTarget.Unit
	local radius = target.Name == "Head" and 0.45 or 0.8
	local power = math.clamp(Config.silent.power, 1, 10)
	local zone = math.clamp(0.8 - power * 0.045, 0.35, 0.8)
	local tolerance = math.atan(radius * zone * (0.6 + 0.4 * math.random()) / distance)
	local angle = math.acos(math.clamp(look:Dot(direction), -1, 1))
	if angle <= tolerance then
		silent.info = "already on target"
		return
	end

	-- The anti-cheat reports a shot that sits more than ~6 degrees away from the camera both before and after the shot.
	-- Never bend further than a small, randomised cap (hard limit 5 degrees, wide mode included).
	local bendCap = math.clamp(Config.silent.maxBend, 1, 5) * (0.65 + 0.35 * math.random())
	if angle - tolerance > math.rad(bendCap) then
		silent.info = "enemy too far off, aim a bit closer"
		return
	end

	local axis = look:Cross(direction)
	if axis.Magnitude < 1e-4 then
		return
	end

	local newLook = CFrame.fromAxisAngle(axis.Unit, angle - tolerance):VectorToWorldSpace(look)
	silent.info = string.format("bullet bent %.1f deg", math.deg(angle - tolerance))
	return CFrame.lookAt(position, position + newLook)
end

function silent.install()
	if not (hookmetamethod and newcclosure) then
		warn("Silent aim needs hookmetamethod + newcclosure.")
		return
	end

	local hook = newcclosure(function(self, key)
		if key == "CFrame" and Config.silent.enabled and not silent.busy and rawequal(self, currentCamera)
			and not (checkcaller and checkcaller()) and silent.fromShoot() then
			silent.busy = true
			local ok, result = pcall(silent.resolve)
			silent.busy = false
			if ok and result then
				return result
			end
		end

		return silent.old(self, key)
	end)
	pcall(setstackhidden, hook, true)

	local ok, old = pcall(hookmetamethod, game, "__index", hook)
	if ok and old then
		silent.old, silent.hooked = old, true
	end
end

function silent.remove()
	if silent.hooked and hookmetamethod then
		-- Keep behaving as the original even if the hook cannot be removed.
		silent.hooked = false
		pcall(hookmetamethod, game, "__index", silent.old)
	end
end

------------------------------------------------------------------
-- World ESP: body bags / corpses (with contents once seen) and loose loot items.
------------------------------------------------------------------
local worldTargets = {}
local worldLabels = {}
local worldFrame = 0
local bagContents = setmetatable({}, { __mode = "k" })
local openedBag

---Item definitions (name / rarity / price) from the game's own Inventory module.
local getInventoryItems
do
	local items, tried
	getInventoryItems = function()
		if items or tried then
			return items or {}
		end

		tried = true
		pcall(function()
			local sharedFolder = replicatedFirst:WaitForChild("RobRunShared", 2)
			local module = sharedFolder and sharedFolder:FindFirstChild("Inventory")
			if not module then
				return
			end

			if setthreadidentity then
				setthreadidentity(2)
			end
			local ok, data = pcall(require, module)
			if setthreadidentity then
				setthreadidentity(8)
			end

			if ok and type(data) == "table" and type(data.Items) == "table" then
				items = data.Items
			end
		end)

		-- Fallback: some executors only allow require on modules they list themselves.
		if not items and getloadedmodules then
			pcall(function()
				for _, module in ipairs(getloadedmodules()) do
					if module.Name == "Inventory" and module:IsDescendantOf(replicatedFirst) then
						local ok, data = pcall(require, module)
						if ok and type(data) == "table" and type(data.Items) == "table" then
							items = data.Items
							return
						end
					end
				end
			end)
		end

		return items or {}
	end
end

local function getItemInfo(id)
	local info = getInventoryItems()[id]
	return type(info) == "table" and info or nil
end

---Name and count of one container slot sent by the server (slot fields: id, n).
local function entryInfo(entry)
	if type(entry) ~= "table" then
		return
	end

	local id = entry.id or entry.Id or entry.Name or entry.name
	if id == nil then
		return
	end

	local info = getItemInfo(id)
	return tostring(info and info.Name or id), tonumber(entry.n or entry.Count or entry.count) or 1
end

---Group entries by name into short display lines (max 8).
local function summarizeItems(items)
	local order, counts = {}, {}
	for _, entry in ipairs(items) do
		local name, count = entryInfo(entry)
		if name then
			if not counts[name] then
				counts[name] = 0
				order[#order + 1] = name
			end
			counts[name] = counts[name] + count
		end
	end

	local lines = {}
	for index, name in ipairs(order) do
		if index > 8 then
			lines[#lines + 1] = string.format("+%d more", #order - 8)
			break
		end
		lines[#lines + 1] = counts[name] > 1 and string.format("%s x%d", name, counts[name]) or name
	end

	return lines
end

local function isCorpsePart(part)
	local fullName = part:GetFullName():lower()
	return fullName:find("corpse") ~= nil or fullName:find("body") ~= nil
end

local function getInstancePosition(instance)
	return instance:IsA("Model") and instance:GetPivot().Position or instance.Position
end

local function getItemName(part)
	local object = part:GetAttribute("UseObject")
	if type(object) == "string" and object ~= "" then
		return object
	end

	return part.Name
end

---Contents exposed directly on the bag as an attribute (if the game provides any).
local function readAttributeContents(instance)
	for name, value in pairs(instance:GetAttributes()) do
		local lower = name:lower()
		if type(value) == "string" and value ~= "" and (lower:find("item") or lower:find("loot") or lower:find("content")) then
			return { value:sub(1, 48) }
		end
	end
end

local function getBagLines(instance)
	local cached = bagContents[instance]
	if cached then
		return cached
	end

	return readAttributeContents(instance)
end

---All bags / corpses currently known (loot bag folder + searchable corpses).
local function collectBags()
	local bags = {}
	local folder = workspace:FindFirstChild("RobRunLootBags")
	for _, child in ipairs(folder and folder:GetChildren() or {}) do
		if child:IsA("Model") or child:IsA("BasePart") then
			bags[#bags + 1] = child
		end
	end

	for _, target in ipairs(worldTargets) do
		if target.kind == "bag" and target.instance.Parent then
			bags[#bags + 1] = target.instance
		end
	end

	return bags
end

local function findNearestBag()
	local root = getRoot()
	if not root then
		return
	end

	local best, bestDistance = nil, 30
	for _, bag in ipairs(collectBags()) do
		local distance = (getInstancePosition(bag) - root.Position).Magnitude
		if distance < bestDistance then
			best, bestDistance = bag, distance
		end
	end

	return best
end

---True while a bag / corpse / safe window is open. closeBagNow asks the server to close it
---(the server echoes Close and the game shuts its own window).
local searchOpen = false

local function closeBagNow()
	if Remotes.search then
		Remotes.search:FireServer("Close")
	end
end

---Remember what the server shows when a container is opened (Open / Add / Close).
local function onSearchEvent(kind, first, second, third)
	if kind == "Open" then
		searchOpen, bagState.open, bagState.full, bagState.slots = true, true, false, {}
		if type(second) == "table" then
			for _, slot in ipairs(second) do
				if type(slot) == "table" and slot.i ~= nil then
					bagState.slots[slot.i] = { id = slot.id, n = slot.n or 1 }
				end
			end
		end
	elseif kind == "Add" and type(first) == "table" and first.i ~= nil then
		bagState.slots[first.i] = { id = first.id, n = first.n or 1 }
	elseif kind == "Reveal" and bagState.slots[first] then
		bagState.slots[first].id, bagState.slots[first].n = second, third or 1
	elseif kind == "Full" then
		bagState.full = true
	elseif kind == "Close" then
		searchOpen, bagState.open = false, false
	end

	local ok = pcall(function()
		if kind == "Open" then
			openedBag = findNearestBag()
			if openedBag and type(second) == "table" then
				bagContents[openedBag] = summarizeItems(second)
			end

			-- Contents are recorded above, so the window can shut right away (skipped while the auto looter drives it).
			if Config.quick.autoCloseBag then
				task.delay(0.15, function()
					if searchOpen and not status.searching then
						closeBagNow()
					end
				end)
			end
		elseif kind == "Add" and openedBag and type(first) == "table" then
			local lines = bagContents[openedBag] or {}
			local name, count = entryInfo(first)
			if name then
				lines[#lines + 1] = count > 1 and string.format("%s x%d", name, count) or name
				bagContents[openedBag] = lines
			end
		elseif kind == "Close" then
			openedBag = nil
		end
	end)

	if not ok then
		openedBag = nil
	end
end

---Auto loot bag: walks to dropped loot bags, opens them and takes only the rarities you picked.
local bagLootLoop
do
local RARITY_KEYS = { Common = "common", Uncommon = "uncommon", Rare = "rare", Epic = "epic", Exotic = "exotic", Legendary = "legendary" }
local bagSkip = setmetatable({}, { __mode = "k" })
local bagFails = setmetatable({}, { __mode = "k" })

local function isWantedItem(id)
	local info = getItemInfo(id)
	local rarityKey = info and RARITY_KEYS[info.Rarity] or "unknown"
	if not Config.bagLoot[rarityKey] then
		return false
	end

	local price = info and tonumber(info.Price)
	return not (price and price < Config.bagLoot.minPrice)
end

local function findBagUsePart(bag)
	if bag:IsA("BasePart") then
		return bag
	end

	for _, descendant in ipairs(bag:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant:GetAttribute("UseAction") then
			return descendant
		end
	end

	return bag.PrimaryPart or bag:FindFirstChildWhichIsA("BasePart", true)
end

---Take every wanted slot of the open window (waits for hidden slots to be revealed by the search).
local function takeWantedFromOpenBag()
	local deadline = os.clock() + 12
	while bagState.open and not bagState.full and os.clock() < deadline do
		local pending = false
		for index, slot in pairs(bagState.slots) do
			if not slot.taken then
				if slot.id == nil then
					pending = true
				else
					slot.taken = true
					if isWantedItem(slot.id) then
						Remotes.search:FireServer("Take", index)
						task.wait(0.12)
					end
				end
			end
		end

		if not pending then
			break
		end
		task.wait(0.25)
	end
end

bagState.takeWanted = takeWantedFromOpenBag

bagLootLoop = function()
	while running do
		task.wait(0.4)
		local settings = Config.bagLoot
		local root = getRoot()
		if not settings.auto or status.selling or not root or not Remotes.search then
			continue
		end

		if searchOpen or getSeatedCar() then
			continue
		end

		-- No walking: you go to the bag, and once it is within reach it is opened and looted automatically.
		local folder = workspace:FindFirstChild("RobRunLootBags")
		local best, bestDistance
		for _, bag in ipairs(folder and folder:GetChildren() or {}) do
			if (bag:IsA("Model") or bag:IsA("BasePart")) and (bagSkip[bag] or 0) <= os.clock() then
				local distance = (getInstancePosition(bag) - root.Position).Magnitude
				if distance <= settings.openDist and (not bestDistance or distance < bestDistance) then
					best, bestDistance = bag, distance
				end
			end
		end

		local usePart = best and findBagUsePart(best)
		if not usePart then
			continue
		end

		status.text = next(getInventoryItems()) and "Looting bag" or "Looting bag (item catalog missing, rarity unknown)"
		status.searching = true
		useObject(usePart)

		local openDeadline = os.clock() + 3
		while not searchOpen and os.clock() < openDeadline do
			task.wait(0.05)
		end

		if searchOpen then
			takeWantedFromOpenBag()
			if settings.closeAfter then
				closeBagNow()
			end
			-- Inventory full: look again in 30s (after selling); otherwise this bag is done.
			bagSkip[best] = bagState.full and os.clock() + 30 or math.huge
		else
			bagFails[best] = (bagFails[best] or 0) + 1
			bagSkip[best] = bagFails[best] >= 2 and math.huge or os.clock() + 5
		end

		status.searching = false
	end
end
end

---Rebuild the list of drawable world targets.
local function scanWorld()
	local found = {}
	local origin = currentCamera.CFrame.Position
	local range = Config.world.maxDist * 1.25

	local function add(instance, kind, label)
		local distance = (getInstancePosition(instance) - origin).Magnitude
		if distance <= range then
			found[#found + 1] = { instance = instance, kind = kind, label = label, isModel = instance:IsA("Model"), distance = distance }
		end
	end

	if Config.world.bags then
		local folder = workspace:FindFirstChild("RobRunLootBags")
		for _, child in ipairs(folder and folder:GetChildren() or {}) do
			if child:IsA("Model") or child:IsA("BasePart") then
				add(child, "bag", "Body Bag")
			end
		end
	end

	local worldLoot = workspace:FindFirstChild("RobRunWorldLoot")
	for _, part in ipairs(worldLoot and worldLoot:GetDescendants() or {}) do
		if not part:IsA("BasePart") then
			continue
		end

		local action = part:GetAttribute("UseAction")
		if K.SEARCH_ACTIONS[action] then
			if Config.world.bags and isCorpsePart(part) then
				add(part, "bag", "Corpse")
			end
		elseif K.LOOT_ACTIONS[action] and Config.world.items then
			add(part, "item", getItemName(part))
		end
	end

	if Config.world.items then
		local city = workspace:FindFirstChild("RobRunPlay")
		city = city and city:FindFirstChild("City")
		local lootFolder = city and city:FindFirstChild("Loot")
		for _, part in ipairs(lootFolder and lootFolder:GetChildren() or {}) do
			if part:IsA("BasePart") and K.LOOT_ACTIONS[part:GetAttribute("UseAction")] then
				add(part, "item", getItemName(part))
			end
		end
	end

	if #found > 250 then
		table.sort(found, function(a, b)
			return a.distance < b.distance
		end)
		for index = #found, 251, -1 do
			found[index] = nil
		end
	end

	worldTargets = found

	-- Drop labels of targets that no longer exist.
	local alive = {}
	for _, target in ipairs(found) do
		alive[target.instance] = true
	end
	for key, label in pairs(worldLabels) do
		if not alive[key] then
			label:Destroy()
			worldLabels[key] = nil
		end
	end
end

local function getWorldLabel(key, color)
	local label = worldLabels[key]
	if not label then
		label = create("TextLabel", {
			BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextStrokeTransparency = 0.3,
			TextStrokeColor3 = Color3.new(0, 0, 0), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 5,
		}, espGui)
		worldLabels[key] = label
	end

	label.TextColor3 = color
	return label
end

local function worldStep()
	worldFrame = worldFrame + 1
	if not (Config.world.bags or Config.world.items) or not espGui then
		for _, label in pairs(worldLabels) do
			label.Visible = false
		end
		return
	end

	local cameraPosition = currentCamera.CFrame.Position
	local seen = {}
	for _, target in ipairs(worldTargets) do
		local instance = target.instance
		if not instance.Parent then
			continue
		end
		if target.kind == "bag" and not Config.world.bags or target.kind == "item" and not Config.world.items then
			continue
		end

		local position = getInstancePosition(instance)
		local distance = (position - cameraPosition).Magnitude
		if distance > Config.world.maxDist then
			continue
		end

		local screen = currentCamera:WorldToViewportPoint(position)
		if screen.Z <= 0 then
			continue
		end

		local lines = { string.format("%s  %dm", target.label, math.floor(distance)) }
		if target.kind == "bag" and Config.world.bagItems then
			local contents = getBagLines(instance)
			if contents then
				for _, line in ipairs(contents) do
					lines[#lines + 1] = "• " .. line
				end
			else
				lines[#lines + 1] = "(open to see items)"
			end
		end

		local label = getWorldLabel(instance, target.kind == "bag" and K.COLOR_BAG or K.COLOR_LOOT)
		label.Size = UDim2.fromOffset(240, 14 * #lines)
		label.Text = table.concat(lines, "\n")
		label.Position = UDim2.fromOffset(screen.X, screen.Y)
		label.Visible = true
		seen[instance] = true
	end

	for key, label in pairs(worldLabels) do
		if not seen[key] then
			label.Visible = false
		end
	end
end

local function worldLoop()
	while running do
		if Config.world.bags or Config.world.items then
			pcall(scanWorld)
		end
		task.wait(1.5)
	end
end

------------------------------------------------------------------
-- Gun mods: auto fire calls the game's own shoot closure (no synthetic input, device mode never changes).
------------------------------------------------------------------
local shootFunction
local shootSearchStamp = 0
-- FireServer is cached as an upvalue since the update, so it is no longer a constant of the shoot closure.
local SHOOT_CONSTANTS = { "RobRunWeapon", "rc556", "dry", "spread", "rpm", "Orthonormalize" }

local function hasConstants(func)
	local ok, constants = pcall(debug.getconstants, func)
	if not ok or type(constants) ~= "table" then
		return false
	end

	-- Tolerate one constant moving in a future patch, but never match a different function.
	local found = 0
	for _, name in ipairs(SHOOT_CONSTANTS) do
		if table.find(constants, name) then
			found = found + 1
		end
	end

	return found >= #SHOOT_CONSTANTS - 1 and table.find(constants, "dry") ~= nil
end

---Locate the combat client's shoot closure by its constants (retries every 3s).
local function findShootFunction()
	if shootFunction then
		return shootFunction
	end
	if os.clock() - shootSearchStamp < 3 then
		return
	end
	shootSearchStamp = os.clock()

	if filtergc then
		shootFunction = safe(filtergc, "function", { Constants = SHOOT_CONSTANTS, IgnoreExecutor = true }, true)
	end

	if not shootFunction and getgc and debug.getconstants then
		for _, candidate in ipairs(getgc(false)) do
			if type(candidate) == "function" and (not isexecutorclosure or not isexecutorclosure(candidate)) and hasConstants(candidate) then
				shootFunction = candidate
				break
			end
		end
	end

	return shootFunction
end

silent.getShoot = findShootFunction

local combatModule
local fireLock = {}
local fireState = { bloom = 0, stamp = os.clock(), nextShot = 0 }
local HEAD_RADIUS, BODY_RADIUS = aimLock.headRadius, aimLock.bodyRadius

---The game's own weapon table (same module the combat client reads).
local function getCombatModule()
	if combatModule ~= nil then
		return combatModule or nil
	end

	combatModule = false
	pcall(function()
		local sharedFolder = replicatedFirst:FindFirstChild("RobRunShared")
		local target = sharedFolder and sharedFolder:FindFirstChild("Combat")
		if target and setthreadidentity then
			setthreadidentity(2)
			local ok, loaded = pcall(require, target)
			setthreadidentity(8)
			if ok and type(loaded) == "table" then
				combatModule = loaded
			end
		end
	end)

	return combatModule or nil
end

local function getWeaponConfig()
	local character = localPlayer.Character
	local weaponId = character and character:GetAttribute("RobRunWeapon")
	local combat = getCombatModule()
	if not (weaponId and combat and combat.get) then
		return
	end

	local ok, config = pcall(combat.get, weaponId)
	return ok and type(config) == "table" and config or nil
end

---Spread in degrees the game will apply to the next shot (same formula as the combat client).
local function estimateSpread(config)
	local now = os.clock()
	fireState.bloom = math.max(0, fireState.bloom - (now - fireState.stamp) * 6)
	fireState.stamp = now

	local humanoid = getHumanoid()
	local aiming = localPlayer:GetAttribute("RobRunAiming") == true
	local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	local base = tonumber(config.Spread or config.spread) or 1.5
	return base * (aiming and 0.5 or 1) * (moving and 1.35 or 1) + fireState.bloom
end

local function autoFireStep(deltaTime)
	if not Config.gun.autoFire or not isArmed() or localPlayer:GetAttribute("RobRunInMenu") ~= false or getSeatedCar() then
		fireLock.part, fireLock.character = nil, nil
		aimLock.auto.reactAt = nil
		return
	end

	local shoot = findShootFunction()
	if not shoot then
		return
	end

	local part, character = acquireTarget(fireLock, Config.gun.useFov, Config.gun.fireDist)
	if not part then
		aimLock.auto.reactAt = nil
		return
	end

	local cameraPosition = currentCamera.CFrame.Position
	local aimPoint = getAimPoint(part, character)
	local direction = aimPoint - cameraPosition
	local distance = math.max(direction.Magnitude, 1)
	local hitRadius = part.Name == "Head" and HEAD_RADIUS or BODY_RADIUS

	-- Silent aim on: the bullet is bent to the target, so only the target being inside the silent FOV matters.
	-- Silent aim off: pull the camera onto the target, then fire once the crosshair is on it.
	local silentOn = Config.silent.enabled and silent.hooked
	if silentOn then
		local origin = getAimOrigin()
		local screenPos, onScreen = currentCamera:WorldToViewportPoint(aimPoint)
		if not onScreen or (Vector2.new(screenPos.X, screenPos.Y) - Vector2.new(origin.X, origin.Y)).Magnitude > silent.fovRadius() then
			return
		end
	end

	-- Close the gap with the slow human-like pull; shoot only once the crosshair is on the target (or, with silent
	-- aim, close enough that the bullet needs a tiny correction, always below the silent bend cap).
	local lookAngle = math.deg(math.acos(math.clamp(currentCamera.CFrame.LookVector:Dot(direction.Unit), -1, 1)))
	local tolerance = math.clamp(math.deg(math.atan(hitRadius * 0.8 / distance)), 0.4, 6)
	local reach = silentOn and (tolerance + math.clamp(Config.silent.maxBend, 1, 5) * 0.5) or tolerance * 1.4
	if lookAngle > reach then
		local newLook = aimLock.pull(
			aimLock.auto, currentCamera.CFrame, aimPoint, hitRadius, deltaTime,
			Config.aim.strength, Config.aim.speed * 1.2, 1.6
		)
		if newLook then
			currentCamera.CFrame = CFrame.lookAt(cameraPosition, cameraPosition + newLook)
		end
		return
	end

	-- Keep tracking a moving target while shooting, so the crosshair does not fall off between shots.
	local trackLook = aimLock.pull(
		aimLock.auto, currentCamera.CFrame, aimPoint, hitRadius, deltaTime,
		Config.aim.strength, Config.aim.speed * 1.2, 1.6
	)
	if trackLook then
		currentCamera.CFrame = CFrame.lookAt(cameraPosition, cameraPosition + trackLook)
	end

	local now = os.clock()
	if now < fireState.nextShot then
		return
	end

	local config = getWeaponConfig()
	if config and Config.gun.accurate then
		-- Wait while the shot cone is wider than the target; bloom recovers and fire resumes in bursts.
		local pellets = tonumber(config.Pellets or config.pellets) or 1
		local allowed = hitRadius * (pellets > 1 and 5 or 3)
		if distance * math.tan(math.rad(estimateSpread(config))) > allowed then
			return
		end
	end

	silent.ownShot = not silentOn
	local fired, failure = pcall(shoot)
	silent.ownShot = false
	if not fired and not fireState.warned then
		fireState.warned = true
		warn("Auto Fire: the shoot function failed: " .. tostring(failure))
	end
	autoShotStamp = now

	-- Mirror the game's bloom growth and fire-rate gate for our own shots.
	local rpm = config and tonumber(config.RPM or config.rpm) or 400
	local kind = config and (config.Type or config.type)
	fireState.nextShot = now + 60 / math.max(rpm, 30)
	fireState.bloom = math.min(4, fireState.bloom + (kind == "Rifle" and 0.35 or 0.9))
end

------------------------------------------------------------------
-- Enemy alert: banner at the top of the screen when an enemy enters the radius.
------------------------------------------------------------------
local alertLabel
local countLabel
local alertSound
local alertSoundStamp = 0
local countStamp = 0
local alertKnown = {}
local alertStamp = 0
local ARROWS = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }

---Build a short two-tone beep as a 16-bit mono WAV (no external asset needed).
local function buildBeepWav()
	local rate, chunks = 22050, {}
	local tones = { { 880, 0.12 }, { 0, 0.04 }, { 1175, 0.18 } }
	for _, tone in ipairs(tones) do
		local count = math.floor(rate * tone[2])
		for index = 0, count - 1 do
			local value = 0
			if tone[1] > 0 then
				local envelope = math.min(1, (index + 1) / 200, (count - index) / 200)
				value = math.sin(2 * math.pi * tone[1] * index / rate) * envelope * 0.8
			end
			chunks[#chunks + 1] = string.pack("<i2", math.floor(value * 32767))
		end
	end

	local data = table.concat(chunks)
	return "RIFF" .. string.pack("<I4", 36 + #data) .. "WAVEfmt " .. string.pack("<I4I2I2I4I4I2I2", 16, 1, 1, rate, rate * 2, 2, 16) .. "data" .. string.pack("<I4", #data) .. data
end

---Create the alert sound; stays nil if the executor lacks writefile / getcustomasset.
local function createAlertSound()
	if not (writefile and getcustomasset) then
		return
	end

	safe(function()
		if makefolder and isfolder and not isfolder(K.CONFIG_FOLDER) then
			makefolder(K.CONFIG_FOLDER)
		end

		local path = K.CONFIG_FOLDER .. "/alert_v1.wav"
		if not (isfile and isfile(path)) then
			writefile(path, buildBeepWav())
		end

		local sound = Instance.new("Sound")
		sound.Name = "PotentAlert"
		sound.SoundId = getcustomasset(path)
		sound.Parent = soundService
		alertSound = sound
	end)
end

local function playAlertSound(force)
	if not alertSound or not (force or Config.alert.sound) then
		return
	end
	if not force and os.clock() - alertSoundStamp < 1.5 then
		return
	end

	alertSoundStamp = os.clock()
	alertSound.Volume = Config.alert.volume
	pcall(function()
		alertSound.TimePosition = 0
		alertSound:Play()
	end)
end

---Player counter at the top of the screen.
local function hudStep()
	if not countLabel then
		return
	end
	if not Config.hud.playerCount then
		countLabel.Visible = false
		return
	end
	if os.clock() - countStamp < 0.5 then
		return
	end
	countStamp = os.clock()

	local total, cops = 0, 0
	for _, player in ipairs(playersService:GetPlayers()) do
		total = total + 1
		if getRole(player) == "Cop" then
			cops = cops + 1
		end
	end

	countLabel.Text = string.format("Players: %d   |   Police: %d   |   Criminals: %d", total, cops, total - cops)
	countLabel.Visible = true
end

local function alertStep()
	if not alertLabel then
		return
	end
	if not Config.alert.enabled then
		alertLabel.Visible = false
		return
	end
	if os.clock() - alertStamp < 0.2 then
		return
	end
	alertStamp = os.clock()

	local root = getRoot()
	if not root then
		alertLabel.Visible = false
		return
	end

	local nearest, nearestRoot, nearestDistance, count = nil, nil, math.huge, 0
	local seen, isNew = {}, false
	for _, player in ipairs(playersService:GetPlayers()) do
		local character = player ~= localPlayer and player.Character
		local enemyRoot = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (enemyRoot and humanoid and humanoid.Health > 0) then
			continue
		end

		local isCop = getRole(player) == "Cop"
		if isCop and not Config.alert.police or not isCop and not Config.alert.criminals then
			continue
		end

		local distance = (enemyRoot.Position - root.Position).Magnitude
		if distance > Config.alert.radius then
			continue
		end

		count = count + 1
		seen[player] = true
		isNew = isNew or not alertKnown[player]
		if distance < nearestDistance then
			nearest, nearestRoot, nearestDistance = player, enemyRoot, distance
		end
	end
	alertKnown = seen

	if not nearest then
		alertLabel.Visible = false
		return
	end

	local cframe = currentCamera.CFrame
	local offset = nearestRoot.Position - cframe.Position
	local angle = math.deg(math.atan2(offset:Dot(cframe.RightVector), offset:Dot(cframe.LookVector)))
	local arrow = ARROWS[(math.floor((angle + 22.5) / 45) % 8) + 1]
	local isCop = getRole(nearest) == "Cop"

	alertLabel.Text = string.format("⚠ %s %s  %dm%s", arrow, nearest.DisplayName .. (isCop and " [POLICE]" or ""), math.floor(nearestDistance), count > 1 and string.format("  (+%d)", count - 1) or "")
	alertLabel.TextColor3 = isCop and Color3.fromRGB(150, 190, 255) or Color3.fromRGB(255, 120, 120)
	alertLabel.Visible = true

	if isNew then
		playAlertSound()
		alertLabel.BackgroundTransparency = 0
		tweenService:Create(alertLabel, TweenInfo.new(0.5), { BackgroundTransparency = 0.35 }):Play()
	end
end

------------------------------------------------------------------
-- No recoil: patches the game's own Recoil module so shots add no kick/camera motion.
------------------------------------------------------------------
local patchedRecoil = setmetatable({}, { __mode = "k" })

local function patchInstance(instance)
	if patchedRecoil[instance] then
		return
	end

	local originalShot = instance.shot
	patchedRecoil[instance] = true
	instance.shot = function(...)
		if Config.combat.noRecoil then
			return
		end
		return originalShot(...)
	end
end

local function patchRecoil()
	local module
	pcall(function()
		local sharedFolder = replicatedFirst:WaitForChild("RobRunShared", 5)
		local target = sharedFolder and sharedFolder:FindFirstChild("Recoil")
		setthreadidentity(2)
		module = target and require(target)
		setthreadidentity(8)
	end)

	-- Future instances (weapon swaps) are wrapped on creation.
	if type(module) == "table" and not patchedRecoil[module] then
		patchedRecoil[module] = true
		local originalNew = module.new
		module.new = function(...)
			local instance = originalNew(...)
			patchInstance(instance)
			return instance
		end
	end

	-- Instance the combat client already created.
	while running do
		if Config.combat.noRecoil and getgc then
			for _, candidate in ipairs(getgc(true)) do
				if type(candidate) == "table" and rawget(candidate, "shot") and rawget(candidate, "step") and rawget(candidate, "kick") ~= nil then
					patchInstance(candidate)
				end
			end
		end
		task.wait(5)
	end
end

------------------------------------------------------------------
-- UI (dark glass, cyan + purple). Everything lives in the UI table to stay below the local variable limit.
------------------------------------------------------------------
local screenGui

local UI = {
	pages = {}, tabs = {}, items = {}, counters = {}, refresh = {}, friends = {}, avatars = {},
	current = nil, dragging = nil, started = os.time(), dt = 1 / 60,
	size = Vector2.new(600, 380), collapsed = false, large = false,
}

-- Tab icons (emoji). Swap them here if your device shows boxes instead.
K.TAB_ICONS = {
	Home = "🏠", ESP = "👁", World = "🌍", Drive = "🚗", Loot = "💰",
	["Sell & Shop"] = "🛒", Garage = "🔧", Combat = "🎯", Move = "🏃", Config = "⚙️",
}

------------------------------------------------------------------
-- Small builders.
------------------------------------------------------------------

---Create a GuiObject without the default black border.
function UI.new(className, props, parent)
	local merged = { BorderSizePixel = 0 }
	for key, value in pairs(props) do
		merged[key] = value
	end

	return create(className, merged, parent)
end

function UI.round(parent, radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, parent)
end

function UI.stroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Color = color or K.COLOR_LINE, Thickness = thickness or 1, Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

function UI.gradient(parent, rotation, from, to)
	return create("UIGradient", {
		Rotation = rotation or 0, Color = ColorSequence.new(from or K.COLOR_ACCENT, to or K.COLOR_ACCENT2),
	}, parent)
end

function UI.label(parent, props)
	local merged = {
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = K.COLOR_TEXT,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "",
	}
	for key, value in pairs(props) do
		merged[key] = value
	end

	return UI.new("TextLabel", merged, parent)
end

function UI.card(parent, props, noStroke)
	local merged = { BackgroundColor3 = K.COLOR_ITEM }
	for key, value in pairs(props) do
		merged[key] = value
	end

	local card = UI.new("Frame", merged, parent)
	UI.round(card, 12)
	if not noStroke then
		UI.stroke(card, K.COLOR_LINE, 1, 0.35)
	end

	return card
end

---Small stat box (title + value). Returns the box and its value label.
function UI.tile(parent, title, props)
	local merged = { BackgroundColor3 = K.COLOR_PANEL }
	for key, value in pairs(props or {}) do
		merged[key] = value
	end

	local tile = UI.new("Frame", merged, parent)
	UI.round(tile, 8)
	UI.stroke(tile, K.COLOR_LINE, 1, 0.5)
	UI.label(tile, {
		Size = UDim2.new(1, -12, 0, 14), Position = UDim2.fromOffset(8, 5), Text = title, TextSize = 10,
		TextColor3 = K.COLOR_DIM, Font = Enum.Font.GothamMedium, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local value = UI.label(tile, {
		Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(8, 19), Text = "-", TextSize = 15,
		Font = Enum.Font.GothamBold, TextTruncate = Enum.TextTruncate.AtEnd,
	})

	return tile, value
end

---Pill badge that grows with its text. Returns the text label and the badge frame.
function UI.badge(parent, text, color, order)
	local badge = UI.new("Frame", {
		Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = color,
		BackgroundTransparency = 0.85, LayoutOrder = order or 0,
	}, parent)
	UI.round(badge, 6)
	local badgeStroke = UI.stroke(badge, color, 1, 0.45)
	create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, badge)
	local label = UI.label(badge, {
		Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, Text = text, Font = Enum.Font.GothamBold,
		TextSize = 10, TextColor3 = color,
	})

	return label, badge, badgeStroke
end

function UI.bump(page)
	local value = (UI.counters[page] or 0) + 1
	UI.counters[page] = value
	return value
end

---Remember a row so the search box can filter it. A nil key marks static rows (headers, notes) that hide while searching.
function UI.register(page, frame, key)
	local list = UI.items[page]
	if not list then
		list = {}
		UI.items[page] = list
	end

	list[#list + 1] = { frame = frame, key = key and key:lower() or nil }
end

function UI.applySearch()
	local page = UI.pages[UI.current]
	local list = page and UI.items[page]
	if not list then
		if UI.emptyLabel then
			UI.emptyLabel.Visible = false
		end
		return
	end

	local query = ((UI.searchBox and UI.searchBox.Text) or ""):lower():match("^%s*(.-)%s*$")
	local shown = 0
	for _, item in ipairs(list) do
		local visible = true
		if query ~= "" then
			visible = item.key ~= nil and item.key:find(query, 1, true) ~= nil
		end

		item.frame.Visible = visible
		if visible and item.key then
			shown = shown + 1
		end
	end

	if UI.emptyLabel then
		UI.emptyLabel.Visible = query ~= "" and shown == 0
	end
end

---Clear the search box right now (the changed signal can be deferred, so the filter is re-applied by hand).
function UI.resetSearch()
	if UI.searchBox and UI.searchBox.Text ~= "" then
		UI.searchBox.Text = ""
	end
	UI.applySearch()
end

------------------------------------------------------------------
-- Tabs.
------------------------------------------------------------------
function UI.selectTab(name)
	if not UI.pages[name] then
		return
	end

	UI.resetSearch()
	UI.current = name
	for tabName, page in pairs(UI.pages) do
		local active = tabName == name
		local tab = UI.tabs[tabName]
		page.Visible = active
		tab.bar.Visible = active
		tab.bg.BackgroundTransparency = active and 0 or 1
		tab.icon.TextTransparency = active and 0 or 0.4
		tab.text.TextColor3 = active and K.COLOR_TEXT or K.COLOR_DIM
	end

	if UI.title then
		UI.title.Text = name
	end
	if UI.searchHolder then
		UI.searchHolder.Visible = name ~= "Home"
	end
	UI.applySearch()
end

function UI.addTab(name, order)
	local page = UI.new("ScrollingFrame", {
		Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 3,
		ScrollBarImageColor3 = K.COLOR_ACCENT, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never, Visible = false,
	}, UI.pageHolder)
	create("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, page)
	create("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, page)
	UI.pages[name] = page

	local button = UI.new("TextButton", {
		Name = name, Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		LayoutOrder = order,
	}, UI.tabList)
	local bg = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = K.COLOR_ITEM_HI, BackgroundTransparency = 1,
	}, button)
	UI.round(bg, 10)
	local bar = UI.new("Frame", {
		Size = UDim2.fromOffset(3, 24), Position = UDim2.new(0, 0, 0.5, -12), BackgroundColor3 = K.WHITE, Visible = false,
	}, button)
	UI.round(bar, 2)
	UI.gradient(bar, 90)
	local icon = UI.label(button, {
		Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 4), Text = K.TAB_ICONS[name] or "•", TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local text = UI.label(button, {
		Size = UDim2.new(1, -4, 0, 14), Position = UDim2.fromOffset(2, 27), Text = name, TextSize = 10,
		Font = Enum.Font.GothamMedium, TextColor3 = K.COLOR_DIM, TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	UI.tabs[name] = { button = button, bar = bar, bg = bg, icon = icon, text = text }
	connect(button.MouseButton1Click, function()
		UI.selectTab(name)
	end)

	return page
end

------------------------------------------------------------------
-- Controls.
------------------------------------------------------------------
function UI.addHeader(page, text)
	local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = UI.bump(page) }, page)
	local mark = UI.new("Frame", {
		Size = UDim2.fromOffset(3, 12), Position = UDim2.new(0, 2, 0.5, -6), BackgroundColor3 = K.WHITE,
	}, row)
	UI.round(mark, 2)
	UI.gradient(mark, 90)
	UI.label(row, {
		Size = UDim2.new(1, -14, 1, 0), Position = UDim2.fromOffset(12, 0), Text = text:upper(), Font = Enum.Font.GothamBold,
		TextSize = 11, TextColor3 = K.COLOR_ACCENT,
	})
	UI.register(page, row, nil)
end

function UI.addNote(page, text)
	local note = UI.label(page, {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = text, TextWrapped = true, TextSize = 12,
		TextColor3 = K.COLOR_DIM, LayoutOrder = UI.bump(page),
	})
	UI.register(page, note, nil)

	return note
end

---Status line (used by silent aim). Returns the label that gets updated.
function UI.addStatus(page, text)
	local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = K.COLOR_ITEM, LayoutOrder = UI.bump(page) }, page)
	UI.round(row, 10)
	UI.stroke(row, K.COLOR_LINE, 1, 0.4)
	local dot = UI.new("Frame", {
		Size = UDim2.fromOffset(8, 8), Position = UDim2.new(0, 12, 0.5, -4), BackgroundColor3 = K.COLOR_ACCENT2,
	}, row)
	UI.round(dot, 4)
	local label = UI.label(row, {
		Size = UDim2.new(1, -34, 1, 0), Position = UDim2.fromOffset(28, 0), Text = text, TextSize = 12,
		TextColor3 = K.COLOR_DIM, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	UI.register(page, row, nil)

	return label
end

---Every switch that shows the same config key registers here, so hotkeys and quick toggles stay in sync.
function UI.bindToggle(id, render)
	local list = UI.refresh[id]
	if not list then
		list = {}
		UI.refresh[id] = list
		status.toggles[id] = function()
			for _, callback in ipairs(list) do
				callback()
			end
		end
	end

	list[#list + 1] = render
end

function UI.setSwitch(pill, knob, on, instant, offX, onX)
	local pillProps = { BackgroundColor3 = on and K.WHITE or K.COLOR_LINE }
	local knobProps = {
		Position = UDim2.fromOffset(on and onX or offX, knob.Position.Y.Offset),
		BackgroundColor3 = on and K.WHITE or K.COLOR_DIM,
	}

	if instant then
		for key, value in pairs(pillProps) do
			pill[key] = value
		end
		for key, value in pairs(knobProps) do
			knob[key] = value
		end
		return
	end

	local info = TweenInfo.new(0.15, Enum.EasingStyle.Quad)
	tweenService:Create(pill, info, pillProps):Play()
	tweenService:Create(knob, info, knobProps):Play()
end

function UI.addToggle(page, label, group, key)
	local id = group .. "." .. key
	local row = UI.new("TextButton", {
		Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = K.COLOR_ITEM, Text = "", AutoButtonColor = false,
		LayoutOrder = UI.bump(page),
	}, page)
	UI.round(row, 10)
	local rowStroke = UI.stroke(row, K.COLOR_LINE, 1, 0.4)
	UI.register(page, row, label)
	UI.label(row, {
		Size = UDim2.new(1, -72, 1, 0), Position = UDim2.fromOffset(12, 0), Text = label, TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local pill = UI.new("Frame", {
		Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -50, 0.5, -10), BackgroundColor3 = K.COLOR_LINE,
	}, row)
	UI.round(pill, 10)
	UI.gradient(pill, 0)
	local knob = UI.new("Frame", {
		Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = K.COLOR_DIM,
	}, pill)
	UI.round(knob, 7)

	local function render(instant)
		local on = Config[group][key] == true
		UI.setSwitch(pill, knob, on, instant, 3, 21)

		local strokeProps = { Color = on and K.COLOR_ACCENT or K.COLOR_LINE, Transparency = on and 0.5 or 0.4 }
		if instant then
			rowStroke.Color, rowStroke.Transparency = strokeProps.Color, strokeProps.Transparency
		else
			tweenService:Create(rowStroke, TweenInfo.new(0.15), strokeProps):Play()
		end
	end

	render(true)
	UI.bindToggle(id, render)
	connect(row.MouseButton1Click, function()
		Config[group][key] = not Config[group][key]
		status.toggles[id]()
		saveConfig()
	end)
end

function UI.beginDrag(input, update, page)
	UI.dragging = { input = input, update = update, page = page }
	page.ScrollingEnabled = false
end

function UI.endDrag()
	local drag = UI.dragging
	if not drag then
		return
	end

	UI.dragging = nil
	drag.page.ScrollingEnabled = true
	saveConfig()
end

function UI.addSlider(page, label, group, key, minimum, maximum, step)
	local row = UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = K.COLOR_ITEM, LayoutOrder = UI.bump(page),
	}, page)
	UI.round(row, 10)
	UI.stroke(row, K.COLOR_LINE, 1, 0.4)
	UI.register(page, row, label)

	UI.label(row, {
		Size = UDim2.new(1, -96, 0, 24), Position = UDim2.fromOffset(12, 3), Text = label, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local valueLabel = UI.label(row, {
		Size = UDim2.fromOffset(66, 20), Position = UDim2.new(1, -78, 0, 5), BackgroundTransparency = 0,
		BackgroundColor3 = K.COLOR_BG, TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBold,
		TextSize = 12, TextColor3 = K.COLOR_ACCENT,
	})
	UI.round(valueLabel, 6)

	local bar = UI.new("Frame", {
		Size = UDim2.new(1, -24, 0, 8), Position = UDim2.new(0, 12, 0, 35), BackgroundColor3 = K.COLOR_BG,
	}, row)
	UI.round(bar, 4)
	local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = K.WHITE }, bar)
	UI.round(fill, 4)
	UI.gradient(fill, 0)
	local knob = UI.new("Frame", {
		Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = K.WHITE, ZIndex = 2,
	}, bar)
	UI.round(knob, 7)
	UI.stroke(knob, K.COLOR_ACCENT, 2, 0)

	-- Bigger invisible touch area around the bar.
	local hit = UI.new("TextButton", {
		Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 26), BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, ZIndex = 3,
	}, row)

	local factor = 1
	while factor < 10000 and math.abs(step * factor - math.floor(step * factor + 0.5)) > 1e-6 do
		factor = factor * 10
	end

	local function snap(value)
		value = math.clamp(minimum + math.floor((value - minimum) / step + 0.5) * step, minimum, maximum)
		return math.floor(value * factor + 0.5) / factor
	end

	local function render()
		local value = tonumber(Config[group][key]) or minimum
		local alpha = math.clamp((value - minimum) / (maximum - minimum), 0, 1)
		fill.Size = UDim2.fromScale(alpha, 1)
		knob.Position = UDim2.fromScale(alpha, 0.5)
		valueLabel.Text = string.format("%g", math.floor(value * factor + 0.5) / factor)
	end

	local function setFromX(x)
		local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		Config[group][key] = snap(minimum + (maximum - minimum) * alpha)
		render()
	end

	render()
	connect(hit.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		UI.beginDrag(input, setFromX, page)
		setFromX(input.Position.X)
	end)
end

function UI.addButton(page, label, callback, danger)
	local button = UI.new("TextButton", {
		Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = danger and K.COLOR_BAD or K.WHITE, Text = label,
		TextColor3 = danger and K.COLOR_TEXT or K.COLOR_ON_ACCENT, Font = Enum.Font.GothamBold, TextSize = 13,
		AutoButtonColor = true, LayoutOrder = UI.bump(page),
	}, page)
	UI.round(button, 10)
	if not danger then
		UI.gradient(button, 0)
	end
	UI.register(page, button, label)
	connect(button.MouseButton1Click, function()
		task.spawn(callback)
	end)

	return button
end

function UI.addCycle(page, label, group, key, options)
	local row = UI.new("TextButton", {
		Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = K.COLOR_ITEM, Text = "", AutoButtonColor = false,
		LayoutOrder = UI.bump(page),
	}, page)
	UI.round(row, 10)
	UI.stroke(row, K.COLOR_LINE, 1, 0.4)
	UI.register(page, row, label)
	UI.label(row, {
		Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(12, 0), Text = label, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local chip = UI.label(row, {
		Size = UDim2.fromOffset(126, 22), Position = UDim2.new(1, -136, 0.5, -11), BackgroundTransparency = 0,
		BackgroundColor3 = K.COLOR_BG, TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBold,
		TextSize = 11, TextColor3 = K.COLOR_ACCENT, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	UI.round(chip, 6)

	local function render()
		chip.Text = tostring(Config[group][key])
	end

	render()
	connect(row.MouseButton1Click, function()
		local index = table.find(options, Config[group][key]) or 0
		Config[group][key] = options[index % #options + 1]
		render()
		saveConfig()
	end)
end

---Compact switch tile used by the Home quick toggles.
function UI.addQuickToggle(parent, label, group, key, order)
	local id = group .. "." .. key
	local tile = UI.new("TextButton", {
		BackgroundColor3 = K.COLOR_PANEL, Text = "", AutoButtonColor = false, LayoutOrder = order,
	}, parent)
	UI.round(tile, 10)
	local tileStroke = UI.stroke(tile, K.COLOR_LINE, 1, 0.35)
	UI.label(tile, {
		Size = UDim2.new(1, -10, 0, 16), Position = UDim2.fromOffset(8, 4), Text = label, Font = Enum.Font.GothamBold,
		TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local state = UI.label(tile, {
		Size = UDim2.fromOffset(30, 14), Position = UDim2.fromOffset(8, 22), Text = "OFF", Font = Enum.Font.GothamBold,
		TextSize = 10, TextColor3 = K.COLOR_DIM,
	})
	local pill = UI.new("Frame", {
		Size = UDim2.fromOffset(28, 14), Position = UDim2.new(1, -36, 0, 21), BackgroundColor3 = K.COLOR_LINE,
	}, tile)
	UI.round(pill, 7)
	UI.gradient(pill, 0)
	local knob = UI.new("Frame", {
		Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = K.COLOR_DIM,
	}, pill)
	UI.round(knob, 5)

	local function render(instant)
		local on = Config[group][key] == true
		UI.setSwitch(pill, knob, on, instant, 2, 16)
		state.Text = on and "ON" or "OFF"
		state.TextColor3 = on and K.COLOR_GOOD or K.COLOR_DIM
		tileStroke.Color = on and K.COLOR_ACCENT or K.COLOR_LINE
		tileStroke.Transparency = on and 0.5 or 0.35
	end

	render(true)
	UI.bindToggle(id, render)
	connect(tile.MouseButton1Click, function()
		Config[group][key] = not Config[group][key]
		status.toggles[id]()
		saveConfig()
	end)
end

------------------------------------------------------------------
-- Window helpers.
------------------------------------------------------------------

---Drag a target by a handle. A short press without movement counts as a tap.
function UI.makeDraggable(handle, target, onTap, onDrop)
	local dragging, dragInput, dragStart, startPos, moved = false, nil, nil, nil, false
	connect(handle.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		dragging, moved, dragInput = true, false, input
		dragStart, startPos = input.Position, target.Position
		local stateConnection
		stateConnection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End and input.UserInputState ~= Enum.UserInputState.Cancel then
				return
			end

			dragging = false
			stateConnection:Disconnect()
			if moved then
				if onDrop then
					onDrop()
				end
			elseif onTap then
				onTap()
			end
		end)
	end)
	connect(userInputService.InputChanged, function(input)
		if not dragging or not (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
			return
		end

		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then
			moved = true
		end
		if moved then
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

---Keeps the main window inside the screen (position is stored as plain pixel offsets).
function UI.keepOnScreen()
	local window = UI.window
	if not window then
		return
	end

	local viewport = currentCamera.ViewportSize
	local width, height = window.Size.X.Offset, window.Size.Y.Offset
	local position = window.Position
	local x = position.X.Scale * viewport.X + position.X.Offset
	local y = position.Y.Scale * viewport.Y + position.Y.Offset
	x = math.clamp(x, 0, math.max(viewport.X - width, 0))
	y = math.clamp(y, 0, math.max(viewport.Y - height, 0))
	window.Position = UDim2.fromOffset(x, y)
end

---Fits the window to the screen (design size is scaled down on small phones) and handles collapsed / large mode.
function UI.applySize()
	if not UI.window then
		return
	end

	local design = UI.size
	local height = UI.collapsed and 54 or design.Y
	local viewport = currentCamera.ViewportSize
	if viewport.X < 100 or viewport.Y < 100 then
		viewport = Vector2.new(1280, 720)
	end

	local scale = math.clamp(math.min(viewport.Y * 0.88 / design.Y, viewport.X * 0.94 / design.X), 0.5, 1)
	UI.scale.Scale = scale
	UI.root.Size = UDim2.fromOffset(design.X, height)
	UI.window.Size = UDim2.fromOffset(design.X * scale, height * scale)
	UI.body.Visible = not UI.collapsed
	UI.filler.Visible = not UI.collapsed
	UI.line.Visible = not UI.collapsed
	UI.keepOnScreen()
end

---Round icon button of the title bar (kind: min / max / close).
function UI.headerButton(parent, order, kind, callback)
	local button = UI.new("TextButton", {
		Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset((order - 1) * 36, 0), BackgroundColor3 = K.COLOR_ITEM,
		Text = "", AutoButtonColor = false,
	}, parent)
	UI.round(button, 9)
	UI.stroke(button, K.COLOR_LINE, 1, 0.3)

	local center = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }
	if kind == "min" then
		UI.new("Frame", {
			Size = UDim2.fromOffset(12, 2), AnchorPoint = center.AnchorPoint, Position = center.Position, BackgroundColor3 = K.COLOR_TEXT,
		}, button)
	elseif kind == "max" then
		local box = UI.new("Frame", {
			Size = UDim2.fromOffset(11, 11), AnchorPoint = center.AnchorPoint, Position = center.Position, BackgroundTransparency = 1,
		}, button)
		UI.round(box, 2)
		UI.stroke(box, K.COLOR_TEXT, 1.5, 0)
	else
		for _, angle in ipairs({ 45, -45 }) do
			UI.new("Frame", {
				Size = UDim2.fromOffset(14, 2), AnchorPoint = center.AnchorPoint, Position = center.Position, Rotation = angle,
				BackgroundColor3 = K.COLOR_TEXT,
			}, button)
		end
	end

	local hover = kind == "close" and K.COLOR_BAD or K.COLOR_ITEM_HI
	connect(button.MouseEnter, function()
		button.BackgroundColor3 = hover
	end)
	connect(button.MouseLeave, function()
		button.BackgroundColor3 = K.COLOR_ITEM
	end)
	connect(button.MouseButton1Click, callback)

	return button
end

------------------------------------------------------------------
-- Home dashboard.
------------------------------------------------------------------
function UI.stat(name, value)
	return string.format('<font color="#818aa0">%s</font>  %s', name, value)
end

function UI.getPing()
	local ok, value = pcall(function()
		return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and type(value) == "number" then
		return value
	end

	local okPing, ping = pcall(localPlayer.GetNetworkPing, localPlayer)
	if okPing and type(ping) == "number" then
		return ping * 1000
	end

	return 0
end

function UI.getMemory()
	local ok, value = pcall(function()
		return game:GetService("Stats"):GetTotalMemoryUsageMb()
	end)
	if not (ok and type(value) == "number") then
		return "-"
	end

	return value >= 1024 and string.format("%.1f GB", value / 1024) or string.format("%d MB", math.floor(value))
end

---Friend lookups are async and cached; unknown players count as "not a friend" until the answer arrives.
function UI.isFriend(player)
	local known = UI.friends[player.UserId]
	if known ~= nil then
		return known
	end

	UI.friends[player.UserId] = false
	task.spawn(function()
		local ok, result = pcall(localPlayer.IsFriendsWith, localPlayer, player.UserId)
		UI.friends[player.UserId] = ok and result == true
	end)

	return false
end

function UI.buildHome(page)
	local home = {}
	UI.home = home
	local _

	-- Profile card.
	local profile = UI.card(page, { Size = UDim2.new(1, 0, 0, 90), BackgroundColor3 = K.WHITE, LayoutOrder = UI.bump(page) }, true)
	UI.gradient(profile, 0, Color3.fromRGB(21, 29, 48), Color3.fromRGB(34, 24, 58))
	UI.gradient(UI.stroke(profile, K.WHITE, 1.5, 0.1), 20)

	local ring = UI.new("Frame", {
		Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(14, 14), BackgroundColor3 = K.COLOR_BG,
	}, profile)
	UI.round(ring, 31)
	UI.gradient(UI.stroke(ring, K.WHITE, 2.5, 0), 45)
	local avatar = UI.new("ImageLabel", {
		Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = K.COLOR_PANEL, Image = "",
	}, ring)
	UI.round(avatar, 27)
	UI.avatars[#UI.avatars + 1] = avatar

	UI.label(profile, {
		Size = UDim2.new(1, -232, 0, 26), Position = UDim2.fromOffset(90, 10), Text = "Hello, " .. localPlayer.DisplayName,
		Font = Enum.Font.GothamBold, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	UI.label(profile, {
		Size = UDim2.new(1, -232, 0, 16), Position = UDim2.fromOffset(90, 36), Text = "@" .. localPlayer.Name .. "  •  Curi dan Lari",
		TextSize = 12, TextColor3 = K.COLOR_DIM, TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local badges = UI.new("Frame", {
		Size = UDim2.new(1, -232, 0, 20), Position = UDim2.fromOffset(90, 58), BackgroundTransparency = 1,
	}, profile)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, badges)
	home.role, home.roleBadge, home.roleStroke = UI.badge(badges, "LOBBY", K.COLOR_DIM, 1)
	UI.badge(badges, "ACTIVE", K.COLOR_GOOD, 2)
	local mobile = userInputService.TouchEnabled and not userInputService.KeyboardEnabled
	UI.badge(badges, mobile and "MOBILE" or "PC", K.COLOR_ACCENT2, 3)

	local stats = UI.new("Frame", {
		Size = UDim2.new(0, 116, 1, -20), Position = UDim2.new(1, -128, 0, 10), BackgroundTransparency = 1,
	}, profile)
	for index, name in ipairs({ "fps", "ping", "memory" }) do
		home[name] = UI.label(stats, {
			Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, (index - 1) * 23), Text = "", RichText = true,
			TextSize = 12, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Right,
		})
	end

	-- Server + executor + friends.
	local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 206), BackgroundTransparency = 1, LayoutOrder = UI.bump(page) }, page)
	local server = UI.card(row, { Size = UDim2.new(0.5, -4, 1, 0) })
	local right = UI.new("Frame", {
		Size = UDim2.new(0.5, -4, 1, 0), Position = UDim2.new(0.5, 4, 0, 0), BackgroundTransparency = 1,
	}, row)

	UI.label(server, { Size = UDim2.new(1, -90, 0, 16), Position = UDim2.fromOffset(12, 8), Text = "SERVER", Font = Enum.Font.GothamBold, TextSize = 12 })
	UI.label(server, {
		Size = UDim2.new(1, -90, 0, 14), Position = UDim2.fromOffset(12, 24), Text = "Current game session", TextSize = 10,
		TextColor3 = K.COLOR_DIM,
	})
	UI.label(server, {
		Size = UDim2.fromOffset(70, 16), Position = UDim2.new(1, -80, 0, 8), Text = "● Live", TextSize = 11, Font = Enum.Font.GothamBold,
		TextColor3 = K.COLOR_GOOD, TextXAlignment = Enum.TextXAlignment.Right,
	})

	local grid = UI.new("Frame", {
		Size = UDim2.new(1, -20, 0, 108), Position = UDim2.fromOffset(10, 42), BackgroundTransparency = 1,
	}, server)
	create("UIGridLayout", {
		CellSize = UDim2.new(0.5, -4, 0, 50), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	local playersTile
	playersTile, home.players = UI.tile(grid, "Players", { LayoutOrder = 1 })
	_, home.latency = UI.tile(grid, "Latency", { LayoutOrder = 2 })
	_, home.sides = UI.tile(grid, "Police / Criminals", { LayoutOrder = 3 })
	_, home.session = UI.tile(grid, "Session time", { LayoutOrder = 4 })

	local barBack = UI.new("Frame", {
		Size = UDim2.new(1, -16, 0, 3), Position = UDim2.fromOffset(8, 42), BackgroundColor3 = K.COLOR_LINE,
	}, playersTile)
	UI.round(barBack, 2)
	home.playerFill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = K.WHITE }, barBack)
	UI.round(home.playerFill, 2)
	UI.gradient(home.playerFill, 0)

	local join = UI.new("TextButton", {
		Size = UDim2.new(1, -20, 0, 38), Position = UDim2.new(0, 10, 1, -48), BackgroundColor3 = K.COLOR_PANEL, Text = "",
		AutoButtonColor = false,
	}, server)
	UI.round(join, 10)
	UI.stroke(join, K.COLOR_LINE, 1, 0.35)
	UI.label(join, { Size = UDim2.new(1, -70, 0, 18), Position = UDim2.fromOffset(10, 4), Text = "Join Script", Font = Enum.Font.GothamBold, TextSize = 12 })
	local joinHint = UI.label(join, {
		Size = UDim2.new(1, -70, 0, 14), Position = UDim2.fromOffset(10, 21), Text = "Tap to copy the server join script",
		TextSize = 10, TextColor3 = K.COLOR_DIM, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local chip = UI.label(join, {
		Size = UDim2.fromOffset(46, 22), Position = UDim2.new(1, -56, 0.5, -11), Text = "COPY", BackgroundTransparency = 0,
		BackgroundColor3 = K.COLOR_ACCENT, TextColor3 = K.COLOR_ON_ACCENT, Font = Enum.Font.GothamBold, TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	UI.round(chip, 6)
	connect(join.MouseButton1Click, function()
		local text = string.format(
			'game:GetService("TeleportService"):TeleportToPlaceInstance(%s, "%s", game:GetService("Players").LocalPlayer)',
			tostring(game.PlaceId), tostring(game.JobId)
		)
		local copy = setclipboard or toclipboard
		local ok = copy ~= nil and pcall(copy, text)
		joinHint.Text = ok and "Copied to clipboard" or "Clipboard is not supported by this executor"
		task.delay(1.6, function()
			if joinHint.Parent then
				joinHint.Text = "Tap to copy the server join script"
			end
		end)
	end)

	-- Executor support (checks the functions this script really uses).
	local caps = {
		{ "Silent Aim", hookmetamethod ~= nil and newcclosure ~= nil },
		{ "Auto Fire", filtergc ~= nil or (getgc ~= nil and debug.getconstants ~= nil) },
		{ "Save Config", writefile ~= nil and readfile ~= nil and isfolder ~= nil },
		{ "Alert Sound", writefile ~= nil and getcustomasset ~= nil },
		{ "Instant Start", getconnections ~= nil and debug.setupvalue ~= nil },
	}
	local supported = 0
	for _, cap in ipairs(caps) do
		if cap[2] then
			supported = supported + 1
		end
	end
	local allGood = supported == #caps
	local capColor = allGood and K.COLOR_GOOD or K.COLOR_WARN

	local executorName = "Executor"
	if identifyexecutor then
		local ok, name, version = pcall(identifyexecutor)
		if ok and name then
			executorName = tostring(name) .. (version and (" " .. tostring(version)) or "")
		end
	end

	local exec = UI.card(right, { Size = UDim2.new(1, 0, 0, 96) }, true)
	UI.stroke(exec, capColor, 1.5, 0.3)
	UI.label(exec, {
		Size = UDim2.new(1, -110, 0, 18), Position = UDim2.fromOffset(12, 8), Text = executorName, Font = Enum.Font.GothamBold,
		TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	UI.label(exec, {
		Size = UDim2.new(1, -24, 0, 14), Position = UDim2.fromOffset(12, 28),
		Text = allGood and "Your executor supports every feature." or "Some features need executor functions.",
		TextSize = 10, TextColor3 = K.COLOR_DIM, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local _, capBadge = UI.badge(exec, string.format("%d/%d OK", supported, #caps), capColor, 1)
	capBadge.AnchorPoint = Vector2.new(1, 0)
	capBadge.Position = UDim2.new(1, -10, 0, 8)

	local chips = UI.new("Frame", {
		Size = UDim2.new(1, -20, 0, 38), Position = UDim2.fromOffset(10, 50), BackgroundTransparency = 1,
	}, exec)
	create("UIGridLayout", {
		CellSize = UDim2.new(1 / 3, -4, 0, 16), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder,
	}, chips)
	for index, cap in ipairs(caps) do
		local item = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = index }, chips)
		local dot = UI.new("Frame", {
			Size = UDim2.fromOffset(6, 6), Position = UDim2.new(0, 0, 0.5, -3), BackgroundColor3 = cap[2] and K.COLOR_GOOD or K.COLOR_BAD,
		}, item)
		UI.round(dot, 3)
		UI.label(item, {
			Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(12, 0), Text = cap[1], TextSize = 10,
			TextColor3 = cap[2] and K.COLOR_TEXT or K.COLOR_DIM, TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end

	-- Friends.
	local friends = UI.card(right, { Size = UDim2.new(1, 0, 1, -104), Position = UDim2.fromOffset(0, 104) })
	UI.label(friends, { Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(12, 8), Text = "Friends", Font = Enum.Font.GothamBold, TextSize = 13 })
	UI.label(friends, {
		Size = UDim2.new(1, -24, 0, 14), Position = UDim2.fromOffset(12, 24), Text = "Players you share this server with",
		TextSize = 10, TextColor3 = K.COLOR_DIM, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	_, home.friends = UI.tile(friends, "Friends here", {
		Size = UDim2.new(0.5, -14, 0, 48), Position = UDim2.fromOffset(10, 44),
	})
	_, home.teammates = UI.tile(friends, "Never targeted", {
		Size = UDim2.new(0.5, -14, 0, 48), Position = UDim2.new(0.5, 4, 0, 44),
	})

	-- Quick toggles.
	local quick = UI.card(page, { Size = UDim2.new(1, 0, 0, 128), LayoutOrder = UI.bump(page) })
	UI.label(quick, {
		Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(12, 8), Text = "QUICK TOGGLES", Font = Enum.Font.GothamBold,
		TextSize = 11, TextColor3 = K.COLOR_ACCENT,
	})
	local quickGrid = UI.new("Frame", {
		Size = UDim2.new(1, -20, 0, 88), Position = UDim2.fromOffset(10, 30), BackgroundTransparency = 1,
	}, quick)
	create("UIGridLayout", {
		CellSize = UDim2.new(0.25, -6, 0, 40), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
	}, quickGrid)
	local quickList = {
		{ "ESP", "esp", "enabled" }, { "Aim Assist", "aim", "enabled" }, { "Silent Aim", "silent", "enabled" },
		{ "Auto Fire", "gun", "autoFire" }, { "No Recoil", "combat", "noRecoil" }, { "Auto Loot", "loot", "auto" },
		{ "Auto Sell", "sell", "auto" }, { "No Clip", "move", "noclip" },
	}
	for index, entry in ipairs(quickList) do
		UI.addQuickToggle(quickGrid, entry[1], entry[2], entry[3], index)
	end

	return home
end

---Refresh the live numbers of the Home tab.
function UI.updateHome()
	local home = UI.home
	if not home then
		return
	end

	home.fps.Text = UI.stat("FPS", tostring(math.floor(1 / math.max(UI.dt, 0.001) + 0.5)))
	local ping = UI.getPing()
	home.ping.Text = UI.stat("PING", string.format("%dms", math.floor(ping + 0.5)))
	home.memory.Text = UI.stat("MEM", UI.getMemory())

	local role = getRole(localPlayer)
	if role == "Cop" then
		home.role.Text, home.role.TextColor3 = "POLICE", K.COLOR_POLICE
	elseif role ~= nil then
		home.role.Text, home.role.TextColor3 = "CRIMINAL", K.COLOR_CRIMINAL
	else
		home.role.Text, home.role.TextColor3 = "LOBBY", K.COLOR_DIM
	end
	home.roleBadge.BackgroundColor3 = home.role.TextColor3
	home.roleStroke.Color = home.role.TextColor3

	local list = playersService:GetPlayers()
	local cops, friends, teammates = 0, 0, 0
	local party = localPlayer:GetAttribute("RobRunParty")
	for _, player in ipairs(list) do
		local theirRole = getRole(player)
		if theirRole == "Cop" then
			cops = cops + 1
		end

		if player ~= localPlayer then
			local friend = UI.isFriend(player)
			if friend then
				friends = friends + 1
			end
			if friend or (party ~= nil and party == player:GetAttribute("RobRunParty")) or (role == "Cop" and theirRole == "Cop") then
				teammates = teammates + 1
			end
		end
	end

	local maxPlayers = math.max(playersService.MaxPlayers, #list, 1)
	home.players.Text = string.format("%d / %d", #list, maxPlayers)
	home.playerFill.Size = UDim2.fromScale(math.clamp(#list / maxPlayers, 0, 1), 1)
	home.latency.Text = string.format("%d ms", math.floor(ping + 0.5))
	home.latency.TextColor3 = ping < 80 and K.COLOR_GOOD or (ping < 160 and K.COLOR_WARN or K.COLOR_BAD)
	home.sides.Text = string.format("%d / %d", cops, #list - cops)

	local elapsed = math.max(os.time() - UI.started, 0)
	home.session.Text = string.format("%02d:%02d:%02d", math.floor(elapsed / 3600), math.floor(elapsed / 60) % 60, elapsed % 60)
	home.friends.Text = tostring(friends)
	home.teammates.Text = tostring(teammates)
end

---Runs twice a second: title bar status plus the Home numbers (only while the window is open).
function UI.tick()
	local active = status.selling or status.looting or status.searching
	local color = active and K.COLOR_WARN or K.COLOR_GOOD
	UI.pillText.Text = active and tostring(status.text) or "Idle"
	UI.pillText.TextColor3 = color
	UI.pillDot.BackgroundColor3 = color
	UI.pillStroke.Color = color
	UI.pill.BackgroundColor3 = color
	UI.statusLabel.Text = string.format("Carried %d  •  Cash %s", getCarried(), formatMoney(getCash()))

	if UI.current == "Home" and not UI.collapsed then
		UI.updateHome()
	end
end

------------------------------------------------------------------
-- Build.
------------------------------------------------------------------
local function buildUi()
	local parent = (gethui and gethui()) or game:GetService("CoreGui")
	screenGui = create("ScreenGui", {
		Name = "PotentRobRun", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, parent)

	-- The window itself has no UIScale (so dragging uses plain pixels); everything inside lives in Root, which is scaled.
	local window = UI.new("Frame", {
		Name = "Window", BackgroundColor3 = K.WHITE, Active = true, Size = UDim2.fromOffset(UI.size.X, UI.size.Y),
	}, screenGui)
	UI.round(window, 14)
	UI.gradient(window, 90, Color3.fromRGB(15, 18, 30), Color3.fromRGB(9, 10, 17))
	UI.gradient(UI.stroke(window, K.WHITE, 1.5, 0.1), 35)
	UI.window = window

	local root = UI.new("Frame", { Name = "Root", Size = UDim2.fromOffset(UI.size.X, UI.size.Y), BackgroundTransparency = 1 }, window)
	UI.root = root
	UI.scale = create("UIScale", { Scale = 1 }, root)

	-- Title bar.
	local header = UI.new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = K.COLOR_PANEL }, root)
	UI.round(header, 14)
	UI.filler = UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 1, -14), BackgroundColor3 = K.COLOR_PANEL,
	}, header)
	UI.line = UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, 0), BackgroundColor3 = K.COLOR_LINE,
	}, header)

	local logo = UI.new("Frame", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(14, 9), BackgroundTransparency = 1 }, header)
	local moon = UI.new("Frame", { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = K.WHITE }, logo)
	UI.round(moon, 15)
	UI.gradient(moon, 45)
	local cut = UI.new("Frame", { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(13, -1), BackgroundColor3 = K.COLOR_PANEL }, logo)
	UI.round(cut, 13)

	UI.label(header, {
		Size = UDim2.fromOffset(240, 24), Position = UDim2.fromOffset(60, 7), Text = '<font color="#22d3ee">POTENT</font> + RUN',
		RichText = true, Font = Enum.Font.GothamBlack, TextSize = 20,
	})

	local subRow = UI.new("Frame", { Size = UDim2.fromOffset(280, 16), Position = UDim2.fromOffset(60, 32), BackgroundTransparency = 1 }, header)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, subRow)
	UI.label(subRow, {
		Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, Text = "v3.0  •  Curi dan Lari", TextSize = 11,
		TextColor3 = K.COLOR_DIM, LayoutOrder = 1,
	})
	UI.pill = UI.new("Frame", {
		Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = K.COLOR_GOOD,
		BackgroundTransparency = 0.85, LayoutOrder = 2,
	}, subRow)
	UI.round(UI.pill, 8)
	UI.pillStroke = UI.stroke(UI.pill, K.COLOR_GOOD, 1, 0.5)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, UI.pill)
	create("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 8) }, UI.pill)
	UI.pillDot = UI.new("Frame", { Size = UDim2.fromOffset(6, 6), BackgroundColor3 = K.COLOR_GOOD, LayoutOrder = 1 }, UI.pill)
	UI.round(UI.pillDot, 3)
	UI.pillText = UI.label(UI.pill, {
		Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, Text = "Idle", TextSize = 10,
		Font = Enum.Font.GothamBold, TextColor3 = K.COLOR_GOOD, LayoutOrder = 2,
	})

	UI.statusLabel = UI.label(header, {
		Size = UDim2.fromOffset(200, 16), Position = UDim2.new(1, -330, 0, 19), Text = "", TextSize = 11, TextColor3 = K.COLOR_DIM,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local controls = UI.new("Frame", {
		Size = UDim2.fromOffset(102, 30), Position = UDim2.new(1, -116, 0, 12), BackgroundTransparency = 1,
	}, header)
	UI.headerButton(controls, 1, "min", function()
		UI.collapsed = not UI.collapsed
		UI.applySize()
	end)
	UI.headerButton(controls, 2, "max", function()
		UI.large = not UI.large
		UI.size = UI.large and Vector2.new(740, 460) or Vector2.new(600, 380)
		UI.applySize()
	end)
	UI.headerButton(controls, 3, "close", function()
		window.Visible = false
	end)

	-- Body: sidebar + content.
	UI.body = UI.new("Frame", { Name = "Body", Size = UDim2.new(1, 0, 1, -55), Position = UDim2.fromOffset(0, 55), BackgroundTransparency = 1 }, root)

	local sidebar = UI.new("Frame", {
		Name = "Sidebar", Size = UDim2.new(0, 78, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = K.COLOR_PANEL,
	}, UI.body)
	UI.round(sidebar, 12)
	UI.stroke(sidebar, K.COLOR_LINE, 1, 0.35)
	UI.tabList = UI.new("ScrollingFrame", {
		Name = "Tabs", Size = UDim2.new(1, -8, 1, -66), Position = UDim2.fromOffset(4, 6), BackgroundTransparency = 1,
		ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, sidebar)
	create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, UI.tabList)

	local me = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 58), Position = UDim2.new(0, 0, 1, -58), BackgroundTransparency = 1 }, sidebar)
	UI.new("Frame", { Size = UDim2.new(1, -16, 0, 1), Position = UDim2.fromOffset(8, 0), BackgroundColor3 = K.COLOR_LINE }, me)
	local meRing = UI.new("Frame", {
		Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0.5, -17, 0, 7), BackgroundColor3 = K.COLOR_BG,
	}, me)
	UI.round(meRing, 17)
	UI.gradient(UI.stroke(meRing, K.WHITE, 2, 0), 45)
	local meAvatar = UI.new("ImageLabel", {
		Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = K.COLOR_PANEL, Image = "",
	}, meRing)
	UI.round(meAvatar, 14)
	UI.avatars[#UI.avatars + 1] = meAvatar
	local online = UI.label(me, {
		Size = UDim2.fromOffset(44, 12), Position = UDim2.new(0.5, -22, 0, 43), Text = "ONLINE", TextSize = 8, Font = Enum.Font.GothamBold,
		TextColor3 = K.COLOR_GOOD, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0.8,
		BackgroundColor3 = K.COLOR_GOOD,
	})
	UI.round(online, 6)

	local content = UI.new("Frame", {
		Name = "Content", Size = UDim2.new(1, -102, 1, -16), Position = UDim2.fromOffset(94, 8), BackgroundTransparency = 1,
	}, UI.body)
	UI.title = UI.label(content, {
		Size = UDim2.new(1, -190, 0, 28), Position = UDim2.fromOffset(2, 0), Text = "Home", Font = Enum.Font.GothamBold, TextSize = 16,
	})
	UI.searchHolder = UI.new("Frame", {
		Size = UDim2.fromOffset(176, 28), Position = UDim2.new(1, -176, 0, 0), BackgroundColor3 = K.COLOR_PANEL, Visible = false,
	}, content)
	UI.round(UI.searchHolder, 8)
	UI.stroke(UI.searchHolder, K.COLOR_LINE, 1, 0.3)
	UI.searchBox = UI.new("TextBox", {
		Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = "",
		PlaceholderText = "Search options...", PlaceholderColor3 = K.COLOR_DIM, TextColor3 = K.COLOR_TEXT,
		Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
	}, UI.searchHolder)
	connect(UI.searchBox:GetPropertyChangedSignal("Text"), UI.applySearch)

	UI.pageHolder = UI.new("Frame", { Size = UDim2.new(1, 0, 1, -36), Position = UDim2.fromOffset(0, 36), BackgroundTransparency = 1 }, content)
	UI.emptyLabel = UI.label(UI.pageHolder, {
		Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 20), Text = "No matching option", TextColor3 = K.COLOR_DIM,
		TextXAlignment = Enum.TextXAlignment.Center, Visible = false, ZIndex = 2,
	})

	-- Slider drags are tracked once, globally.
	connect(userInputService.InputChanged, function(input)
		local drag = UI.dragging
		if drag and (input == drag.input or input.UserInputType == Enum.UserInputType.MouseMovement) then
			drag.update(input.Position.X)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		local drag = UI.dragging
		if not drag then
			return
		end

		local touch = drag.input.UserInputType == Enum.UserInputType.Touch
		if (touch and input == drag.input) or (not touch and input.UserInputType == Enum.UserInputType.MouseButton1) then
			UI.endDrag()
		end
	end)
	connect(runService.Heartbeat, function(deltaTime)
		UI.dt = UI.dt + (deltaTime - UI.dt) * 0.1
	end)

	UI.makeDraggable(header, window, nil, UI.keepOnScreen)

	-- Launcher button (works on mobile, RightShift also toggles).
	local launcher = UI.new("TextButton", {
		Name = "Launcher", Size = UDim2.fromOffset(46, 46), Position = UDim2.new(0, 14, 0.3, 0), BackgroundColor3 = K.COLOR_BG,
		Text = "P", TextColor3 = K.COLOR_ACCENT, Font = Enum.Font.GothamBlack, TextSize = 22, AutoButtonColor = false, ZIndex = 20,
	}, screenGui)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, launcher)
	UI.gradient(UI.stroke(launcher, K.WHITE, 2, 0), 45)
	UI.makeDraggable(launcher, launcher, function()
		window.Visible = not window.Visible
		if window.Visible then
			UI.keepOnScreen()
		end
	end)

	-- Quick buttons: EXIT CAR shows while seated, CLOSE BAG shows while a bag window is open. Both can be dragged.
	local function makeQuickButton(text, yScale, onTap)
		local button = UI.new("TextButton", {
			Size = UDim2.fromOffset(96, 40), Position = UDim2.new(0, 14, yScale, 0), BackgroundColor3 = K.COLOR_BG,
			Text = text, TextColor3 = K.COLOR_TEXT, Font = Enum.Font.GothamBlack, TextSize = 13, AutoButtonColor = false,
			Visible = false, ZIndex = 20,
		}, screenGui)
		UI.round(button, 10)
		UI.gradient(UI.stroke(button, K.WHITE, 2, 0), 45)
		UI.makeDraggable(button, button, onTap)
		return button
	end

	local exitButton = makeQuickButton("EXIT CAR", 0.45, exitCarFast)
	local bagButton = makeQuickButton("CLOSE BAG", 0.58, closeBagNow)
	local quickStamp = 0
	connect(runService.Heartbeat, function()
		if os.clock() - quickStamp < 0.1 then
			return
		end
		quickStamp = os.clock()

		local humanoid = getHumanoid()
		local seated = (humanoid ~= nil and humanoid.SeatPart ~= nil) or not not localPlayer:GetAttribute("RobRunHidden")
		exitButton.Visible = Config.quick.exitCar and seated
		bagButton.Visible = Config.quick.closeBag and searchOpen
	end)

	connect(userInputService.InputBegan, function(input, processed)
		if processed then
			return
		end

		if input.KeyCode == Enum.KeyCode.RightShift then
			window.Visible = not window.Visible
			if window.Visible then
				UI.keepOnScreen()
			end
		elseif input.KeyCode == Enum.KeyCode.Z and Config.quick.exitKey then
			-- PC hotkey: instant car exit.
			local humanoid = getHumanoid()
			if humanoid and humanoid.SeatPart then
				exitCarFast()
			end
		end
	end)

	local addHeader, addToggle, addSlider, addButton, addCycle, addNote = UI.addHeader, UI.addToggle, UI.addSlider, UI.addButton, UI.addCycle, UI.addNote

	-- Home tab.
	UI.buildHome(UI.addTab("Home", 0))

	-- ESP tab.
	local esp = UI.addTab("ESP", 1)
	addHeader(esp, "Player ESP")
	addToggle(esp, "Enable ESP", "esp", "enabled")
	addToggle(esp, "Box", "esp", "box")
	addToggle(esp, "Skeleton", "esp", "skeleton")
	addToggle(esp, "Names + Distance", "esp", "names")
	addToggle(esp, "Health Bar", "esp", "health")
	addToggle(esp, "Box Fill", "esp", "fill")
	addToggle(esp, "Top Line (Tracer)", "esp", "tracer")
	addToggle(esp, "Player Count (Top)", "hud", "playerCount")
	addToggle(esp, "Criminal (Robber)", "esp", "criminal")
	addToggle(esp, "Police (Cop)", "esp", "police")
	addToggle(esp, "Citizen (NPC)", "esp", "citizen")
	addSlider(esp, "Max Distance", "esp", "maxDist", 100, 3000, 50)
	addToggle(esp, "Last Seen Marker (streamed out)", "esp", "ghost")
	addToggle(esp, "Weapon Picture (under box)", "esp", "weapon")
	addToggle(esp, "Richest Player Highlight", "esp", "richest")
	addToggle(esp, "Show Coins On Name", "esp", "coins")
	addHeader(esp, "Enemy Alert")
	addToggle(esp, "Alert When Enemy Near", "alert", "enabled")
	addToggle(esp, "Alert Police", "alert", "police")
	addToggle(esp, "Alert Criminals", "alert", "criminals")
	addSlider(esp, "Alert Radius", "alert", "radius", 20, 500, 5)
	addToggle(esp, "Alert Sound", "alert", "sound")
	addSlider(esp, "Alert Volume", "alert", "volume", 0.1, 1, 0.1)
	addButton(esp, "Test Alert Sound", function()
		playAlertSound(true)
	end)

	-- World ESP tab.
	local world = UI.addTab("World", 2)
	addHeader(world, "Body Bag")
	addToggle(world, "Body Bag ESP", "world", "bags")
	addToggle(world, "Show Bag Contents", "world", "bagItems")
	addHeader(world, "Items")
	addToggle(world, "Item ESP", "world", "items")
	addSlider(world, "World ESP Distance", "world", "maxDist", 50, 1500, 25)
	addNote(world, "Bag contents show after you open that bag once.")

	-- Drive tab.
	local drive = UI.addTab("Drive", 3)
	addHeader(drive, "Drive")
	addToggle(drive, "Instant Start (drive right after entering car)", "drive", "instantStart")
	addToggle(drive, "Auto Drive", "drive", "auto")
	addToggle(drive, "Use Boost", "drive", "boost")
	addToggle(drive, "Sell Stops", "drive", "sellStops")
	addSlider(drive, "Drive Speed", "drive", "speed", 30, 200, 5)
	addSlider(drive, "Boost Multiplier", "drive", "boostMul", 1, 3, 0.1)
	addHeader(drive, "Car Care")
	addToggle(drive, "Auto Repair", "care", "autoRepair")
	addButton(drive, "Go To Car", function()
		local _, chassis = getOwnCar()
		if chassis then
			ensureOnFoot()
			moveTo(chassis.Position + Vector3.new(0, 3, 0), Config.loot.speed)
		end
	end)
	addButton(drive, "Repair Now", function()
		local car = getOwnCar()
		local repair = car and car:FindFirstChild("TrunkRepair")
		if repair then
			ensureOnFoot()
			moveTo(repair.Position + Vector3.new(0, 2.5, 0), 80)
			useObject(repair)
		end
	end)

	-- Loot tab.
	local loot = UI.addTab("Loot", 4)
	addHeader(loot, "Looting")
	addToggle(loot, "Auto Grab Loot", "loot", "auto")
	addToggle(loot, "Stop For Loot", "loot", "stopForLoot")
	addToggle(loot, "Grab Corpses", "loot", "corpses")
	addToggle(loot, "Auto Search", "loot", "search")
	addToggle(loot, "Crack Safes", "loot", "safes")
	addSlider(loot, "Min Item Value", "loot", "minValue", 0, 5000, 50)
	addSlider(loot, "Loot Range", "loot", "range", 50, 1000, 25)
	addSlider(loot, "Move Speed", "loot", "speed", 30, 200, 5)
	addHeader(loot, "Auto Loot Bag (pick rarity)")
	addToggle(loot, "Auto Loot Bag", "bagLoot", "auto")
	addToggle(loot, "Common", "bagLoot", "common")
	addToggle(loot, "Uncommon", "bagLoot", "uncommon")
	addToggle(loot, "Rare", "bagLoot", "rare")
	addToggle(loot, "Epic", "bagLoot", "epic")
	addToggle(loot, "Exotic", "bagLoot", "exotic")
	addToggle(loot, "Legendary", "bagLoot", "legendary")
	addToggle(loot, "Unknown Items", "bagLoot", "unknown")
	addSlider(loot, "Min Item Price", "bagLoot", "minPrice", 0, 20000, 250)
	addToggle(loot, "Rarity Filter For Corpse / Stash", "bagLoot", "filterAll")
	addToggle(loot, "Close Bag After", "bagLoot", "closeAfter")
	addSlider(loot, "Auto Open Distance", "bagLoot", "openDist", 4, 20, 1)
	addHeader(loot, "Bag Window")
	addToggle(loot, "Quick CLOSE BAG Button", "quick", "closeBag")
	addToggle(loot, "Auto Close Bag", "quick", "autoCloseBag")
	addButton(loot, "Close Bag Now", closeBagNow)

	-- Sell / Shop tab.
	local shop = UI.addTab("Sell & Shop", 5)
	addHeader(shop, "Sell")
	addToggle(shop, "Auto Sell", "sell", "auto")
	addToggle(shop, "Only Sell When Full", "sell", "onlyWhenFull")
	addSlider(shop, "Full At (items)", "sell", "fullAt", 1, 30, 1)
	addButton(shop, "Sell Now", sellNow)
	addHeader(shop, "Shop")
	addToggle(shop, "Auto Buy Ammo", "sell", "buyAmmo")
	addSlider(shop, "Ammo Amount", "sell", "ammoAmount", 10, 300, 10)
	addToggle(shop, "Auto Buy First Aid", "sell", "buyAid")
	addSlider(shop, "Keep Cash", "sell", "keepCash", 0, 100000, 500)

	-- Garage tab.
	local garage = UI.addTab("Garage", 6)
	addHeader(garage, "Garage")
	addButton(garage, "Summon Vehicle", function()
		local city = workspace:FindFirstChild("RobRunPlay")
		city = city and city:FindFirstChild("City")
		local root = getRoot()
		if not (city and root) then
			return
		end

		local best, bestDistance
		for _, part in ipairs(city:GetChildren()) do
			if part:IsA("BasePart") and part:GetAttribute("UseAction") == "Summon Vehicle" then
				local distance = (part.Position - root.Position).Magnitude
				if not bestDistance or distance < bestDistance then
					best, bestDistance = part, distance
				end
			end
		end

		if best then
			ensureOnFoot()
			moveTo(best.Position + Vector3.new(0, 2.5, 0), Config.loot.speed)
			useObject(best)
		end
	end)
	addButton(garage, "Exit Car (Instant)", exitCarFast)
	addToggle(garage, "Quick EXIT CAR Button", "quick", "exitCar")
	addToggle(garage, "Exit Car Hotkey - Z (PC)", "quick", "exitKey")

	-- Combat tab.
	local aim = UI.addTab("Combat", 7)
	addHeader(aim, "Gun Mods")
	addToggle(aim, "No Recoil", "combat", "noRecoil")
	addToggle(aim, "Auto Fire", "gun", "autoFire")
	addSlider(aim, "Auto Fire Distance", "gun", "fireDist", 20, 500, 5)
	addToggle(aim, "Shoot Knocked", "gun", "shootKnocked")
	addToggle(aim, "Auto Fire Uses FOV", "gun", "useFov")
	addToggle(aim, "Accuracy Guard", "gun", "accurate")
	addHeader(aim, "Aim Assist (POV)")
	addToggle(aim, "Enable Aim Assist", "aim", "enabled")
	addToggle(aim, "Strong Pull (Aimbot, still smooth)", "aim", "hard")
	addSlider(aim, "Aim Assist Strength", "aim", "strength", 0.1, 1, 0.1)
	addNote(aim, "Works only while you are shooting. Slow human-like pull with a short reaction delay.")
	addToggle(aim, "Show FOV Circles", "aim", "showFov")
	addCycle(aim, "Aim Part", "aim", "part", { "Head", "HumanoidRootPart", "UpperTorso" })
	addSlider(aim, "Aim Assist FOV", "aim", "fov", 40, 1500, 10)
	addHeader(aim, "Aim Tuning")
	addSlider(aim, "Pull Rate (higher = faster lock)", "aim", "pullRate", 2, 40, 1)
	addSlider(aim, "Max Speed (deg/s)", "aim", "speed", 60, 600, 10)
	addSlider(aim, "Max Step Per Frame (deg)", "aim", "frameCap", 1, 4.5, 0.1)
	addSlider(aim, "Reaction Delay (s)", "aim", "reaction", 0, 0.3, 0.01)
	addToggle(aim, "Humanize (drift, pauses, tremor)", "aim", "humanize")
	addHeader(aim, "Silent Aim")
	addToggle(aim, "Enable Silent Aim", "silent", "enabled")
	silent.statusLabel = UI.addStatus(aim, "Status: starting")
	addSlider(aim, "Silent Aim FOV", "silent", "fov", 40, 1500, 10)
	addToggle(aim, "Silent Aim Hits Head (off = body)", "silent", "head")
	addSlider(aim, "Silent Aim Power", "silent", "power", 1, 10, 1)
	addToggle(aim, "Silent Aim Hits Anywhere On Screen", "silent", "wide")
	addSlider(aim, "Silent Aim Accuracy %", "silent", "hitChance", 10, 100, 5)
	addSlider(aim, "Silent Aim Head Chance %", "silent", "headChance", 0, 100, 5)
	addSlider(aim, "Silent Aim Max Bend (deg)", "silent", "maxBend", 1, 5, 0.5)

	-- Move tab.
	local move = UI.addTab("Move", 8)
	addHeader(move, "View")
	addToggle(move, "Wide View (Camera FOV)", "move", "wideView")
	addSlider(move, "View FOV", "move", "viewFov", 50, 120, 1)
	addHeader(move, "Jump")
	addToggle(move, "Auto Jump (nonstop)", "move", "autoJump")
	addToggle(move, "Infinite Jump", "move", "infJump")
	addHeader(move, "Collision")
	addToggle(move, "No Clip (hotkey N)", "move", "noclip")
	addSlider(move, "Jump Delay (s)", "move", "jumpDelay", 0.05, 0.5, 0.01)
	addNote(move, "Hold JUMP in the air to keep jumping. Lower delay = faster climb.")

	-- Config tab.
	local cfg = UI.addTab("Config", 9)
	addHeader(cfg, "Config")
	addButton(cfg, "Save Config", saveConfig)
	addButton(cfg, "Unload Script", function()
		shared.PotentRobRun.detach()
	end, true)
	addNote(cfg, "Config auto-saves on every change. Toggle menu: RightShift or the round P button.")

	-- Place the window in the middle of the screen, then open the Home tab.
	UI.applySize()
	local viewport = currentCamera.ViewportSize
	if viewport.X < 100 or viewport.Y < 100 then
		viewport = Vector2.new(1280, 720)
	end
	window.Position = UDim2.fromOffset((viewport.X - window.Size.X.Offset) / 2, (viewport.Y - window.Size.Y.Offset) / 2)
	UI.keepOnScreen()
	connect(currentCamera:GetPropertyChangedSignal("ViewportSize"), UI.applySize)
	UI.selectTab("Home")

	-- Profile pictures load in the background.
	task.spawn(function()
		local ok, content = pcall(
			playersService.GetUserThumbnailAsync, playersService, localPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100
		)
		if ok and type(content) == "string" then
			for _, image in ipairs(UI.avatars) do
				if image.Parent then
					image.Image = content
				end
			end
		end
	end)

	-- Title bar status + Home numbers.
	task.spawn(function()
		while running do
			if window.Visible then
				pcall(UI.tick)
			end
			task.wait(0.5)
		end
	end)
end

------------------------------------------------------------------
-- Lifecycle.
------------------------------------------------------------------
local PotentRobRun = {}

---Detach: stop loops, disconnect, remove drawings and UI.
function PotentRobRun.detach()
	running = false
	for _, connection in ipairs(connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	pcall(status.noclip.restore)
	if alertSound then
		alertSound:Destroy()
	end
	if espGui then
		espGui:Destroy()
	end
	pcall(function()
		runService:UnbindFromRenderStep("PotentRobRunAim")
		runService:UnbindFromRenderStep("PotentRobRunSilent")
		silent.remove()
		runService:UnbindFromRenderStep("PotentRobRunFire")
		runService:UnbindFromRenderStep("PotentRobRunView")
		runService:UnbindFromRenderStep("PotentRobRunWorld")
		runService:UnbindFromRenderStep("PotentRobRunEsp")
	end)
	if screenGui then
		screenGui:Destroy()
	end
	shared.PotentRobRun = nil
end

---Initialize everything.
local function initialize()
	loadConfig()
	loadRemotes()

	if Remotes.fence then
		connect(Remotes.fence.OnClientEvent, function(...)
			for _, argument in ipairs({ ... }) do
				if type(argument) == "table" and argument.fence then
					status.lastFence = argument.fence
				end
			end
		end)
	end

	if Remotes.search then
		connect(Remotes.search.OnClientEvent, onSearchEvent)
	end

	local guiParent = (gethui and gethui()) or game:GetService("CoreGui")
	espGui = create("ScreenGui", { Name = "PotentEsp", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 998 }, guiParent)
	fovFrame = makeFrame(espGui, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false })
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, fovFrame)
	create("UIStroke", { Color = K.COLOR_ACCENT2, Thickness = 1.5 }, fovFrame)

	silent.frame = makeFrame(espGui, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false })
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, silent.frame)
	create("UIStroke", { Color = Color3.fromRGB(60, 170, 255), Thickness = 1.5 }, silent.frame)

	alertLabel = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(280, 30),
		BackgroundColor3 = Color3.fromRGB(90, 0, 8), BackgroundTransparency = 0.35, Font = Enum.Font.GothamBold,
		TextSize = 14, TextColor3 = K.COLOR_TEXT, Text = "", Visible = false, ZIndex = 10,
	}, espGui)
	create("UICorner", { CornerRadius = UDim.new(0, 6) }, alertLabel)
	create("UIStroke", { Color = K.COLOR_BAD, Thickness = 1.5 }, alertLabel)

	countLabel = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(300, 24),
		BackgroundColor3 = K.COLOR_BG, BackgroundTransparency = 0.35, Font = Enum.Font.GothamBold, TextSize = 13,
		TextColor3 = K.COLOR_TEXT, Text = "", Visible = false, ZIndex = 10,
	}, espGui)
	create("UICorner", { CornerRadius = UDim.new(0, 6) }, countLabel)
	create("UIStroke", { Color = K.COLOR_ACCENT, Thickness = 1 }, countLabel)

	createAlertSound()

	buildUi()

	runService:BindToRenderStep("PotentRobRunEsp", Enum.RenderPriority.Last.Value, espStep)
	runService:BindToRenderStep("PotentRobRunWorld", Enum.RenderPriority.Last.Value, worldStep)
	runService:BindToRenderStep("PotentRobRunAim", Enum.RenderPriority.Camera.Value + 5, aimStep)
	silent.install()
	runService:BindToRenderStep("PotentRobRunSilent", Enum.RenderPriority.Camera.Value + 6, silent.step)
	runService:BindToRenderStep("PotentRobRunFire", Enum.RenderPriority.Camera.Value + 6, autoFireStep)
	-- The game's camera rig and armed camera also write FieldOfView every frame (they run at Camera+1 / Character+1).
	-- Writing last in the frame keeps the rendered FOV constant, so the view no longer flickers between two values.
	runService:BindToRenderStep("PotentRobRunView", Enum.RenderPriority.Last.Value - 1, function()
		local camera = workspace.CurrentCamera
		if Config.move.wideView and camera and math.abs(camera.FieldOfView - Config.move.viewFov) > 0.01 then
			camera.FieldOfView = Config.move.viewFov
		end
	end)
	connect(runService.Heartbeat, alertStep)
	connect(runService.Heartbeat, hudStep)
	connect(runService.Heartbeat, infiniteJumpStep)
	connect(runService.Stepped, status.noclip.step)
	connect(userInputService.JumpRequest, tryAirJump)
	connect(runService.Heartbeat, function()
		if Config.drive.auto then
			driveStep()
		end
	end)

	task.spawn(lootLoop)
	task.spawn(bagLootLoop)
	task.spawn(shopLoop)
	task.spawn(careLoop)
	task.spawn(patchRecoil)
	task.spawn(worldLoop)
	task.spawn(fireButtonLoop)
end

---Error handler for initialization.
---@param err string
local function onInitializeError(err)
	warn("Failed to initialize.")
	warn(err)
	warn(debug.traceback())
	PotentRobRun.detach()
end

shared.PotentRobRun = PotentRobRun
xpcall(initialize, onInitializeError)
