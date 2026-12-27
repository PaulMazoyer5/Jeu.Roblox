local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local LOBBY_DURATION = 30
local NIGHT_DURATION = 600
local TRANSITION_DURATION = 8

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local roundStateChanged = remotes:WaitForChild("RoundStateChanged")
local lobbySpawns = Workspace:WaitForChild("LobbySpawns")
local mapSpawns = Workspace:WaitForChild("MapSpawns")
local entitySpawns = mapSpawns:WaitForChild("Entities")
local activeEntities = Workspace:WaitForChild("Entities")
local entityTemplates = ServerStorage:WaitForChild("EntityTemplates")
local roundCommands = ServerStorage:WaitForChild("RoundCommands")

local phase = "Lobby"
local timeRemaining = LOBBY_DURATION
local displayedSeconds = LOBBY_DURATION
local aliveCount = -1
local roundId = 0

local alive = {}
local eliminated = {}
local watchedCharacters = {}

local function sortedChildren(folder)
	local children = {}

	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") or child:IsA("Model") then
			table.insert(children, child)
		end
	end

	table.sort(children, function(a, b)
		return a.Name < b.Name
	end)

	return children
end

local function spawnCFrame(spawn)
	if spawn:IsA("Model") then
		return spawn:GetPivot()
	end

	return spawn.CFrame
end

