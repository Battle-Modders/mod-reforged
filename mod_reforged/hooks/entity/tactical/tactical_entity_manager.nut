::Reforged.HooksMod.hook("scripts/entity/tactical/tactical_entity_manager", function(q) {
	q.placePlayersAtCenter = @(__original) { function placePlayersAtCenter( _players )
	{
		if (!::Tactical.State.isScenarioMode() && ("Retinue" in ::World) && ::World.Retinue != null && ::World.Retinue.hasFollower("follower.lookout"))
		{
			return this.placePlayersInFormation(_players, 3);
		}

		return __original(_players);
	}}.placePlayersAtCenter;
});
