::Reforged.HooksMod.hook("scripts/ai/tactical/agents/military_melee_agent", function(q) {
	q.onUpdate = @(__original) { function onUpdate()
	{
		local actor = this.getActor();
		// Switcheroo our RF_KnightAnointed to Knight because vanilla  sets some
		// custom behavior e.g. no Protect and half Shieldwall mult for Knights.
		if (actor.getType() == ::Const.EntityType.RF_KnightAnointed)
		{
			actor.m.Type = ::Const.EntityType.Knight;
			__original();
			actor.m.Type = ::Const.EntityType.RF_KnightAnointed;
			return;
		}

		__original();
	}}.onUpdate;
});
