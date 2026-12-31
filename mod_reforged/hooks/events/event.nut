::Reforged.HooksMod.hook("scripts/events/event", function(q) {
	// Returns a TooltipID used to bind the tooltip of the character/banner being displayed
	// on the screen. Similar to the usage of the vanilla `getUICharacterImage` function.
	q.RF_getUICharacterTooltipID <- { function RF_getUICharacterTooltipID( _index = 0 )
	{
		local image = this.getUICharacterImage(_index);
		if (image == null)
			return null;

		local imagePath = image.Image;

		if ("Characters" in this.m.ActiveScreen && this.m.ActiveScreen.Characters.len() > _index)
		{
			// Vanilla stores references to actors in the `m` table of the event. So we have to iterate
			// over that and use the imagePath to detect if this is the actor we are looking for.
			foreach (k, v in this.m)
			{
				// We cannot compare getImagePath to the imagePath stored here because
				// somehow that can have a different value (see actor.getImagePath where it adds
				// m.ContentID to it which can be different). So, we instead check if the
				// actor's ID is present in the imagePath between two commas.
				if (::MSU.isKindOf(v, "actor") && imagePath.find("," + v.getID() + ",") != null)
				{
					return "EventActor+" + v.getID();
				}
			}
		}

		if ("Banner" in this.m.ActiveScreen && imagePath == this.m.ActiveScreen.Banner)
		{
			foreach (f in ::World.FactionManager.getFactions())
			{
				// Only these factions have a banner of their own. In vanilla noble houses never get banner 1, because it is the
				// default of all factions without their own, e.g. the hidden "Enemy". Reforged allows it for noble houses
				// (see createNobleHouses in the hook on faction_manager), so without this check we could find the wrong faction.
				if (f == null || (f.getType() != ::Const.FactionType.NobleHouse && f.getType() != ::Const.FactionType.OrientalCityState))
					continue;

				if (imagePath == f.getUIBanner() || imagePath == f.getUIBannerSmall())
				{
					return "Faction+" + f.getID();
				}
			}
		}
	}}.RF_getUICharacterTooltipID;

	q.setScreen = @(__original) { function setScreen( _screen )
	{
		::Reforged.NestedTooltips.setApplyNestingForEvents(true);
		__original(_screen);
		::Reforged.NestedTooltips.setApplyNestingForEvents(false);
	}}.setScreen;

	q.buildText = @(__original) { function buildText( _text )
	{
		::Reforged.NestedTooltips.setApplyNestingForEvents(true);
		local ret = __original(_text);
		::Reforged.NestedTooltips.setApplyNestingForEvents(false);
		return ret;
	}}.buildText;
});

::Reforged.HooksMod.hookTree("scripts/events/event", function(q) {
	q.onPrepareVariables = @(__original) { function onPrepareVariables( _vars )
	{
		::Reforged.NestedTooltips.setApplyNestingForEvents(true);
		__original(_vars);
		::Reforged.NestedTooltips.setApplyNestingForEvents(false);
	}}.onPrepareVariables;
});
