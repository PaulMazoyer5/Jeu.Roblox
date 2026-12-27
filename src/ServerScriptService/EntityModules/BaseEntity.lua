local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local PathfindingService = game:GetService("PathfindingService")

local BaseEntity = {}
BaseEntity.__index = BaseEntity

local function getPart(instance)
	if instance:IsA("BasePart") then
		return instance
	end

	return instance.PrimaryPart
		or instance:FindFirstChild("HumanoidRootPart")
		or instance:FindFirstChildOfClass("BasePart")
end

local function getCampfire()
	local campfire = Workspace:FindFirstChild("Campfire")

	if not campfire or (campfire:GetAttribute("Fuel") or 0) <= 0 then
		return nil, 0
	end

	return getPart(campfire), campfire:GetAttribute("SafeRadius") or 18
end

function BaseEntity.new(model, config)
	local self = setmetatable({}, BaseEntity)
	local root = getPart(model)

	self.Model = model
	self.Config = config
	self.Root = root
	self.Speed = config.Speed or 4
	self.VisionRange = config.VisionRange or 20
	self.Hearing = config.Hearing or 1
	self.HiddenHearing = config.HiddenHearing or 1
	self.AttackDamage = config.AttackDamage or 20
	self.AttackCooldown = config.AttackCooldown or 1.2
	self.SpawnPosition = root and root.Position or Vector3.zero
	self.Target = nil
	self.InvestigatePosition = nil
	self.InvestigateUntil = 0
	self.PatrolTarget = nil
	self.PatrolUntil = 0
	self.Path = nil
	self.WaypointIndex = 1
	self.PathComputing = false
	self.LastPath = 0
	self.LastPerception = 0
	self.LastAttack = 0
	self.Frozen = false
	self.Dead = false
	self.NoiseIds = {}

	if root then
		root.Anchored = false
		root:SetNetworkOwner(nil)
		root.AssemblyLinearVelocity = Vector3.zero
	end

	model:SetAttribute("State", "Idle")
	model:SetAttribute("Frozen", false)
	return self
end

function BaseEntity:setState(state)
	self.State = state
	self.Model:SetAttribute("State", state)
end

function BaseEntity:stop()
	if self.Root then
		local velocity = self.Root.AssemblyLinearVelocity
		self.Root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
	end
end

function BaseEntity:moveTo(destination)
	if self.Dead or self.Frozen or not self.Root then
		return
	end

	local direction = destination - self.Root.Position
	direction = Vector3.new(direction.X, 0, direction.Z)

	if direction.Magnitude < 0.2 then
		self:stop()
		return
	end

	self.Root.CFrame = CFrame.lookAt(self.Root.Position, self.Root.Position + direction)
	self.Root.AssemblyLinearVelocity = direction.Unit * self.Speed
		+ Vector3.new(0, self.Root.AssemblyLinearVelocity.Y, 0)
end

function BaseEntity:raycastClear(origin, targetPosition, filters)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = filters
	return Workspace:Raycast(origin, targetPosition - origin, params) == nil
end

