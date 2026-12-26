::Reforged.HooksMod.hook("scripts/items/item_container", function(q) {
	// Disallow equipping invalid weapons in the Old Swordmaster origin
	q.RF_canEquip <- { function RF_canEquip( _item )
	{
		if ("Assets" in ::World && !::MSU.isNull(::World.Assets) && !::MSU.isNull(::World.Assets.getOrigin()) && ::World.Assets.getOrigin().getID() == "scenario.rf_old_swordmaster")
		{
			foreach (skill in this.getActor().getSkills().m.Skills)
			{
				if (::MSU.isKindOf(skill, "rf_old_swordmaster_scenario_abstract_effect"))
				{
					return skill.isWeaponAllowed(_item);
				}
			}
		}

		return true;
	}}.RF_canEquip;

	q.equip = @(__original) { function equip( _item )
	{
		if (!this.RF_canEquip(_item))
			return false;

		return __original(_item);
	}}.equip;

	// Overwrite vanilla function completely because we use our custom checks for loot drop
	q.canDropItems = @() { function canDropItems( _killer )
	{
		return this.getActor().RF_canDropLootForPlayer(_killer);
	}}.canDropItems;
});
