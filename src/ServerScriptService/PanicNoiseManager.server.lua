local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(shared:WaitForChild("Constants"))
local services = game:GetService("ServerScriptService"):WaitForChild("Services")
local NoiseService = require(services:WaitForChild("NoiseService"))

local entitiesFolder = Workspace:WaitForChild("Entities")
local campfire = Workspace:WaitForChild("Campfire")
local crisisTimers = {}

local function getPart(instance)
	if instance:IsA("BasePart") then
		return instance
	end

	return instance.PrimaryPart or instance:FindFirstChildOfClass("BasePart")
end

local campfirePart = getPart(campfire)

Players.PlayerRemoving:Connect(function(player)
	crisisTimers[player] = nil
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
	local currentTime = os.clock()

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if not player:GetAttribute("IsEliminated") and character and root and humanoid and humanoid.Health > 0 and campfirePart then
			local nearestDistance = 999
			local shadowDrain = 0

			for _, entity in entitiesFolder:GetChildren() do
				local entityPart = getPart(entity)

				if entityPart then
					local distance = (entityPart.Position - root.Position).Magnitude
					nearestDistance = math.min(nearestDistance, distance)

					if string.find(entity.Name, "Shadow") and distance < 20 then
						shadowDrain += 0.5 + (1 - distance / 20) * 2
					end
				end
			end

			local fuel = campfire:GetAttribute("Fuel") or 0
			local safeRadius = campfire:GetAttribute("SafeRadius") or Constants.Campfire.SafeRadius
			local inSafeZone = fuel > 0 and (root.Position - campfirePart.Position).Magnitude <= safeRadius
			local flashlightOn = character:GetAttribute("FlashlightOn") == true
			local hidden = character:GetAttribute("IsHidden") == true
			local hideType = character:GetAttribute("HideType") or ""
			local drain = shadowDrain

			if not inSafeZone and not flashlightOn then
				drain += 0.8
			end

			if hidden then
				drain += hideType == "UnderBed" and 1.5 or 0.8
			end

			if nearestDistance < 12 then
				drain += (1 - nearestDistance / 12) * 5
			end

			local sanity = character:GetAttribute("Sanity") or 100
			sanity = math.clamp(sanity - drain * step, 0, 100)
			character:SetAttribute("Sanity", sanity)
			character:SetAttribute("EntityNearby", nearestDistance <= 12)
			character:SetAttribute("NearEntityDistance", nearestDistance)

			local lastCrisis = crisisTimers[player] or 0
			local cooldown = sanity < 5 and 6 or Constants.Panic.CrisisCooldown

			if sanity <= Constants.Panic.CrisisThreshold and currentTime - lastCrisis >= cooldown then
				crisisTimers[player] = currentTime
				NoiseService.Emit(player, "PanicGasp", 22)
				character:SetAttribute("PanicPulseTime", (character:GetAttribute("PanicPulseTime") or 0) + 1)
			end
		end
	end
end)
