::Reforged.HooksMod.hook("scripts/ai/tactical/behaviors/ai_attack_gash", function(q) {
	q.m.PossibleSkills.push("actives.rf_gouge");

	// Vanilla calls this without arguments and so only finds targets 1 tile away. Gouge has a range of 2.
	q.queryTargetsInMeleeRange = @(__original) { function queryTargetsInMeleeRange( _minRange = 1, _maxRange = 1, _maxLevelDifference = 1, _origin = null )
	{
		return __original(this.m.Skill.getMinRange(), this.m.Skill.getMaxRange(), this.m.Skill.getMaxLevelDifference(), _origin);
	}}.queryTargetsInMeleeRange;

	// Vanilla estimates the injury threshold with the sword mastery, but Gouge uses the cleaver mastery. The effect of
	// both masteries on the threshold is the same, so we only have to swap the flag during the estimate.
	q.getBestTarget = @(__original) { function getBestTarget( _entity, _skill, _targets )
	{
		if (_skill.getID() != "actives.rf_gouge")
			return __original(_entity, _skill, _targets);

		local p = _entity.getCurrentProperties();
		local isSpecializedInSwords = p.IsSpecializedInSwords;
		p.IsSpecializedInSwords = p.IsSpecializedInCleavers;
		local ret = __original(_entity, _skill, _targets);
		p.IsSpecializedInSwords = isSpecializedInSwords;
		return ret;
	}}.getBestTarget;
});