function BaseEntity:canSee(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if player:GetAttribute("IsEliminated") or not self.Root or not character or not root or not humanoid or humanoid.Health <= 0 then
		return false
	end

	if character:GetAttribute("IsHidden") then
		return false
	end

	local distance = (root.Position - self.Root.Position).Magnitude

	if distance > self.VisionRange then
		return false
	end

	if distance > 4 then
		local direction = (root.Position - self.Root.Position).Unit

		if self.Root.CFrame.LookVector:Dot(direction) < (self.Config.FOVDot or 0.1) then
			return false
		end
	end

	return self:raycastClear(
		self.Root.Position + Vector3.new(0, 2, 0),
		root.Position + Vector3.new(0, 1, 0),
		{ self.Model, character }
	)
end

function BaseEntity:findTarget()
	local nearest = nil
	local nearestDistance = math.huge

	for _, player in Players:GetPlayers() do
		if self:canSee(player) then
			local root = player.Character:FindFirstChild("HumanoidRootPart")
			local distance = (root.Position - self.Root.Position).Magnitude

			if distance < nearestDistance then
				nearest = player
				nearestDistance = distance
			end
		end
	end

	return nearest
end

function BaseEntity:inSafeZone(position)
	local campfirePart, safeRadius = getCampfire()
	return campfirePart ~= nil and (position - campfirePart.Position).Magnitude <= safeRadius
end

function BaseEntity:isIlluminated()
	if not self.Root then
		return false
	end

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if head and humanoid and humanoid.Health > 0 and character:GetAttribute("FlashlightOn") then
			local targetPosition = self.Root.Position + Vector3.new(0, 1, 0)
			local distance = (targetPosition - head.Position).Magnitude

			if distance <= 24 then
				local direction = (targetPosition - head.Position).Unit

				if head.CFrame.LookVector:Dot(direction) > 0.65 and self:raycastClear(head.Position, targetPosition, { character, self.Model }) then
					return true
				end
			end
		end
	end

	return false
end

function BaseEntity:computePath(destination)
	local now = os.clock()

	if self.PathComputing or now - self.LastPath < 1.2 or not self.Root then
		return
	end

	self.PathComputing = true
	self.LastPath = now
	local path = PathfindingService:CreatePath({
		AgentRadius = 1,
		AgentHeight = 4,
		AgentCanJump = false,
	})
	local startPosition = self.Root.Position

	task.spawn(function()
		local success = pcall(function()
			path:ComputeAsync(startPosition, destination)
		end)

		self.PathComputing = false

		if self.Dead or not success or path.Status ~= Enum.PathStatus.Success then
			self.Path = nil
			return
		end

		self.Path = path:GetWaypoints()
		self.WaypointIndex = #self.Path > 1 and 2 or 1
	end)
end

function BaseEntity:pickPatrol()
	local radius = self.Config.PatrolRadius or 12
	local offset = Vector3.new(
		math.random(-radius, radius),
		0,
		math.random(-radius, radius)
	)
	self.PatrolTarget = self.SpawnPosition + offset
	self.PatrolUntil = os.clock() + 6
end

function BaseEntity:hearNoise(position, radius, kind)
	if self.Dead or not self.Root then
		return
	end

	local hiddenNoise = kind == "Breathing"
		or kind == "BreathGasp"
		or kind == "ForcedExit"
		or kind == "PanicGasp"
	local hearing = hiddenNoise and self.HiddenHearing or self.Hearing
	local effectiveRadius = radius * hearing

	if (position - self.Root.Position).Magnitude <= effectiveRadius then
		self.InvestigatePosition = position
		self.InvestigateUntil = os.clock() + (kind == "Sprint" and 4 or 6)

		if not self.Target then
			self:setState("Investigate")
		end
	end
end

function BaseEntity:update()
	if self.Dead then
		return
	end

	local entityHumanoid = self.Model:FindFirstChildOfClass("Humanoid")

	if not self.Model.Parent or not self.Root or not self.Root.Parent or (entityHumanoid and entityHumanoid.Health <= 0) then
		self:destroy()
		return
	end

	local now = os.clock()
	self.Frozen = self.Config.FreezeWhenLit == true and self:isIlluminated()
	self.Model:SetAttribute("Frozen", self.Frozen)

	if self.Frozen then
		self:stop()
		self:setState("Frozen")
		return
	end

	if now - self.LastPerception >= 0.25 then
		self.LastPerception = now
		local target = self:findTarget()

		if target then
			self.Target = target
			self:setState("Chase")
		elseif self.Target then
			local character = self.Target.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if not character or not humanoid or humanoid.Health <= 0 or character:GetAttribute("IsHidden") then
				self.Target = nil
			end
		end

		if not self.Target then
			if now < self.InvestigateUntil and self.InvestigatePosition then
				self:setState("Investigate")
			else
				self:setState("Patrol")
			end
		end
	end

	local campfirePart, safeRadius = getCampfire()

	if campfirePart and (self.Root.Position - campfirePart.Position).Magnitude < safeRadius + 1 then
		local away = self.Root.Position - campfirePart.Position
		away = Vector3.new(away.X, 0, away.Z)

		if away.Magnitude < 0.1 then
			away = Vector3.new(1, 0, 0)
		end

		self:moveTo(self.Root.Position + away.Unit * 8)
		return
	end

	local destination = nil

	if self.Target then
		local targetRoot = self.Target.Character and self.Target.Character:FindFirstChild("HumanoidRootPart")

		if targetRoot and not self:inSafeZone(targetRoot.Position) then
			destination = targetRoot.Position
		else
			self.Target = nil
			destination = self.InvestigatePosition
		end
	elseif now < self.InvestigateUntil and self.InvestigatePosition then
		destination = self.InvestigatePosition
	else
		if not self.PatrolTarget or now >= self.PatrolUntil or (self.Root.Position - self.PatrolTarget).Magnitude < 2 then
			self:pickPatrol()
		end

		destination = self.PatrolTarget
	end

	if not destination then
		self:stop()
		return
	end

	if not self.Target and (self.Root.Position - destination).Magnitude < 1.5 then
		self.InvestigateUntil = 0
		self.Path = nil
		self:pickPatrol()
		destination = self.PatrolTarget
	end

	self:computePath(destination)
	local moved = false

	if self.Path and self.WaypointIndex <= #self.Path then
		local waypoint = self.Path[self.WaypointIndex]

		if (self.Root.Position - waypoint.Position).Magnitude < 1 then
			self.WaypointIndex += 1
		else
			self:moveTo(waypoint.Position)
			moved = true
		end
	end

	if not moved then
		self:moveTo(destination)
	end

	if self.Target then
		local targetRoot = self.Target.Character and self.Target.Character:FindFirstChild("HumanoidRootPart")
		local targetHumanoid = self.Target.Character and self.Target.Character:FindFirstChildOfClass("Humanoid")

		if targetRoot and targetHumanoid and (targetRoot.Position - self.Root.Position).Magnitude < 2.2 then
			if now - self.LastAttack >= self.AttackCooldown then
				self.LastAttack = now
				targetHumanoid:TakeDamage(self.AttackDamage)
			end
		end
	end
end

function BaseEntity:destroy()
	self.Dead = true
	self:stop()
	self.Model:SetAttribute("State", "Dead")
end

return BaseEntity
