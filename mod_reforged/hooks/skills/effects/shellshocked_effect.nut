::Reforged.HooksMod.hook("scripts/skills/effects/shellshocked_effect", function(q) {
	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret = __original();
		ret.push({
			id = 18,
			type = "text",
			icon = "ui/icons/morale.png",
			text = ::Reforged.Mod.Tooltips.parseString("Triggers a negative [morale check|Concept.Morale] when first applied, but not when refreshed.")
		});
		return ret;
	}}.getTooltip;
});
