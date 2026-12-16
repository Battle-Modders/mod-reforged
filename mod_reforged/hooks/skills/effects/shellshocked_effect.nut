::Reforged.HooksMod.hook("scripts/skills/effects/shellshocked_effect", function(q) {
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
