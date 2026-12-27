local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local noiseRemote = remotes:WaitForChild("NoiseEmitted")

local NoiseService = {
	LastNoises = {},
	NextId = 0,
}

function NoiseService.Emit(source, kind, radius, position)
	local character = if source:IsA("Player") then source.Character else source
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local noisePosition = position or (root and root.Position) or Vector3.zero
	local now = os.clock()

	NoiseService.NextId += 1

	local noise = {
		Id = NoiseService.NextId,
		Time = now,
		Position = noisePosition,
		Radius = radius,
		Kind = kind,
		Source = source,
	}

	NoiseService.LastNoises[source] = noise

	if character and character:IsA("Model") then
		character:SetAttribute("LastNoiseTime", now)
		character:SetAttribute("LastNoiseRadius", radius)
		character:SetAttribute("LastNoiseKind", kind)
	end

	noiseRemote:FireAllClients({
		Id = noise.Id,
		Time = now,
		Position = noisePosition,
		Radius = radius,
		Kind = kind,
		Source = source.Name,
	})
end

return NoiseService
