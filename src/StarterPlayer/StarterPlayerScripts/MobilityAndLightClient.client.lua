local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local mobilityRemote = remotes:WaitForChild("PlayerMobilityAction")

local sprintHeld = false
local crouchKeys = {
	[Enum.KeyCode.C] = false,
	[Enum.KeyCode.LeftControl] = false,
}

local function send(action, active)
	mobilityRemote:FireServer({
		Action = action,
		Active = active,
	})
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UserInputService:GetFocusedTextBox() then
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	if input.KeyCode == Enum.KeyCode.LeftShift then
		sprintHeld = true
		send("Sprint", true)
	elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl then
		crouchKeys[input.KeyCode] = true
		send("Crouch", true)
	elseif input.KeyCode == Enum.KeyCode.F then
		send("Flashlight")
	end
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.LeftShift and sprintHeld then
		sprintHeld = false
		send("Sprint", false)
	elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl then
		crouchKeys[input.KeyCode] = false
		local stillCrouched = crouchKeys[Enum.KeyCode.C] or crouchKeys[Enum.KeyCode.LeftControl]
		send("Crouch", stillCrouched == true)
	end
end)

local flashlight = Instance.new("SpotLight")
flashlight.Name = "PlayerFlashlight"
flashlight.Enabled = false
flashlight.Face = Enum.SpotLightFace.SpotLight
flashlight.Brightness = 4
flashlight.Range = 32
flashlight.Angle = 35
flashlight.Color = Color3.fromRGB(255, 244, 214)
flashlight.Parent = Workspace

local currentCameraOffset = 0

RunService.RenderStepped:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local alive = character and humanoid and humanoid.Health > 0
	local crouching = alive and character:GetAttribute("IsCrouching") == true
	local hidden = alive and character:GetAttribute("IsHidden") == true
	local flashlightOn = alive and character:GetAttribute("FlashlightOn") == true
	local battery = character and character:GetAttribute("FlashlightBattery") or 0
	local targetOffset = crouching and -0.65 or 0
	local offsetDelta = targetOffset - currentCameraOffset

	if math.abs(offsetDelta) > 0.001 then
		camera.CFrame = camera.CFrame * CFrame.new(0, offsetDelta, 0)
		currentCameraOffset = targetOffset
	end

	flashlight.Enabled = alive == true and flashlightOn and not hidden and battery > 0

	if flashlight.Enabled then
		flashlight.CFrame = camera.CFrame
	end
end)

player.CharacterAdded:Connect(function()
	sprintHeld = false
	crouchKeys[Enum.KeyCode.C] = false
	crouchKeys[Enum.KeyCode.LeftControl] = false
	currentCameraOffset = 0
end)
