::Reforged.HooksMod.hook("scripts/ui/screens/character/character_screen", function(q) {
	// Check RF_canEquip before vanilla removes the target item from the stash and tries to equip it without checking the result.
	q.helper_dropItemIntoStash = @(__original) { function helper_dropItemIntoStash( _data )
	{
		if (_data.sourceItem.getCurrentSlotType() != ::Const.ItemSlot.Bag && _data.targetItemIdx != null && _data.targetItem != null && !_data.inventory.RF_canEquip(_data.targetItem))
		{
			return this.helper_convertErrorToUIData(::Const.CharacterScreen.ErrorCode.FailedToEquipStashItem);
		}

		return __original(_data);
	}}.helper_dropItemIntoStash;

	// Check RF_canEquip before vanilla picks up the ground item and drops it again on failure (which re-rolls isDroppedAsLoot).
	q.tactical_onEquipGroundItem = @(__original) { function tactical_onEquipGroundItem( _data )
	{
		local data = this.helper_queryGroundItemData(_data);
		if (!("error" in data) && !data.inventory.RF_canEquip(data.sourceItem))
		{
			return this.helper_convertErrorToUIData(::Const.CharacterScreen.ErrorCode.FailedToEquipGroundItem);
		}

		return __original(_data);
	}}.tactical_onEquipGroundItem;
});
