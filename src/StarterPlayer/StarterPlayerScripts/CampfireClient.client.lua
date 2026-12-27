local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local campfireRemote = remotes:WaitForChild("CampfireStateChanged")
local campfire = Workspace:WaitForChild("Campfire")

local function getPart(instance)
	if instance:IsA("BasePart") then
		return instance
	end

	return instance.PrimaryPart or instance:FindFirstChildOfClass("BasePart")
end

local campfirePart = getPart(campfire)
local light = campfire:FindFirstChild("FireLight") or campfire:FindFirstChildOfClass("PointLight")
local particles = campfire:FindFirstChildOfClass("ParticleEmitter")

local function update(state)
	local fuel = state and state.Fuel or campfire:GetAttribute("Fuel") or 0
	local safeRadius = state and state.SafeRadius or campfire:GetAttribute("SafeRadius") or 18
	local isLit = fuel > 0

	if state and state.IsLit ~= nil then
		isLit = state.IsLit
	end

	local ratio = fuel / 100

	if light then
		light.Enabled = isLit
		light.Brightness = 0.5 + ratio * 2.5
		light.Range = safeRadius
	end

	if particles then
		particles.Enabled = isLit
		particles.Rate = 8 + ratio * 35
	end

	if campfirePart then
		campfirePart.Color = Color3.fromRGB(80 + ratio * 175, 45 + ratio * 80, 25)
	end
end

campfireRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and payload.Fuel ~= nil then
		update(payload)
	end
end)

campfire:GetAttributeChangedSignal("Fuel"):Connect(function()
	update()
end)

update()
