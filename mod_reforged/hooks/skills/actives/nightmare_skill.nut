::Reforged.HooksMod.hook("scripts/skills/actives/nightmare_skill", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		// Vanilla is missing a description for this skill
		this.m.Description = "Plunge your target into a world of nightmares and feast upon their souls while they sleep!";
	}}.create;

	// Vanilla doesn't have a getTooltip function defined for this skill
	q.getTooltip = @() { function getTooltip()
	{
		// Not getDefaultTooltip, because the damage of this skill doesn't come from the properties of its user,
		// but from getDamage and onDelayedEffect, which depend on the Resolve of the target.
		local ret = this.skill.getDefaultUtilityTooltip();
		ret.push({
			id = 9,
			type = "text",
			icon = "ui/icons/regular_damage.png",
			text = ::Reforged.Mod.Tooltips.parseString("Inflicts " + ::MSU.Text.colorDamage(25) + " - " + ::MSU.Text.colorDamage(30) + " damage that ignores armor, reduced by " + ::MSU.Text.colorDamage(1) + " for every " + ::MSU.Text.colorDamage(4) + " [Resolve|Concept.Bravery] of the target, down to a minimum of " + ::MSU.Text.colorDamage(5) + " - " + ::MSU.Text.colorDamage(10))
		});
		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/vision.png",
			text = "Has a range of " + ::MSU.Text.colorizeValue(this.getMaxRange()) + " tiles"
		});
		ret.push({
			id = 20,
			type = "text",
			icon = "ui/icons/warning.png",
			text = ::Reforged.Mod.Tooltips.parseString("Can only be used on [$ $|Skill+sleeping_effect] targets")
		});
		return ret;
	}}.getTooltip;

	q.onAnySkillUsed = @(__original) function( _skill, _targetEntity, _properties )
	{
		__original(_skill, _targetEntity, _properties)
		if (_skill == this)
		{
			// VanillaFix: Vanilla does not set the Armor Damage of this skill to 0 (unlike they do on Puncture), which causes a confusing skill tooltip
			_properties.DamageArmorMult *= 0.0;
		}
	}
});
