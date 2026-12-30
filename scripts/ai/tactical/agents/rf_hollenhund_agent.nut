this.rf_hollenhund_agent <- ::inherit("scripts/ai/tactical/agents/ghoul_agent", {
	m = {},
	function create()
	{
		this.ghoul_agent.create();
		this.m.Properties.EngageFlankingMult = 2.0;
	}

	function onAddBehaviors()
	{
		this.addBehavior(::new("scripts/ai/tactical/behaviors/ai_roam"));
		this.addBehavior(::new("scripts/ai/tactical/behaviors/ai_engage_melee"));
		this.addBehavior(::new("scripts/ai/tactical/behaviors/ai_break_free"));
		this.addBehavior(::new("scripts/ai/tactical/behaviors/ai_attack_default"));
	}

	// Nachzehrers hold back during the first rounds while other allies outnumber them. Hollenhunds only do this
	// alongside zombies, but the parent function counts everyone who isn't a Nachzehrer, including other Hollenhunds.
	function onUpdate()
	{
		this.ghoul_agent.onUpdate();

		local hollenhunds = 0;
		local zombies = 0;

		foreach (ally in this.m.KnownAllies)
		{
			if (ally.getType() == ::Const.EntityType.RF_Hollenhund)
			{
				hollenhunds++;
			}
			else if (ally.getFlags().has("zombie_minion"))
			{
				zombies++;
			}
		}

		if (hollenhunds >= zombies)
		{
			this.m.Properties.BehaviorMult[::Const.AI.Behavior.ID.EngageMelee] = 1.0;
			this.m.Properties.PreferWait = false;
		}
	}
});
