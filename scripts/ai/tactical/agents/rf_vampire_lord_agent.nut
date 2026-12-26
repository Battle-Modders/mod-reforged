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
		if (actor.getActionPoints() == actor.getActionPointsMax())
		{
			local myTile = actor.getTile();
			local adjacentEnemies = array(6, false);
			local canSplit = false;
			for (local i = 0; i < 6; i++)
			{
				if (!myTile.hasNextTile(i))
					continue;

				local nextTile = myTile.getNextTile(i);
				if (nextTile.IsOccupiedByActor && !nextTile.getEntity().isAlliedWith(actor))
				{
					adjacentEnemies[i] = true;
					if (!canSplit && nextTile.hasNextTile(i))
					{
						local nextnextTile = nextTile.getNextTile(i);
						if (nextnextTile.IsOccupiedByActor && !nextnextTile.getEntity().isAlliedWith(actor))
						{
							canSplit = true;
						}
					}
				}
			}

			local canSwing = false;
			if (!canSplit)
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
	}
});
