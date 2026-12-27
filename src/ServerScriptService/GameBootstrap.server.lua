local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local remoteNames = {
	"CampfireStateChanged",
	"HidingAction",
	"NoiseEmitted",
	"PlayerMobilityAction",
	"RoundStateChanged",
	"ObjectiveStateChanged",
}

for _, name in remoteNames do
	if not remotes:FindFirstChild(name) then
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotes
	end
end

if not ServerStorage:FindFirstChild("RoundCommands") then
	local commands = Instance.new("BindableEvent")
	commands.Name = "RoundCommands"
	commands.Parent = ServerStorage
end

local folders = {
	"LobbySpawns",
	"MapSpawns",
	"Entities",
	"WoodSpawns",
	"LootSpots",
	"Generators",
	"HidingSpots",
}

for _, name in folders do
	if not Workspace:FindFirstChild(name) then
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = Workspace
	end
end

if not Workspace.MapSpawns:FindFirstChild("Entities") then
	local entitySpawns = Instance.new("Folder")
	entitySpawns.Name = "Entities"
	entitySpawns.Parent = Workspace.MapSpawns
end

if Workspace:GetAttribute("RoundPhase") == nil then
	Workspace:SetAttribute("RoundPhase", "Lobby")
end

if Workspace:GetAttribute("RoundTimeRemaining") == nil then
	Workspace:SetAttribute("RoundTimeRemaining", 30)
end

if Workspace:GetAttribute("AliveSurvivors") == nil then
	Workspace:SetAttribute("AliveSurvivors", 0)
end
