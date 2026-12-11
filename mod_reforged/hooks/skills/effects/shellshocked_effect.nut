::Reforged.HooksMod.hook("scripts/skills/effects/shellshocked_effect", function(q) {
	// We make onRefresh behave like onAdded because onAdded has complex logic in it
	// e.g. status resistance and morale check.
	q.onRefresh = @(__original) { function onRefresh()
	{
		// Switcheroo removeSelf because we don't want the onAdded() logic to
		// remove the effect if it is being refreshed.
		local wasRemoved = false;

		local original_removeSelf = this.removeSelf;
		this.removeSelf = @() wasRemoved = true;

		local error = null;
		// try/catch so we can revert the switcheroo safely if onAdded throws
		try
		{
			this.onAdded();
		}
		catch(err)
		{
			error = err;
		}

		this.removeSelf = original_removeSelf;

		if (!wasRemoved)
		{
			this.spawnIcon(this.m.Overlay, this.getContainer().getActor().getTile());
		}

		if (error != null)
			throw error;
	}}.onRefresh;
});
