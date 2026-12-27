local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(shared:WaitForChild("Constants"))
local services = game:GetService("ServerScriptService"):WaitForChild("Services")
local NoiseService = require(services:WaitForChild("NoiseService"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local objectiveRemote = remotes:WaitForChild("ObjectiveStateChanged")
local roundCommands = ServerStorage:WaitForChild("RoundCommands")

local lootSpots = Workspace:WaitForChild("LootSpots")
local generatorsFolder = Workspace:WaitForChild("Generators")
local lootEntries = {}
local generatorProgress = {}
local GENERATOR_REPAIR_AMOUNT = 20
local GENERATOR_TIME_BONUS = 120
local LOOT_COOLDOWN = 45

local function getPart(instance)
	if instance:IsA("BasePart") then
		return instance
	end

	return instance.PrimaryPart or instance:FindFirstChildOfClass("BasePart")
end

local function getPrompt(part, name, actionText, holdDuration)
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")

	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = name
		prompt.Parent = part
	end

	prompt.ActionText = actionText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = holdDuration
	return prompt
end

local function updateGenerator(generator)
	local progress = generatorProgress[generator] or 0
	generator:SetAttribute("Progress", progress)
	local part = getPart(generator)

	if part then
		local prompt = part:FindFirstChildOfClass("ProximityPrompt")

		if prompt then
			prompt.ActionText = string.format("Réparer (%d%%)", progress)
			prompt.Enabled = progress < 100
		end
	end

	objectiveRemote:FireAllClients({
		Type = "Generator",
		Name = generator.Name,
		Progress = progress,
	})
end

local function checkGeneratorsCompleted()
	if #generatorsFolder:GetChildren() == 0 then
		return
	end

	for _, generator in generatorsFolder:GetChildren() do
		if (generatorProgress[generator] or 0) < 100 then
			return
		end
	end

	roundCommands:Fire("Victory")
end

for _, lootSpot in lootSpots:GetChildren() do
	local part = getPart(lootSpot)

	if part then
		local prompt = getPrompt(part, "LootPrompt", "Fouiller", 0)
		local entry = {
			Prompt = prompt,
			CooldownUntil = 0,
		}
		table.insert(lootEntries, entry)

		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if os.clock() < entry.CooldownUntil or not character or not humanoid or humanoid.Health <= 0 then
				return
			end

			if character:GetAttribute("IsHidden") then
				return
			end

			entry.CooldownUntil = os.clock() + LOOT_COOLDOWN
			prompt.Enabled = false

			local woodCount = character:GetAttribute("WoodCount") or 0
			local battery = character:GetAttribute("FlashlightBattery") or 100
			local reward = "Battery"

			if math.random() < 0.55 and woodCount < Constants.MaxWood then
				reward = "Wood"
				character:SetAttribute("WoodCount", woodCount + 1)
			else
				character:SetAttribute("FlashlightBattery", math.min(100, battery + 35))
			end

			NoiseService.Emit(player, "LootSearch", 20)
			objectiveRemote:FireClient(player, {
				Type = "Loot",
				Reward = reward,
				Cooldown = LOOT_COOLDOWN,
			})
		end)
	end
end

for _, generator in generatorsFolder:GetChildren() do
	local part = getPart(generator)

	if part then
		generatorProgress[generator] = 0
		local prompt = getPrompt(part, "RepairPrompt", "Réparer (0%)", 2.5)

		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local progress = generatorProgress[generator] or 0

			if progress >= 100 or not character or not humanoid or humanoid.Health <= 0 then
				return
			end

			if character:GetAttribute("IsHidden") then
				return
			end

			progress = math.min(100, progress + GENERATOR_REPAIR_AMOUNT)
			generatorProgress[generator] = progress
			NoiseService.Emit(player, "GeneratorRepair", 38)
			updateGenerator(generator)

			if progress == 100 then
				local sanity = character:GetAttribute("Sanity") or 100
				character:SetAttribute("Sanity", math.min(100, sanity + 15))
				roundCommands:Fire("AccelerateNight", GENERATOR_TIME_BONUS)
				checkGeneratorsCompleted()
			end
		end)
	end

	updateGenerator(generator)
end

Workspace:GetAttributeChangedSignal("RoundPhase"):Connect(function()
	local phase = Workspace:GetAttribute("RoundPhase")

	if phase == "Lobby" or phase == "Night" then
		for _, entry in lootEntries do
			entry.CooldownUntil = 0
			entry.Prompt.Enabled = true
		end

		for generator, _ in generatorProgress do
			generatorProgress[generator] = 0
			updateGenerator(generator)
		end
	end
end)

RunService.Heartbeat:Connect(function()
	local now = os.clock()

	for _, entry in lootEntries do
		if not entry.Prompt.Enabled and now >= entry.CooldownUntil then
			entry.Prompt.Enabled = true
		end
	end
end)
