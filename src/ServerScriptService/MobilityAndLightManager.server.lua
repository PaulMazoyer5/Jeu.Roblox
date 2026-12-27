local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(shared:WaitForChild("Constants"))
local services = game:GetService("ServerScriptService"):WaitForChild("Services")
local NoiseService = require(services:WaitForChild("NoiseService"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local mobilityRemote = remotes:WaitForChild("PlayerMobilityAction")

local timers = {}

local function getCharacter(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if player:GetAttribute("IsEliminated") or not character or not humanoid or humanoid.Health <= 0 then
		return nil, nil, nil
	end

	return character, character:FindFirstChild("HumanoidRootPart"), humanoid
end

mobilityRemote.OnServerEvent:Connect(function(player, payload)
	local character = getCharacter(player)

	if not character or character:GetAttribute("IsHidden") then
		return
	end

	if type(payload) ~= "table" then
		return
	end

	local action = payload.Action

	if action == "Sprint" then
		local stamina = character:GetAttribute("Stamina") or 100
		local active = payload.Active == true and stamina > 0
		character:SetAttribute("IsSprinting", active)
	elseif action == "Crouch" then
		character:SetAttribute("IsCrouching", payload.Active == true)
	elseif action == "Flashlight" then
		local battery = character:GetAttribute("FlashlightBattery") or 100
		local enabled = not character:GetAttribute("FlashlightOn")
		character:SetAttribute("FlashlightOn", enabled and battery > 0)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	timers[player] = nil
end)

local previousTick = tick()

RunService.Heartbeat:Connect(function()
	local now = tick()
	local delta = now - previousTick
	previousTick = now

	for _, player in Players:GetPlayers() do
		local character, root, humanoid = getCharacter(player)
		local state = timers[player] or {
			SprintNoise = 0,
			CrouchNoise = 0,
			Attributes = 0,
		}
		timers[player] = state

		if character and root and humanoid then
			state.SprintNoise += delta
			state.CrouchNoise += delta
			state.Attributes += delta

			local hidden = character:GetAttribute("IsHidden") == true
			local sprinting = character:GetAttribute("IsSprinting") == true and not hidden
			local crouching = character:GetAttribute("IsCrouching") == true and not hidden
			local flashlightOn = character:GetAttribute("FlashlightOn") == true and not hidden
			local stamina = character:GetAttribute("Stamina") or 100
			local battery = character:GetAttribute("FlashlightBattery") or 100
			local velocity = root.AssemblyLinearVelocity
			local moving = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > 1

			if hidden then
				sprinting = false
				flashlightOn = false
			end

			if sprinting and moving then
				stamina = math.max(0, stamina - Constants.Mobility.SprintDrain * delta)

				if stamina <= 0 then
					sprinting = false
					character:SetAttribute("IsSprinting", false)
				end

				if state.SprintNoise >= 0.75 then
					state.SprintNoise = 0
					NoiseService.Emit(player, "Sprint", Constants.Mobility.SprintNoiseRadius)
				end
			else
				stamina = math.min(100, stamina + Constants.Mobility.StaminaRegen * delta)
				state.SprintNoise = 0
			end

			if crouching and moving and state.CrouchNoise >= 1 then
				state.CrouchNoise = 0
				NoiseService.Emit(player, "Crouch", Constants.Mobility.CrouchNoiseRadius)
			elseif not crouching or not moving then
				state.CrouchNoise = 0
			end

			if flashlightOn then
				battery = math.max(0, battery - Constants.Mobility.FlashlightDrain * delta)

				if battery <= 0 then
					flashlightOn = false
				end
			end

			character:SetAttribute("IsSprinting", sprinting)
			character:SetAttribute("IsCrouching", crouching)
			character:SetAttribute("FlashlightOn", flashlightOn)

			local walkSpeed = Constants.Mobility.BaseWalkSpeed

			if hidden then
				walkSpeed = 0
			elseif crouching then
				walkSpeed = Constants.Mobility.CrouchWalkSpeed
			elseif sprinting then
				walkSpeed = Constants.Mobility.SprintWalkSpeed
			end

			if humanoid.WalkSpeed ~= walkSpeed then
				humanoid.WalkSpeed = walkSpeed
			end

			if state.Attributes >= 0.25 then
				state.Attributes = 0
				character:SetAttribute("Stamina", stamina)
				character:SetAttribute("FlashlightBattery", battery)
			end
		end
	end
end)
