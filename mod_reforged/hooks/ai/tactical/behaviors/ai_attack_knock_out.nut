::Reforged.HooksMod.hook("scripts/ai/tactical/behaviors/ai_attack_knock_out", function(q) {
	q.m.PossibleSkills.push("actives.rf_hook_shield");
	q.m.PossibleSkills.push("actives.rf_deep_impact");

	// Vanilla skips targets who are immune to stun for all skills except those that disarm. Hook Shield and Deep Impact
	// don't stun, so we hide the immunity from the vanilla function for them.
	q.getBestTarget = @(__original) { function getBestTarget( _entity, _skill, _targets )
	{
		// Function is a generator.
		local isStunning = _skill.getID() != "actives.rf_hook_shield" && _skill.getID() != "actives.rf_deep_impact";
		local ret, gen = __original(_entity, _skill, _targets);
		while (ret == null)
		{
			// The original yields across frames, so the immunity must be back in place whenever it does.
			local immune = [];
			if (!isStunning)
			{
				foreach (target in _targets)
				{
					local p = target.getCurrentProperties();
					if (p.IsImmuneToStun)
					{
						p.IsImmuneToStun = false;
						immune.push(p);
					}
				}
			}

			ret = resume gen;

			foreach (p in immune)
			{
				p.IsImmuneToStun = true;
			}

			if (ret == null)
				yield null;
		}

		return ret;
	}}.getBestTarget;
});
