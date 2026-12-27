local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local hidingRemote = remotes:WaitForChild("HidingAction")
local hidingSpots = Workspace:WaitForChild("HidingSpots")

local state = {
	Hidden = false,
	Spot = nil,
	CameraPosition = nil,
}

local function getPart(instance)
	if instance:IsA("BasePart") then
		return instance
	end

	return instance.PrimaryPart or instance:FindFirstChildOfClass("BasePart")
end

local gui = Instance.new("ScreenGui")
gui.Name = "HidingGUI"
gui.ResetOnSpawn = false

local gauge = Instance.new("Frame")
gauge.Name = "BreathGauge"
gauge.Size = UDim2.fromOffset(220, 28)
gauge.Position = UDim2.fromScale(0.5, 0.82)
gauge.AnchorPoint = Vector2.new(0.5, 0.5)
gauge.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
gauge.BackgroundTransparency = 0.25
gauge.BorderSizePixel = 0
gauge.Visible = false

local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.new(1, 0, 1, 0)
fill.BackgroundColor3 = Color3.fromRGB(80, 220, 120)
fill.BorderSizePixel = 0

local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBold
label.TextScaled = true
label.TextColor3 = Color3.new(1, 1, 1)
label.Text = "Souffle"

fill.Parent = gauge
label.Parent = gauge
gauge.Parent = gui
gui.Parent = playerGui

local function send(action, active)
	hidingRemote:FireServer({
		Action = action,
		Active = active,
	})
end

local function restoreCamera()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not humanoid or humanoid.Health <= 0 then
		return
	end

	camera.CameraType = Enum.CameraType.Custom
end

hidingRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end

	if payload.Action == "Entered" then
		state.Hidden = true
		state.Spot = hidingSpots:FindFirstChild(payload.Spot)
		local part = state.Spot and getPart(state.Spot)
		state.CameraPosition = part and (part.CFrame * CFrame.new(0, 0.8, 0)).Position or camera.CFrame.Position
		camera.CameraType = Enum.CameraType.Scriptable
	elseif payload.Action == "Exited" or payload.Action == "ForcedExit" then
		state.Hidden = false
		state.Spot = nil
		state.CameraPosition = nil
		gauge.Visible = false
		restoreCamera()
	elseif payload.Action == "Breath" then
		local value = math.clamp(payload.Value or 0, 0, 100)
		fill.Size = UDim2.new(value / 100, 0, 1, 0)
		fill.BackgroundColor3 = value < 30 and Color3.fromRGB(230, 60, 60)
			or value < 60 and Color3.fromRGB(230, 180, 60)
			or Color3.fromRGB(80, 220, 120)
		gauge.Visible = payload.Visible == true
		label.Text = payload.Holding and "Souffle retenu" or "Souffle"
	end
end)

RunService.RenderStepped:Connect(function()
	if not state.Hidden or not state.Spot or not state.CameraPosition then
		return
	end

	local look = camera.CFrame.LookVector
	camera.CFrame = CFrame.lookAt(state.CameraPosition, state.CameraPosition + look)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not state.Hidden or gameProcessed or UserInputService:GetFocusedTextBox() then
		return
	end

	if input.KeyCode == Enum.KeyCode.Space then
		send("HoldBreath", true)
	elseif input.KeyCode == Enum.KeyCode.E then
		send("Exit")
	end
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
	if input.KeyCode == Enum.KeyCode.Space and state.Hidden and not gameProcessed then
		send("HoldBreath", false)
	end
end)
