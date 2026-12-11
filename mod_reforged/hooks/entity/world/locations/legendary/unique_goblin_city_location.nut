::Reforged.HooksMod.hook("scripts/entity/world/locations/legendary/unique_goblin_city_location", function(q) {
	q.RF_canReceiveReinforcements = @() { function RF_canReceiveReinforcements()
	{
		return this.m.Troops.len() < 43; // Vanilla adds up to 6 troops before every combat, up to this maximum
	}}.RF_canReceiveReinforcements;
});
