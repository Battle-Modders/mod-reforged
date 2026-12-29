this.rf_vampire_lord_agent <- ::inherit("scripts/ai/tactical/agents/vampire_agent", {
	m = {},
	function create()
	{
		this.vampire_agent.create();
		this.m.Properties.BehaviorMult[::Const.AI.Behavior.ID.Swing] = 3.0;
		this.m.Properties.BehaviorMult[::Const.AI.Behavior.ID.Split] = 3.0;
	}

	function onUpdate()
	{
		this.vampire_agent.onUpdate();

		// Don't use Darkflight first when at Max AP and able to use Swing or Split effectively.
		local actor = this.getActor();
		if (actor.isDisarmed() || actor.getActionPoints() < actor.getActionPointsMax())
			return;

		local weapon = actor.getMainhandItem();
		if (weapon == null)
			return;

		local hasSplit = false;
		local hasSwing = false;
		foreach (s in weapon.getSkills())
		{
			// Compare exact IDs because e.g. `actives.split_shield` also contains "split".
			switch (s.getID())
			{
				case "actives.split":
				case "actives.rf_cleaving_split":
					hasSplit = hasSplit || s.isUsable();
					break;

				case "actives.swing":
				case "actives.rf_cleaving_swing":
					hasSwing = hasSwing || s.isUsable();
					break;
			}
		}

		if (!hasSplit && !hasSwing)
			return;

		local myTile = actor.getTile();
		local adjacentEnemies = array(6, false);
		local canSplit = false;
		// The index must be the direction, so we can't use ::MSU.Tile.getNeighbors, which skips missing tiles.
		for (local i = 0; i < 6; i++)
		{
			if (!myTile.hasNextTile(i))
				continue;

			local nextTile = myTile.getNextTile(i);
			if (!nextTile.IsOccupiedByActor || nextTile.getEntity().isAlliedWith(actor))
				continue;

			adjacentEnemies[i] = true;
			if (hasSplit && !canSplit && nextTile.hasNextTile(i))
			{
				local nextnextTile = nextTile.getNextTile(i);
				canSplit = nextnextTile.IsOccupiedByActor && !nextnextTile.getEntity().isAlliedWith(actor);
			}
		}

		local canSwing = false;
		if (hasSwing && !canSplit)
		{
			for (local i = 0; i < 6; i++)
			{
				if (adjacentEnemies[i] && (adjacentEnemies[(i + 1) % 6] || adjacentEnemies[(i + 2) % 6]))
				{
					canSwing = true;
					break;
				}
			}
		}

		if (canSplit || canSwing)
		{
			this.m.Properties.BehaviorMult[::Const.AI.Behavior.ID.Darkflight] = 0.0;
		}
	}
});
