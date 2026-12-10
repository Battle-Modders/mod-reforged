::Reforged.HooksMod.hook("scripts/skills/effects/shellshocked_effect", function(q) {
	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret = __original();

		ret.push({
			id = 18,
			type = "text",
			icon = "ui/icons/bravery.png",
			text = ::Reforged.Mod.Tooltips.parseString("Triggers a negative [morale check|Concept.Morale] when added")
		});

		return ret;
	}}.getTooltip;

	// We make onRefresh behave like onAdded because onAdded has complex logic in it
	// e.g. status resistance and morale check.
	q.onRefresh = @() { function onRefresh()
	{
		// Switcheroo removeSelf because we don't want the onAdded() logic to
		// remove the effect if it is being refreshed.
		local wasRemoved = false;

		local original_removeSelf = this.removeSelf;
		this.removeSelf = @() wasRemoved = true;
		this.onAdded();
		this.removeSelf = original_removeSelf;

		if (!wasRemoved)
		{
			this.spawnIcon(this.m.Overlay, this.getContainer().getActor().getTile());
		}
	}}.onRefresh;
});
