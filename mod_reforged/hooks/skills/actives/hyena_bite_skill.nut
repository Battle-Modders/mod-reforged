::Reforged.HooksMod.hook("scripts/skills/actives/hyena_bite_skill", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		// Vanilla is missing a description for this skill
		this.m.Description = "An attack adept at piercing through armor to get to the flesh beneath!";
	}}.create;

	// Vanilla doesn't have a getTooltip function defined for this skill
	q.getTooltip = @() { function getTooltip()
	{
		local ret = this.skill.getDefaultTooltip();
		local stacks = this.RF_getBleedStacks();
		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/special.png",
			text = ::Reforged.Mod.Tooltips.parseString("Inflicts " + (stacks == 1 ? "" : ::MSU.Text.colorPositive(stacks) + " stacks of ") + "[$ $|Skill+bleeding_effect] when dealing at least " + ::MSU.Text.colorNegative(::Const.Combat.MinDamageToApplyBleeding) + " damage to [Hitpoints|Concept.Hitpoints]")
		});
		return ret;
	}}.getTooltip;

	// Vanilla gives Frenzied Hyenas a higher bleeding damage, which has no effect in Reforged, so they apply more stacks instead.
	// The original function applies the first stack. We add the others under the same conditions.
	q.onUse = @(__original) { function onUse( _user, _targetTile )
	{
		local target = _targetTile.getEntity();
		local hp = target.getHitpoints();
		local ret = __original(_user, _targetTile);

		if (!ret || !_user.isAlive() || _user.isDying())
			return ret;

		if (target.isAlive() && !target.isDying() && !target.getCurrentProperties().IsImmuneToBleeding && hp - target.getHitpoints() >= ::Const.Combat.MinDamageToApplyBleeding)
		{
			for (local i = 1; i < this.RF_getBleedStacks(); i++)
			{
				target.getSkills().add(::new("scripts/skills/effects/bleeding_effect"));
			}
		}

		return ret;
	}}.onUse;

	q.RF_getBleedStacks <- { function RF_getBleedStacks()
	{
		return ::MSU.isKindOf(this.getContainer().getActor(), "hyena_high") ? 2 : 1;
	}}.RF_getBleedStacks;
});
