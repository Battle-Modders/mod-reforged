::Reforged.HooksMod.hook("scripts/ui/screens/world/world_combat_dialog", function(q) {
	// Called when the combat dialog closes for any reason. If the player engaged, the combat was already set up.
	q.hide = @(__original) { function hide()
	{
		::World.State.m.RF_CombatTarget = null;
		::World.State.m.RF_CombatChoice = null;
		return __original();
	}}.hide;
});
