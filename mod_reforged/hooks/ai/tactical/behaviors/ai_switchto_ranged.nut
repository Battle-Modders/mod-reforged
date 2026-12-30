::Reforged.HooksMod.hook("scripts/ai/tactical/behaviors/ai_switchto_ranged", function(q) {
	// Prevent AI from swapping to ranged weapon when close to enemy melee units
	// because dropping your Reach is a bad idea in this case
	q.onEvaluate = @(__original) { function onEvaluate( _entity )
	{
		// If it were a ranged unit who swapped temporarily to melee, allow to switch back to ranged
		// so that its ai agent's ranged ai behaviors can work properly (they usually require a ranged weapon equipped).
		if (this.getAgent().getProperties().IsRangedUnit)
			return __original(_entity);

		// Our check needs pathfinding, so do it only when vanilla wants to switch, e.g. not without a ranged weapon in the bag
		local score = __original(_entity);
		if (score <= 0)
			return score;

		local myTile = _entity.getTile();

		foreach (enemy in this.getAgent().getKnownOpponents())
		{
			if (::MSU.isNull(enemy.Actor) || enemy.Actor.getMoraleState() == ::Const.MoraleState.Fleeing || enemy.Actor.isArmedWithRangedWeapon())
			{
				continue;
			}

			if (myTile.getDistanceTo(enemy.Tile) > ::Math.max(_entity.getIdealRange(), ::Const.AI.Behavior.SwitchToRangedMaxDangerDist))
			{
				continue;
			}

			if (enemy.Tile.getZoneOfControlCountOtherThan(enemy.Actor.getAlliedFactions()) >= ::Const.AI.Behavior.SwitchToRangedIgnoreDangerMinZones)
			{
				continue;
			}

			// If an enemy can reach us in 1 turn, don't swap to a ranged weapon
			if (this.queryActorTurnsNearTarget(enemy.Actor, myTile, _entity).Turns <= 1)
			{
				// Vanilla has already picked a weapon, so we have to discard it if we do a custom return.
				this.m.WeaponToEquip = null;
				return ::Const.AI.Behavior.Score.Zero;
			}
		}

		return score;
	}}.onEvaluate;
});
