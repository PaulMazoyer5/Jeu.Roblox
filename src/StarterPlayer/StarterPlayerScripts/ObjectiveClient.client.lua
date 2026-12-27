local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local objectiveRemote = remotes:WaitForChild("ObjectiveStateChanged")

local gui = Instance.new("ScreenGui")
gui.Name = "ObjectiveNotifications"
gui.ResetOnSpawn = false

local label = Instance.new("TextLabel")
label.Name = "Notification"
label.Size = UDim2.fromOffset(440, 64)
label.Position = UDim2.fromScale(0.5, 0.12)
label.AnchorPoint = Vector2.new(0.5, 0)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBold
label.TextScaled = true
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeTransparency = 0
label.TextTransparency = 1
label.Parent = gui

gui.Parent = playerGui

local version = 0
local tween = nil

local function showNotification(text)
	version += 1
	local currentVersion = version
	label.Text = text
	label.TextTransparency = 0

	if tween then
		tween:Cancel()
	end

	task.delay(2.5, function()
		if currentVersion == version then
			tween = TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 1 })
			tween:Play()
		end
	end)
end

objectiveRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end

	if payload.Type == "Loot" then
		if payload.Reward == "Wood" then
			showNotification("Bois récupéré")
		else
			showNotification("Batterie de lampe rechargée")
		end
	elseif payload.Type == "Generator" then
		if payload.Progress == 100 then
			showNotification(string.format("%s réparé — temps accéléré", payload.Name))
		else
			showNotification(string.format("%s : %d%%", payload.Name, payload.Progress))
		end
	end
end)
