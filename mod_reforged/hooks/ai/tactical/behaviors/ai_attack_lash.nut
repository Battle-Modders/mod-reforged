::Reforged.HooksMod.hook("scripts/ai/tactical/behaviors/ai_attack_lash", function(q) {
	q.m.PossibleSkills.push("actives.rf_lash_pole");

	// Vanilla calls this without arguments and so only finds targets 1 tile away. The pole flail has a range of 2.
	q.queryTargetsInMeleeRange = @(__original) { function queryTargetsInMeleeRange( _minRange = 1, _maxRange = 1, _maxLevelDifference = 1, _origin = null )
	{
		return __original(this.m.Skill.getMinRange(), this.m.Skill.getMaxRange(), this.m.Skill.getMaxLevelDifference(), _origin);
	}}.queryTargetsInMeleeRange;
});
