local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera
local entitiesFolder = Workspace:WaitForChild("Entities")

local state = {
	Active = false,
	Target = nil,
	Yaw = 0,
	Pitch = -0.25,
	Distance = 6,
	RightDown = false,
}

local gui = Instance.new("ScreenGui")
gui.Name = "SpectatorGUI"
gui.ResetOnSpawn = false
gui.Visible = false

local blackout = Instance.new("Frame")
blackout.Size = UDim2.fromScale(1, 1)
blackout.BackgroundColor3 = Color3.new(0, 0, 0)
blackout.BackgroundTransparency = 1
blackout.BorderSizePixel = 0
blackout.Active = false
blackout.Parent = gui

gui.Parent = playerGui

local function createSound(name, looped)
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	local asset = sounds and sounds:FindFirstChild(name)

	if not asset or not asset:IsA("Sound") then
		return nil
	end

	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = asset.SoundId
	sound.Looped = looped
	sound.Volume = 0.65
	sound.Parent = SoundService
	return sound
end

local deathStinger = createSound("DeathStinger", false)
local deathDrone = createSound("DeathDrone", true)

local function aliveSurvivors()
	local survivors = {}

	for _, candidate in Players:GetPlayers() do
		local character = candidate.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if character and humanoid and humanoid.Health > 0 and not candidate:GetAttribute("IsEliminated") then
			table.insert(survivors, candidate)
		end
	end

	return survivors
end

local function stopSpectator()
	if not state.Active then
		return
	end

	state.Active = false
	state.Target = nil
	gui.Visible = false
	camera.CameraType = Enum.CameraType.Custom

	if deathDrone and deathDrone.IsPlaying then
		deathDrone:Stop()
	end
end

local function startSpectator()
	if state.Active then
		return
	end

	state.Active = true
	state.Target = aliveSurvivors()[1]
	local yaw, pitch = camera.CFrame:ToEulerAnglesYXZ()
	state.Yaw = yaw
	state.Pitch = pitch
	state.RightDown = false
	camera.CameraType = Enum.CameraType.Scriptable
	gui.Visible = true
	blackout.BackgroundTransparency = 1

	local fadeIn = TweenService:Create(blackout, TweenInfo.new(0.4), { BackgroundTransparency = 0 })
	fadeIn:Play()

	task.delay(0.45, function()
		if state.Active then
			local fade = TweenService:Create(blackout, TweenInfo.new(0.6), { BackgroundTransparency = 0.35 })
			fade:Play()
		end
	end)

	if deathStinger then
		deathStinger:Play()
	end

	if deathDrone then
		deathDrone:Play()
	end
end

local function watchCharacter(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)

	if humanoid then
		humanoid.Died:Connect(startSpectator)
	end
end

player.CharacterAdded:Connect(function(character)
	local eliminatedDuringNight = Workspace:GetAttribute("RoundPhase") == "Night"
		and player:GetAttribute("IsEliminated") == true

	if eliminatedDuringNight then
		startSpectator()
	else
		stopSpectator()
	end

	watchCharacter(character)
end)

if player.Character then
	watchCharacter(player.Character)
end

Workspace:GetAttributeChangedSignal("RoundPhase"):Connect(function()
	if Workspace:GetAttribute("RoundPhase") == "Lobby" then
		stopSpectator()
	end
end)

local function cycleTarget(direction)
	local survivors = aliveSurvivors()

	if #survivors == 0 then
		state.Target = nil
		return
	end

	local currentIndex = table.find(survivors, state.Target)

	if not currentIndex then
		state.Target = direction > 0 and survivors[1] or survivors[#survivors]
		return
	end

	currentIndex = (currentIndex - 1 + direction) % #survivors + 1
	state.Target = survivors[currentIndex]
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not state.Active or gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.Q then
		cycleTarget(-1)
	elseif input.KeyCode == Enum.KeyCode.E then
		cycleTarget(1)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		state.RightDown = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		state.RightDown = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not state.Active or not state.RightDown or input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end

	state.Yaw -= input.Delta.X * 0.005
	state.Pitch = math.clamp(state.Pitch - input.Delta.Y * 0.005, -1.2, 1.2)
end)

RunService.RenderStepped:Connect(function()
	if not state.Active then
		return
	end

	local survivors = aliveSurvivors()
	local validTarget = false

	for _, survivor in survivors do
		if survivor == state.Target then
			validTarget = true
			break
		end
	end

	if not validTarget then
		state.Target = survivors[1]
	end

	if not state.Target then
		camera.CFrame = CFrame.fromEulerAnglesYXZ(state.Yaw, state.Pitch, 0)
		return
	end

	local character = state.Target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	if not root then
		return
	end

	local focus = root.Position + Vector3.new(0, 2, 0)
	local look = CFrame.fromEulerAnglesYXZ(state.Yaw, state.Pitch, 0).LookVector
	local desired = focus - look * state.Distance
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, entitiesFolder, player.Character }
	local hit = Workspace:Raycast(focus, desired - focus, params)

	if hit then
		desired = focus + (desired - focus).Unit * math.max(1, hit.Distance - 0.3)
	end

	camera.CFrame = CFrame.lookAt(desired, focus)
end)
