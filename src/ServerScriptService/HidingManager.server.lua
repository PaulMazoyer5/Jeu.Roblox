local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(shared:WaitForChild("Constants"))
local services = game:GetService("ServerScriptService"):WaitForChild("Services")
local NoiseService = require(services:WaitForChild("NoiseService"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local hidingRemote = remotes:WaitForChild("HidingAction")

local hidingSpots = Workspace:WaitForChild("HidingSpots")
local entitiesFolder = Workspace:WaitForChild("Entities")
local states = {}

local function getPart(instance)
	if instance:IsA("BasePart") then
		return instance
	end

	return instance.PrimaryPart or instance:FindFirstChildOfClass("BasePart")
end

local function send(player, payload)
	hidingRemote:FireClient(player, payload)
end

local function getHideType(spot)
	if string.find(spot.Name, "UnderBed") then
		return "UnderBed"
	end

	return "Wardrobe"
end

local function exitHiding(player, reason)
	local state = states[player]

	if not state then
		return
	end

	states[player] = nil
	state.Spot:SetAttribute("OccupantId", nil)

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local part = getPart(state.Spot)

	if character then
		character:SetAttribute("IsHidden", false)
		character:SetAttribute("HideType", "")
		character:SetAttribute("EntityNearbyWhileHidden", false)
	end

	if root and part and humanoid and humanoid.Health > 0 then
		root.Anchored = false
		local exitPoint = part:FindFirstChild("ExitPoint")
		root.CFrame = exitPoint and exitPoint.CFrame or part.CFrame * CFrame.new(0, 3, 3)
		root.AssemblyLinearVelocity = Vector3.zero
	end

	send(player, {
		Action = reason == "Manual" and "Exited" or "ForcedExit",
		Reason = reason,
	})
end

local function enterHiding(player, spot)
	if states[player] or spot:GetAttribute("OccupantId") then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local part = getPart(spot)

	if not character or not root or not humanoid or humanoid.Health <= 0 or not part then
		return
	end

	spot:SetAttribute("OccupantId", player.UserId)
	states[player] = {
		Spot = spot,
		Breath = 100,
		Holding = false,
		BreathingNoise = 0,
	}

	root.CFrame = part.CFrame * CFrame.new(0, 1, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	character:SetAttribute("IsHidden", true)
	character:SetAttribute("HideType", getHideType(spot))
	character:SetAttribute("EntityNearbyWhileHidden", false)

	send(player, {
		Action = "Entered",
		Spot = spot.Name,
		HideType = getHideType(spot),
	})
	send(player, {
		Action = "Breath",
		Value = 100,
		Visible = false,
		Holding = false,
	})
end

for _, spot in hidingSpots:GetChildren() do
	local part = getPart(spot)

	if part then
		local prompt = part:FindFirstChildOfClass("ProximityPrompt")

		if not prompt then
			prompt = Instance.new("ProximityPrompt")
			prompt.Name = "HidePrompt"
			prompt.ActionText = "Se cacher"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.Parent = part
		end

		prompt.Triggered:Connect(function(player)
			if spot:GetAttribute("OccupantId") == player.UserId then
				exitHiding(player, "Manual")
			else
				enterHiding(player, spot)
			end
		end)
	end
end

hidingRemote.OnServerEvent:Connect(function(player, payload)
	local state = states[player]

	if type(payload) ~= "table" or not state then
		return
	end

	if payload.Action == "Exit" then
		exitHiding(player, "Manual")
	elseif payload.Action == "HoldBreath" then
		state.Holding = payload.Active == true
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local state = states[player]

	if state then
		state.Spot:SetAttribute("OccupantId", nil)
		states[player] = nil
	end
end)

Workspace:GetAttributeChangedSignal("RoundPhase"):Connect(function()
	if Workspace:GetAttribute("RoundPhase") ~= "Night" then
		for player, _ in states do
			exitHiding(player, "RoundReset")
		end
	end
end)

local updateTimer = 0
local previousTick = tick()

RunService.Heartbeat:Connect(function()
	local now = tick()
	local delta = now - previousTick
	previousTick = now
	updateTimer += delta

	if updateTimer < 0.25 then
		return
	end

	local step = updateTimer
	updateTimer = 0

	for player, state in states do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if not character or not root or not humanoid or humanoid.Health <= 0 then
			exitHiding(player, "Death")
			continue
		end

		local nearestDistance = 999
		local nearestProwlerDistance = 999
		local prowlerInvestigating = false

		for _, entity in entitiesFolder:GetChildren() do
			local entityPart = getPart(entity)

			if entityPart then
				local distance = (entityPart.Position - root.Position).Magnitude
				nearestDistance = math.min(nearestDistance, distance)

				if string.find(entity.Name, "Prowler") then
					nearestProwlerDistance = math.min(nearestProwlerDistance, distance)

					if distance < 4 and entity:GetAttribute("State") == "Investigate" then
						prowlerInvestigating = true
					end
				end
			end
		end

		local nearby = nearestDistance <= Constants.Hiding.EntityRadius
		character:SetAttribute("EntityNearbyWhileHidden", nearby)

		if prowlerInvestigating then
			NoiseService.Emit(player, "ForcedExit", 26)
			exitHiding(player, "EntityDetected")
			continue
		end

		if nearby and state.Holding then
			state.Breath = math.max(0, state.Breath - Constants.Hiding.BreathDrain * step)
		elseif nearby then
			state.Breath = math.min(100, state.Breath + Constants.Hiding.BreathRegen * step)
			state.BreathingNoise += step

			local radius = nearestProwlerDistance <= 14 and 18 or 10

			if state.BreathingNoise >= 2 then
				state.BreathingNoise = 0
				NoiseService.Emit(player, "Breathing", radius)
			end
		else
			state.Breath = math.min(100, state.Breath + Constants.Hiding.BreathRegen * step)
			state.Holding = false
			state.BreathingNoise = 0
		end

		if state.Breath <= 0 then
			NoiseService.Emit(player, "BreathGasp", 30)
			exitHiding(player, "BreathGasp")
			continue
		end

		send(player, {
			Action = "Breath",
			Value = state.Breath,
			Visible = nearby or state.Holding,
			Holding = state.Holding,
		})
	end
end)
