this.rf_build_draugr_camp_action <- ::inherit("scripts/factions/faction_action", {
	m = {
		MinY = 0.8, // Spawn camps at a minimum of this Y coordinate on world map
		NumSettlements = 5, // Number of settlements to spawn
		NumSettlementsCrisisAdd = 3, // Number of additional settlements to spawn during crisis
		FirstFaneTries = 1000 // Number of random tiles to try for a Fane while there is none
	},
	function create()
	{
		this.m.ID = "rf_build_draugr_camp_action";
		this.m.IsRunOnNewCampaign = true;
		this.faction_action.create();
	}

	function onUpdate( _faction )
	{
		local numSettlements = this.m.NumSettlements;
		if (::World.FactionManager.isUndeadScourge() && ::World.FactionManager.getGreaterEvilStrength() >= 20.0)
		{
			numSettlements += this.m.NumSettlementsCrisisAdd;
		}

		if (_faction.getSettlements().len() >= numSettlements)
			return;

		this.m.Score = 2;
	}

	function onClear()
	{
	}

	function onExecute( _faction )
	{
		local camp = this.getCamp(_faction);
		if (camp != null)
		{
			local banner = this.getAppropriateBanner(camp, _faction.getSettlements(), 15, ::Const.RF_DraugrBanners);
			camp.onSpawned();
			camp.setBanner(banner);
			_faction.addSettlement(camp, false);
		}
	}

	function getCamp( _faction )
	{
		local hasFane = false;
		foreach (s in _faction.getSettlements())
		{
			if (s.getTypeID() == "location.rf_draugr_fane")
			{
				hasFane = true;
				break;
			}
		}

		local fane = "scripts/entity/world/locations/rf_draugr_fane_location";
		local locations = ::MSU.Class.WeightedContainer([
			[::World.getTime().Days < 50 ? 6 : 3, "scripts/entity/world/locations/rf_draugr_barrows_location"],
			[2, "scripts/entity/world/locations/rf_draugr_crypt_location"],
			[1, fane]
		]);

		// Guarantee at least 1 Fane at all times. Few tiles are suitable for it, so we try many of them: otherwise the
		// other locations would usually take all the slots first.
		if (!hasFane)
		{
			local tile = this.getTileForSpawn(fane, this.m.FirstFaneTries);
			if (tile != null)
			{
				return ::World.spawnLocation(fane, tile.Coords);
			}

			// There is no place for a Fane, so build one of the others
			locations.remove(fane);
		}

		local locationToSpawn = locations.roll();
		local tile = this.getTileForSpawn(locationToSpawn);

		if (tile != null)
		{
			return ::World.spawnLocation(locationToSpawn, tile.Coords);
		}
	}

	function getTileForSpawn( _locationScript, _maxTries = null )
	{
		if (_maxTries == null)
			_maxTries = ::Const.Factions.BuildCampTries;

		switch (_locationScript)
		{
			case "scripts/entity/world/locations/rf_draugr_barrows_location":
				if (::World.FactionManager.isUndeadScourge())
					return this.getTileToSpawnLocation(_maxTries, [::Const.World.TerrainType.Mountains], 6, 14, 1000, 7, 7, null, this.m.MinY);
				else
					return this.getTileToSpawnLocation(_maxTries, [::Const.World.TerrainType.Mountains], 7, 20, 1000, 7, 7, null, this.m.MinY);
				break;

			case "scripts/entity/world/locations/rf_draugr_crypt_location":
				if (::World.FactionManager.isUndeadScourge())
					return this.getTileToSpawnLocation(_maxTries, [], 8, 18, 1000, 7, 7, null, this.m.MinY);
				else
					return this.getTileToSpawnLocation(_maxTries, [], 10, 20, 1000, 7, 7, null, this.m.MinY);
				break;

			case "scripts/entity/world/locations/rf_draugr_fane_location":
				// Exclude all terrain except Mountains
				local excludedTerrain = clone ::Const.World.TerrainType;
				delete excludedTerrain.Mountains;
				delete excludedTerrain.COUNT;
				excludedTerrain = ::MSU.Table.values(excludedTerrain);

				if (::World.FactionManager.isUndeadScourge())
					return this.getTileToSpawnLocation(_maxTries, excludedTerrain, 8, 18, 1000, 7, 7, null, this.m.MinY);
				else
					return this.getTileToSpawnLocation(_maxTries, excludedTerrain, 10, 30, 1000, 7, 7, null, this.m.MinY);
				break;
		}

		return null;
	}
});

