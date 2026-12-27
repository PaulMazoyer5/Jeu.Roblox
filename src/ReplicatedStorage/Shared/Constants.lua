local Constants = {
	Round = {
		Lobby = "Lobby",
		Night = "Night",
		Victory = "Victory",
		Defeat = "Defeat",
	},
	MaxWood = 5,
	Campfire = {
		InitialFuel = 60,
		FuelPerWood = 25,
		FuelDrain = 0.7,
		SafeRadius = 18,
		SanityRegen = 4,
	},
	Mobility = {
		BaseWalkSpeed = 16,
		SprintWalkSpeed = 24,
		CrouchWalkSpeed = 8,
		SprintDrain = 18,
		StaminaRegen = 12,
		SprintNoiseRadius = 34,
		CrouchNoiseRadius = 5,
		FlashlightDrain = 1.1,
	},
	Hiding = {
		BreathDrain = 22,
		BreathRegen = 16,
		EntityRadius = 14,
	},
	Panic = {
		HeartbeatThreshold = 40,
		CrisisThreshold = 15,
		CrisisCooldown = 12,
	},
}

return Constants
