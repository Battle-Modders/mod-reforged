// Item comparison: in the character screen, shows the tooltip of the item that the selected character has equipped
// in the same slot as a companion window next to the tooltip of a stash or ground item.
// Setting "CharacterScreen_CompareEquippedItems" (Never / On Keypress / Always), keybind "CompareItemTooltips".
Reforged.ItemComparison = {
	CharacterScreenIDs : ["WorldCharacterScreen", "TacticalCharacterScreen"],
	// Bag and paperdoll items have the owner "entity" and are never compared
	ItemOwners : [CharacterScreenIdentifier.ItemOwner.Stash, CharacterScreenIdentifier.ItemOwner.Ground],
	IsKeyHeld : false,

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
			!_nestedData.itemComparison;
	},

	requestComparison : function(_nestedData)
	{
		if (!this.canCompare(_nestedData))
			return;
		var entityId = this.getSelectedEntityId(_nestedData.sourceContainer);
		if (entityId === null)
			return;

		// Set while the comparison is requested or shown. A new object per request, so that the callback notices
		// when it was turned off (and maybe on again) in the meantime.
		var comparison = { tooltipContainer : null };
		_nestedData.itemComparison = comparison;
		var params = _nestedData.tooltipParams;
		Screens.ReforgedJSConnection.queryItemComparisonTooltip(
			{ entityId : entityId, itemId : params.itemId, itemOwner : params.itemOwner },
			function(_result)
			{
				if (_nestedData.itemComparison !== comparison)
					return;
				// add returns null if the tooltip closed in the meantime
				if (_result !== undefined && _result !== null)
					comparison.tooltipContainer = MSU.NestedTooltip.Companions.add(_nestedData, _result.Tooltip, _result.TooltipParams);
				if (comparison.tooltipContainer === null)
					_nestedData.itemComparison = null;
			});
	},

	// Closes the companion window, or cancels the request if it isn't shown yet
	removeComparison : function(_nestedData)
	{
		var container = _nestedData.itemComparison.tooltipContainer;
		_nestedData.itemComparison = null;
		if (container === null)
			return;

		// Close tooltips that were opened from a link in the companion window
		var tooltipStack = MSU.NestedTooltip.TooltipStack;
		var stack = tooltipStack.getStack();
		var index = stack.indexOf(_nestedData);
		if (index + 1 < stack.length && container.find(stack[index + 1].sourceContainer).length !== 0)
			tooltipStack.popDownToLength(index + 1);

		_nestedData.companions = _nestedData.companions.filter(function(_companion) {
			return _companion.tooltipContainer !== container;
		});
		MSU.NestedTooltip.cleanTooltipContainer(container);

		// Removing a hovered window doesn't reliably trigger mouseleave, so check whether the tooltip is still hovered
		MSU.NestedTooltip.Events.setTimer("HIDE", MSU.NestedTooltip.updateStack.bind(MSU.NestedTooltip), "GRACE");
	},

	toggleComparison : function(_nestedData)
	{
		if (_nestedData.itemComparison)
			this.removeComparison(_nestedData);
		else
			this.requestComparison(_nestedData);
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

		// Holding the key repeats keydown, which would toggle the comparison on and off
		if (this.IsKeyHeld)
			return;
		this.IsKeyHeld = true;

		// The root tooltip, also while nested tooltips are open on top of it
		var stack = MSU.NestedTooltip.TooltipStack.getStack();
		if (stack.length !== 0)
			this.toggleComparison(stack[0]);
	},

	onKeyUp : function(_event)
	{
		this.IsKeyHeld = false;
	}
};

// "Always": compare when an item tooltip opens
MSU.NestedTooltip.TooltipCreatedCallbacks.push(Reforged.ItemComparison.onTooltipCreated.bind(Reforged.ItemComparison));
// "On Keypress": toggle the comparison when the keybind is pressed while an item tooltip is open
$(document).on("keydown.reforged-item-comparison", Reforged.ItemComparison.onKeyDown.bind(Reforged.ItemComparison));
$(document).on("keyup.reforged-item-comparison", Reforged.ItemComparison.onKeyUp.bind(Reforged.ItemComparison));
