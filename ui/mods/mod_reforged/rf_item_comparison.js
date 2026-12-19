// Item comparison: in the character screen, shows the tooltip of the item that the selected character has equipped
// in the same slot as a companion window next to the tooltip of a stash or ground item.
// Setting "CharacterScreen_CompareEquippedItems" (Never / On Keypress / Always), keybind "CompareItemTooltips" (default alt).
Reforged.ItemComparison = {
	CharacterScreenIDs : ["WorldCharacterScreen", "TacticalCharacterScreen"],
	// Bag and paperdoll items have the owner "entity" and are never compared
	ItemOwners : ["character-screen-inventory-list-module.stash", "character-screen-inventory-list-module.ground"],

	getMode : function()
	{
		return MSU.getSettingValue(Reforged.ID, "CharacterScreen_CompareEquippedItems");
	},

	// The ID of the character selected in the character screen that contains _sourceContainer, or null.
	// Stash items are bound with entityId null, so it can't come from the tooltip parameters.
	getSelectedEntityId : function(_sourceContainer)
	{
		for (var i = 0; i < this.CharacterScreenIDs.length; ++i)
		{
			var screen = Screens[this.CharacterScreenIDs[i]];
			if (screen === undefined || screen === null || screen.mContainer === null || screen.mContainer.find(_sourceContainer).length === 0)
				continue;
			var brother = screen.mDataSource.getSelectedBrother();
			if (brother === null || !(CharacterScreenIdentifier.Entity.Id in brother))
				return null;
			return brother[CharacterScreenIdentifier.Entity.Id];
		}
		return null;
	},

	canCompare : function(_nestedData)
	{
		var params = _nestedData.tooltipParams;
		return params.contentType === "ui-item" &&
			this.ItemOwners.indexOf(params.itemOwner) !== -1 &&
			!_nestedData.itemComparisonRequested;
	},

	requestComparison : function(_nestedData)
	{
		if (!this.canCompare(_nestedData))
			return;
		var entityId = this.getSelectedEntityId(_nestedData.sourceContainer);
		if (entityId === null)
			return;

		// Once per tooltip, also when nothing is equipped in that slot (equipping reloads the tooltip anyway)
		_nestedData.itemComparisonRequested = true;
		var params = _nestedData.tooltipParams;
		Screens.ReforgedJSConnection.queryItemComparisonTooltip(
			{ entityId : entityId, itemId : params.itemId, itemOwner : params.itemOwner },
			function(_result)
			{
				if (_result === undefined || _result === null)
					return;
				// Does nothing if the tooltip closed in the meantime
				MSU.NestedTooltip.Companions.add(_nestedData, _result.Tooltip, _result.TooltipParams);
			});
	},

	onTooltipCreated : function(_nestedData)
	{
		// Only the root of a chain, not item tooltips nested in other tooltips
		if (MSU.NestedTooltip.TooltipStack.size() === 1 && this.getMode() === "Always")
			this.requestComparison(_nestedData);
	},

	onKeyDown : function(_event)
	{
		if (this.getMode() !== "On Keypress")
			return;
		if (!MSU.Keybinds.isKeybindPressed(Reforged.ID, "CompareItemTooltips", _event))
			return;

		// The root tooltip, also while nested tooltips are open on top of it
		var stack = MSU.NestedTooltip.TooltipStack.getStack();
		if (stack.length !== 0)
			this.requestComparison(stack[0]);
	}
};

// "Always": compare when an item tooltip opens
MSU.NestedTooltip.TooltipCreatedCallbacks.push(Reforged.ItemComparison.onTooltipCreated.bind(Reforged.ItemComparison));
// "On Keypress": compare when the keybind is pressed while an item tooltip is open
$(document).on("keydown.reforged-item-comparison", Reforged.ItemComparison.onKeyDown.bind(Reforged.ItemComparison));
