local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(shared:WaitForChild("Constants"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local campfireRemote = remotes:WaitForChild("CampfireStateChanged")

local campfire = Workspace:WaitForChild("Campfire")
local woodSpawns = Workspace:WaitForChild("WoodSpawns")

local function getPart(instance)
	if instance:IsA("BasePart") then
		return instance
	end

	return instance.PrimaryPart or instance:FindFirstChildOfClass("BasePart")
end

local campfirePart = getPart(campfire)
local initialFuel = campfire:GetAttribute("Fuel") or Constants.Campfire.InitialFuel
local baseSafeRadius = campfire:GetAttribute("SafeRadius") or Constants.Campfire.SafeRadius
local woodEntries = {}

campfire:SetAttribute("Fuel", initialFuel)
campfire:SetAttribute("SafeRadius", baseSafeRadius)
campfire:SetAttribute("IsLit", initialFuel > 0)

local function getWoodCount(player)
	local character = player.Character
	return character and character:GetAttribute("WoodCount") or 0
end

local function setWoodCount(player, value)
	local character = player.Character

	if character then
		character:SetAttribute("WoodCount", math.clamp(value, 0, Constants.MaxWood))
	end
end

local function publish()
	campfireRemote:FireAllClients({
		Fuel = campfire:GetAttribute("Fuel") or 0,
		SafeRadius = campfire:GetAttribute("SafeRadius") or baseSafeRadius,
		IsLit = (campfire:GetAttribute("Fuel") or 0) > 0,
	})
end

local function restorePickup(entry)
	entry.Version += 1
	entry.Available = true

	if not entry.Instance.Parent then
		entry.Instance.Parent = woodSpawns
	end

	if entry.Prompt then
		entry.Prompt.Enabled = true
	end
end

local function setupWoodPickup(pickup)
	local part = getPart(pickup)

	if not part then
		return
	end

	local prompt = part:FindFirstChildOfClass("ProximityPrompt")

	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PickupPrompt"
		prompt.ActionText = "Ramasser du bois"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = part
	end

	local entry = {
		Instance = pickup,
		Prompt = prompt,
		Available = true,
		Version = 0,
	}

	table.insert(woodEntries, entry)

	prompt.Triggered:Connect(function(player)
		if not entry.Available or getWoodCount(player) >= Constants.MaxWood then
			return
		end

		entry.Available = false
		entry.Version += 1
		local version = entry.Version
		prompt.Enabled = false
		setWoodCount(player, getWoodCount(player) + 1)
		pickup.Parent = nil

		task.delay(45, function()
			if entry.Version == version then
				restorePickup(entry)
			end
		end)
	end)
end

for _, pickup in woodSpawns:GetChildren() do
	setupWoodPickup(pickup)
end

if campfirePart then
	local prompt = campfirePart:FindFirstChildOfClass("ProximityPrompt")

	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AddWoodPrompt"
		prompt.ActionText = "Ajouter du bois"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = campfirePart
	end

	prompt.Triggered:Connect(function(player)
		local fuel = campfire:GetAttribute("Fuel") or 0
		local woodCount = getWoodCount(player)

		if fuel >= 100 or woodCount <= 0 then
			return
		end

		setWoodCount(player, woodCount - 1)
		campfire:SetAttribute("Fuel", math.min(100, fuel + Constants.Campfire.FuelPerWood))
		publish()
	end)
end

Workspace:GetAttributeChangedSignal("RoundPhase"):Connect(function()
	local phase = Workspace:GetAttribute("RoundPhase")

	if phase == "Lobby" or phase == "Night" then
		campfire:SetAttribute("Fuel", Constants.Campfire.InitialFuel)

		for _, entry in woodEntries do
			restorePickup(entry)
		end

		publish()
	end
end)

local updateTimer = 0
local previousTick = tick()

RunService.Heartbeat:Connect(function()
	local now = tick()
	local delta = now - previousTick
	previousTick = now
	updateTimer += delta

	local fuel = math.max(0, (campfire:GetAttribute("Fuel") or 0) - Constants.Campfire.FuelDrain * delta)
	campfire:SetAttribute("Fuel", fuel)

	if updateTimer < 0.25 then
		return
	end

	local step = updateTimer
	updateTimer = 0

	local fuelRatio = fuel / 100
	local safeRadius = baseSafeRadius * (0.55 + 0.45 * fuelRatio)
	campfire:SetAttribute("SafeRadius", safeRadius)
	campfire:SetAttribute("IsLit", fuel > 0)

	if campfirePart then
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if fuel > 0 and root and humanoid and humanoid.Health > 0 and not player:GetAttribute("IsEliminated") then
				local distance = (root.Position - campfirePart.Position).Magnitude

				if distance <= safeRadius then
					local sanity = character:GetAttribute("Sanity") or 100
					character:SetAttribute("Sanity", math.min(100, sanity + Constants.Campfire.SanityRegen * step))
				end
			end
		end
	end

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

	if atmosphere then
		atmosphere.Density = 0.45 + (1 - fuelRatio) * 0.35
		atmosphere.Haze = 2 + (1 - fuelRatio) * 3
	end

	publish()
end)

publish()
