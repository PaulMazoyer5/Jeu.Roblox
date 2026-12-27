local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "SanityGUI"
gui.ResetOnSpawn = false

local overlay = Instance.new("Frame")
overlay.Name = "PanicVignette"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(120, 0, 0)
overlay.BackgroundTransparency = 1
overlay.BorderSizePixel = 0
overlay.Active = false
overlay.Parent = gui

gui.Parent = playerGui

local colorCorrection = Instance.new("ColorCorrectionEffect")
colorCorrection.Name = "SanityColorCorrection"
colorCorrection.Parent = Lighting

local blur = Instance.new("BlurEffect")
blur.Name = "SanityBlur"
blur.Size = 0
blur.Parent = Lighting

local heartbeat = nil
local sounds = ReplicatedStorage:FindFirstChild("Sounds")
local heartbeatAsset = sounds and sounds:FindFirstChild("Heartbeat")

if heartbeatAsset and heartbeatAsset:IsA("Sound") then
	heartbeat = Instance.new("Sound")
	heartbeat.Name = "Heartbeat"
	heartbeat.SoundId = heartbeatAsset.SoundId
	heartbeat.Looped = true
	heartbeat.Volume = 0.45
	heartbeat.Parent = SoundService
end

RunService.Heartbeat:Connect(function()
	local character = player.Character
	local sanity = character and character:GetAttribute("Sanity") or 100
	local nearby = character and character:GetAttribute("EntityNearby") == true
	local intensity = math.clamp((40 - sanity) / 40, 0, 1)

	colorCorrection.Saturation = -0.45 * (1 - sanity / 100)
	blur.Size = sanity < 50 and (50 - sanity) / 50 * 8 or 0

	if sanity < 40 then
		local bpm = 70 + intensity * 70 + (nearby and 20 or 0)
		local pulse = (math.sin(os.clock() * (bpm / 60) * 2 * math.pi) + 1) / 2
		overlay.BackgroundTransparency = 0.94 - pulse * 0.22 * intensity

		if heartbeat then
			if not heartbeat.IsPlaying then
				heartbeat:Play()
			end

			heartbeat.PlaybackSpeed = bpm / 60
		end
	else
		overlay.BackgroundTransparency = 1

		if heartbeat and heartbeat.IsPlaying then
			heartbeat:Stop()
		end
	end
end)
