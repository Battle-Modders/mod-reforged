this.reforged_js_connection <- ::inherit("scripts/mods/msu/js_connection", {
	m = {
		ID = "ReforgedJSConnection"
	}

	// For the item comparison (rf_item_comparison.js).
	// _data: entityId (the character selected in the character screen), itemId and itemOwner of the hovered item.
	// Returns the tooltip of the item that the character has equipped in the hovered item's slot, or null.
	function queryItemComparisonTooltip( _data )
	{
		local item = ::TooltipEvents.getItemByItemOwner(_data.entityId, _data.itemId, _data.itemOwner);
		if (item == null || item.getSlotType() == ::Const.ItemSlot.Bag)
			return null;

		local entity = ::Tactical.getEntityByID(_data.entityId);
		if (entity == null)
			return null;

		// null for ItemSlot.None (e.g. food), for empty slots and for blocked slots (e.g. the offhand of a two-hander)
		local equippedItem = entity.getItems().getItemAtSlot(item.getSlotType());
		if (equippedItem == null)
			return null;

		// Query it like a nested item tooltip instead of calling getTooltip directly, so that it passes through
		// tooltip_events, where other mods adjust tooltips (e.g. Rosetta translates them)
		local tooltip = ::TooltipEvents.onQueryMSUTooltipData({
			modId = ::MSU.ID,
			elementId = format("Item+%s,itemId:%s,itemOwner:entity,entityId:%i", equippedItem.ClassName, equippedItem.getInstanceID(), _data.entityId)
		});

		return {
			Tooltip = tooltip,
			// Query parameters of the companion window: nested links in it use them to find the equipped item (see Companions.mergeParams)
			TooltipParams = {
				contentType = "ui-item",
				entityId = _data.entityId,
				itemId = equippedItem.getInstanceID(),
				itemOwner = "entity"
			}
		};
	}
})
