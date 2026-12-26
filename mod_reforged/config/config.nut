::Reforged.Config <- {
	XPOverride = false, // Is set to true during actor.onActorKilled to prevent any xp gain via player.getXP function. Then set to false afterwards. This is to do our own override of XP gain system based on damage dealt ratios.
	VeteranPerksLevelStep = 4, // During veteran character levels, a new perk point is gained every this many levels.

	UI = {
		WorldBannerYOffset = 50
	},

	// Chance that units of a certain tier can spawn with armor attachments.
	// Is used directly within entity files to roll for the chance
	ArmorAttachmentChance = {
		Tier4 = 40,
		Tier3 = 30,
		Tier2 = 20,
		Tier1 = 10
	},

	Scouting = {
		MaxTileDistance = 3, // Max world-tile distance from a location at which the player can scout it (or hold scouting progress without decay)
		UpdateInterval = 0.25, // Virtual seconds between scouting updates
		FactionDurationSeconds = ::World.getTime().SecondsPerDay * 0.5, // In-game seconds to scout faction 0 -> 100% (linear)
		GarrisonDurationSeconds = ::World.getTime().SecondsPerDay * 0.5, // In-game seconds to scout garrison 0 -> 100% (logarithmic)
		GarrisonCurveSteepness = 9.0, // Logarithmic steepness parameter k in S(u) = 100 * ln(1 + k*u) / ln(1 + k)
		GarrisonDecayDurationSeconds = ::World.getTime().SecondsPerDay * 2.0, // In-game seconds away to decay garrison 100 -> 0%
		FactionDecayDurationSeconds = ::World.getTime().SecondsPerDay * 2.0, // In-game seconds away to decay faction 100 -> 0%
		LookoutSpeedMult = 2.0,
		// Display names and generic icons (file names in ui/orientation/, without extension) used for scouted-but-unrevealed garrisons per FactionType.
		// Factions without Name/NameSingular (e.g. NobleHouse, Settlement) fall back to faction.getName() with "unit(s) of <FactionName>" phrasing.
		FactionInfo = {
			[::Const.FactionType.Bandits] = { Name = "Brigands", NameSingular = "Brigand", Icon = "bandit_raider_orientation" }, // check-images: ignore
			[::Const.FactionType.Barbarians] = { Name = "Barbarians", NameSingular = "Barbarian", Icon = "wildman_02_orientation" }, // check-images: ignore
			[::Const.FactionType.OrientalBandits] = { Name = "Nomads", NameSingular = "Nomad", Icon = "nomad_02_orientation" }, // check-images: ignore
			[::Const.FactionType.Orcs] = { Name = "Orcs", NameSingular = "Orc", Icon = "orc_02_orientation" }, // check-images: ignore
			[::Const.FactionType.Goblins] = { Name = "Goblins", NameSingular = "Goblin", Icon = "goblin_01_orientation" }, // check-images: ignore
			[::Const.FactionType.Undead] = { Name = "Ancient Dead", NameSingular = "Ancient Dead", Icon = "skeleton_01_orientation" }, // check-images: ignore
			[::Const.FactionType.Zombies] = { Name = "Undead", NameSingular = "Undead", Icon = "zombie_01_orientation" }, // check-images: ignore
			[::Const.FactionType.RF_Draugr] = { Name = "Barrowkin", NameSingular = "Barrowkin", Icon = "rf_draugr_thrall_orientation" }, // check-images: ignore
			[::Const.FactionType.Beasts] = { Name = "Beasts", NameSingular = "Beast", Icon = "direwolf_01_orientation" }, // check-images: ignore
			[::Const.FactionType.NobleHouse] = { Icon = "footman_veteran_orientation" }, // check-images: ignore
			[::Const.FactionType.OrientalCityState] = { Icon = "conscript_orientation" }, // check-images: ignore
			[::Const.FactionType.Settlement] = { Icon = "militia_orientation" } // check-images: ignore
		}
	}
}
