local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local serverScriptService = game:GetService("ServerScriptService")
local entityModules = serverScriptService:WaitForChild("EntityModules")
local services = serverScriptService:WaitForChild("Services")
local BaseEntity = require(entityModules:WaitForChild("BaseEntity"))
local NoiseService = require(services:WaitForChild("NoiseService"))

local entitiesFolder = Workspace:WaitForChild("Entities")
local configs = {
	Stalker = require(entityModules:WaitForChild("Stalker")),
	Shadow = require(entityModules:WaitForChild("Shadow")),
	Prowler = require(entityModules:WaitForChild("Prowler")),
}

local controllers = {}
local lastSync = 0

local function getConfig(name)
	for kind, config in configs do
		if string.find(name, kind) then
			return config
		end
	end

	return nil
end

local function clearControllers()
	for _, controller in controllers do
		controller:destroy()
	end

	controllers = {}
end

local function syncControllers()
	for _, model in entitiesFolder:GetChildren() do
		if model:IsA("Model") then
			local config = getConfig(model.Name)

			if config and not controllers[model] then
				controllers[model] = BaseEntity.new(model, config)
			end
		end
	end

	for model, controller in controllers do
		if not model.Parent then
			controller:destroy()
			controllers[model] = nil
		end
	end
end

RunService.Heartbeat:Connect(function()
	if Workspace:GetAttribute("RoundPhase") ~= "Night" then
		clearControllers()
		return
	end

	local now = os.clock()

	if now - lastSync >= 0.5 then
		lastSync = now
		syncControllers()
	end

	for source, noise in NoiseService.LastNoises do
		if now - noise.Time < 2 then
			for _, controller in controllers do
				local lastId = controller.NoiseIds[source] or 0

				if noise.Id > lastId then
					controller.NoiseIds[source] = noise.Id
					controller:hearNoise(noise.Position, noise.Radius, noise.Kind)
				end
			end
		end
	end

	for _, controller in controllers do
		controller:update()
	end
end)
