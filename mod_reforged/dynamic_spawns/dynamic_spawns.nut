::Reforged.QueueBucket.AfterHooks.push(function() {
	foreach (def in ::Reforged.Spawns.Parties)
	{
		if (def.ID in ::Const.World.Spawn && typeof ::Const.World.Spawn[def.ID] == "array" && ::Const.World.Spawn[def.ID].len() != 0)
			::Const.World.Spawn[def.ID][0] = clone ::Const.World.Spawn[def.ID][0];

		::DynamicSpawns.Public.registerParty(def);
	}

	foreach (def in ::Reforged.Spawns.UnitBlocks)
	{
		::DynamicSpawns.Public.registerUnitBlock(def);
	}

	foreach (def in ::Reforged.Spawns.Units)
	{
		if (!("Cost" in def))
			def.Cost <- ::Const.World.Spawn.Troops[def.Troop].Cost;
		::DynamicSpawns.Public.registerUnit(def);
	}

	delete ::Reforged.Spawns;
});
