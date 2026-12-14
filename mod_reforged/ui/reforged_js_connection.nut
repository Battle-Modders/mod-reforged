this.reforged_js_connection <- ::inherit("scripts/mods/msu/js_connection", {
	m = {
		ID = "ReforgedJSConnection"
	}

	// For the item comparison (nested_tooltips_item_comparison.js).
	// _data: entityId (the character selected in the character screen), itemId and itemOwner of the hovered item.
	// Returns the tooltip of the item that the character has equipped in the hovered item's slot, or null.
	function RF_queryItemComparisonTooltip( _data )
	{
		local item = ::TooltipEvents.getItemByItemOwner(_data.entityId, _data.itemId, _data.itemOwner);
		if (item.getSlotType() == ::Const.ItemSlot.Bag)
			return null;

		// null for ItemSlot.None (e.g. food), for empty slots and for blocked slots (e.g. the offhand of a two-hander)
		local equippedItem = ::Tactical.getEntityByID(_data.entityId).getItems().getItemAtSlot(item.getSlotType());
		if (equippedItem == null)
			return null;

		return {
			Tooltip = equippedItem.getTooltip(),
			// Query parameters of the companion window: nested links in it use them to find the equipped item (see Companions.mergeParamsForSource)
			TooltipParams = {
				contentType = "ui-item",
				entityId = _data.entityId,
				itemId = equippedItem.getInstanceID(),
				itemOwner = "entity"
			}
		};
	}
})
