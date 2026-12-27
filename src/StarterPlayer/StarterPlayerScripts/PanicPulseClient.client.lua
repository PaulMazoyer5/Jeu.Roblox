local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "PanicPulseGUI"
gui.ResetOnSpawn = false

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.new(0, 0, 0)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.Active = false
flash.Parent = gui

gui.Parent = playerGui

local gasp = nil
local sounds = ReplicatedStorage:FindFirstChild("Sounds")
local gaspAsset = sounds and sounds:FindFirstChild("Gasp")

if gaspAsset and gaspAsset:IsA("Sound") then
	gasp = Instance.new("Sound")
	gasp.Name = "PanicGasp"
	gasp.SoundId = gaspAsset.SoundId
	gasp.Volume = 0.7
	gasp.Parent = SoundService
end

local attributeConnection = nil
local shakeConnection = nil

local function onPulse()
	if gasp then
		gasp.TimePosition = 0
		gasp:Play()
	end

	flash.BackgroundTransparency = 0.75
	local flashTween = TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 })
	flashTween:Play()

	if shakeConnection then
		shakeConnection:Disconnect()
	end

	local original = camera.CFrame
	local started = os.clock()
	shakeConnection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started

		if elapsed >= 0.25 then
			shakeConnection:Disconnect()
			shakeConnection = nil
			return
		end

		local strength = 1 - elapsed / 0.25
		local now = os.clock()
		camera.CFrame = original * CFrame.Angles(
			math.sin(now * 90) * 0.012 * strength,
			math.sin(now * 70) * 0.008 * strength,
			math.sin(now * 80) * 0.02 * strength
		)
	end)
end

local function watchCharacter(character)
	if attributeConnection then
		attributeConnection:Disconnect()
	end

	attributeConnection = character:GetAttributeChangedSignal("PanicPulseTime"):Connect(function()
		if (character:GetAttribute("PanicPulseTime") or 0) > 0 then
			onPulse()
		end
	end)
end

player.CharacterAdded:Connect(watchCharacter)

if player.Character then
	watchCharacter(player.Character)
end
