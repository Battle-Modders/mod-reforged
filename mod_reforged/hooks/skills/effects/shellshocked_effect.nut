::Reforged.HooksMod.hook("scripts/skills/effects/shellshocked_effect", function(q) {
	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret = __original();
		ret.push({
			id = 18,
			type = "text",
			icon = "ui/icons/morale.png",
			text = ::Reforged.Mod.Tooltips.parseString("Triggers a negative [morale check|Concept.Morale] when applied, if the enemy is not currently experiencing this effect.")
		});
		return ret;
	}}.getTooltip;
});
