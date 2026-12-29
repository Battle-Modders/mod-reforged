::Reforged.HooksMod.hook("scripts/skills/actives/corpse_explosion_skill", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		// Vanilla is missing a description for this skill
		this.m.Description = ::Reforged.Mod.Tooltips.parseString("Detonate a corpse or Flesh Cradle, destroying it in a gruesome explosion. The blast deals damage to any character standing on the corpse or on adjacent tiles, friend and foe alike, and leaves a lingering miasma on all affected tiles.");
	}}.create;

	// Overwrite, because Vanilla uses a hard-coded implementation, instead of using getDefaultUtilityTooltip
	q.getTooltip = @() { function getTooltip()
	{
		local ret = this.skill.getDefaultUtilityTooltip();

		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/vision.png",
			text = "Has a range of " + ::MSU.Text.colorizeValue(this.getMaxRange()) + " tiles"
		});

		return ret;
	}}.getTooltip;
});
