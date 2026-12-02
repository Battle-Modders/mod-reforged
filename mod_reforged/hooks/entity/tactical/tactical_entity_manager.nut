::Reforged.HooksMod.hook("scripts/entity/tactical/tactical_entity_manager", function(q) {
	// Vanilla ambushes call placePlayersAtCenter() to scatter the company; with the Lookout follower
	// hired, deploy in normal formation shifted to the center (offset 3) instead of scattering.
	q.placePlayersAtCenter = @(__original) { function placePlayersAtCenter( _players )
	{
		if (!::Tactical.State.isScenarioMode() && ("Retinue" in ::World) && ::World.Retinue != null && ::World.Retinue.hasFollower("follower.lookout"))
		{
			return this.placePlayersInFormation(_players, 3);
		}

		return __original(_players);
	}}.placePlayersAtCenter;
});