local function spawnForPlayer(folder, player)
	local spawns = sortedChildren(folder)

	if #spawns == 0 then
		return nil
	end

	local index = table.find(Players:GetPlayers(), player) or 1
	return spawns[(index - 1) % #spawns + 1]
end

local function teleport(player, spawn)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	if not root or not spawn then
		return
	end

	root.CFrame = spawnCFrame(spawn) * CFrame.new(0, 3, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

local function resetCharacter(player, spawn)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not character or (humanoid and humanoid.Health <= 0) then
		character = player:LoadCharacter()
		humanoid = character and character:FindFirstChildOfClass("Humanoid")
	end

	if not character then
		return
	end

	if humanoid and humanoid.Health > 0 then
		humanoid.Health = humanoid.MaxHealth
	end

	character:SetAttribute("Sanity", 100)
	character:SetAttribute("Stamina", 100)
	character:SetAttribute("FlashlightBattery", 100)
	character:SetAttribute("WoodCount", 0)
	character:SetAttribute("IsHidden", false)
	character:SetAttribute("HideType", "")
	character:SetAttribute("FlashlightOn", false)
	character:SetAttribute("IsSprinting", false)
	character:SetAttribute("IsCrouching", false)
	character:SetAttribute("EntityNearbyWhileHidden", false)
	character:SetAttribute("EntityNearby", false)
	character:SetAttribute("PanicPulseTime", 0)
	character:SetAttribute("LastNoiseTime", 0)

	alive[player] = humanoid ~= nil and humanoid.Health > 0 and not eliminated[player]

	teleport(player, spawn)
end

local function updateAliveSurvivors()
	local count = 0

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if alive[player] and not eliminated[player] and humanoid and humanoid.Health > 0 then
			count += 1
		end
	end

	if count ~= aliveCount then
		aliveCount = count
		Workspace:SetAttribute("AliveSurvivors", count)
	end

	return count
end

local function watchCharacter(player, character)
	if watchedCharacters[character] then
		return
	end

	watchedCharacters[character] = true

	local humanoid = character:FindFirstChildOfClass("Humanoid")
		or character:WaitForChild("Humanoid", 5)

	if not humanoid then
		return
	end

	alive[player] = humanoid.Health > 0 and not eliminated[player]

	humanoid.Died:Connect(function()
		if player.Character ~= character then
			return
		end

		alive[player] = false

		if phase == "Night" then
			eliminated[player] = true
			player:SetAttribute("IsEliminated", true)
		end

		updateAliveSurvivors()
	end)

	updateAliveSurvivors()
end

local function publishPhase()
	Workspace:SetAttribute("RoundPhase", phase)
	Workspace:SetAttribute("RoundTimeRemaining", displayedSeconds)

	roundStateChanged:FireAllClients({
		Phase = phase,
		TimeRemaining = displayedSeconds,
		AliveSurvivors = math.max(aliveCount, 0),
		RoundId = roundId,
	})
end

local function clearEntities()
	for _, entity in activeEntities:GetChildren() do
		entity:Destroy()
	end
end

local function spawnEntities()
	clearEntities()

	for _, spawn in sortedChildren(entitySpawns) do
		local template = entityTemplates:FindFirstChild(spawn.Name)

		if template and template:IsA("Model") then
			local entity = template:Clone()
			entity.Name = spawn.Name
			entity:PivotTo(spawnCFrame(spawn))
			entity.Parent = activeEntities
		end
	end
end

local function resetPlayers(spawnFolder)
	for _, player in Players:GetPlayers() do
		eliminated[player] = false
		player:SetAttribute("IsEliminated", false)
		resetCharacter(player, spawnForPlayer(spawnFolder, player))

		if player.Character then
			watchCharacter(player, player.Character)
		end
	end

	updateAliveSurvivors()
end

local function startLobby()
	roundId += 1
	phase = "Lobby"
	timeRemaining = LOBBY_DURATION
	displayedSeconds = LOBBY_DURATION

	clearEntities()
	resetPlayers(lobbySpawns)
	publishPhase()
end

local function startNight()
	phase = "Night"
	timeRemaining = NIGHT_DURATION
	displayedSeconds = NIGHT_DURATION

	resetPlayers(mapSpawns)
	spawnEntities()
	publishPhase()
end

local function finishRound(result)
	phase = result
	timeRemaining = TRANSITION_DURATION
	displayedSeconds = TRANSITION_DURATION

	publishPhase()
end

local function checkDefeat()
	if phase ~= "Night" or #Players:GetPlayers() == 0 then
		return
	end

	if updateAliveSurvivors() > 0 then
		return
	end

	for _, player in Players:GetPlayers() do
		if eliminated[player] then
			finishRound("Defeat")
			return
		end
	end
end

local function onPlayerAdded(player)
	alive[player] = false
	eliminated[player] = false
	player:SetAttribute("IsEliminated", false)

	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)

		if phase == "Night" and eliminated[player] then
			task.defer(function()
				if player.Character == character then
					character:Destroy()
				end
			end)
		else
			if phase == "Lobby" then
				resetCharacter(player, spawnForPlayer(lobbySpawns, player))
			elseif phase == "Night" then
				resetCharacter(player, spawnForPlayer(mapSpawns, player))
			end
		end

		updateAliveSurvivors()
	end)

	if player.Character then
		watchCharacter(player, player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)

Players.PlayerRemoving:Connect(function(player)
	alive[player] = nil
	eliminated[player] = nil
	updateAliveSurvivors()
end)

roundCommands.Event:Connect(function(action, value)
	if action == "AccelerateNight" and phase == "Night" and type(value) == "number" then
		timeRemaining = math.max(0, timeRemaining - math.abs(value))
	elseif action == "Victory" and phase == "Night" then
		finishRound("Victory")
	elseif action == "Defeat" and phase == "Night" then
		finishRound("Defeat")
	end
end)

startLobby()

local previousTick = tick()

RunService.Heartbeat:Connect(function()
	local now = tick()
	local delta = now - previousTick
	previousTick = now

	timeRemaining = math.max(0, timeRemaining - delta)

	local seconds = math.ceil(timeRemaining)

	if seconds ~= displayedSeconds then
		displayedSeconds = seconds
		Workspace:SetAttribute("RoundTimeRemaining", seconds)
	end

	if timeRemaining <= 0 then
		if phase == "Lobby" then
			startNight()
		elseif phase == "Night" then
			finishRound("Victory")
		elseif phase == "Victory" or phase == "Defeat" then
			startLobby()
		end
	end

	checkDefeat()
end)
