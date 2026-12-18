::Reforged.HooksMod.hook("scripts/events/event_manager", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.addSpecialEvent("event.rf_oathtakers_take_oaths_in_regular_origins");
	}}.create;

	// Forget the attacked location if the player leaves it through its enter event.
	// If the event started a combat instead, the combat dialog is open now.
	q.processInput = @(__original) { function processInput( _option )
	{
		local hadEvent = this.m.ActiveEvent != null;
		local ret = __original(_option);
		if (hadEvent && this.m.ActiveEvent == null && !::World.State.getMenuStack().hasBacksteps())
			::World.State.m.RF_CombatTarget = null;

		return ret;
	}}.processInput;
});
