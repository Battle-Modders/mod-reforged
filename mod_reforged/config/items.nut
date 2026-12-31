::Reforged.Items <- {
	AnatomistPotions = {
		// Key: EntityType
		// Value: Table { AcquiredFlagName, DiscoveredFlagName, ShouldDropFlagName, ItemScript, EffectScript, ResearchNotesScript }
		Infos = {
			[::Const.EntityType.RF_Banshee] = {
				AcquiredFlagName = "RF_isBansheePotionAcquired",
				DiscoveredFlagName = "RF_isBansheePotionDiscovered",
				ShouldDropFlagName = "RF_shouldDropBansheePotion",
				ItemScript = "scripts/items/misc/anatomist/rf_banshee_potion_item",
				EffectScript = "scripts/skills/effects/rf_banshee_potion_effect",
				ResearchNotesScript = "scripts/items/misc/anatomist/research_notes_undead_item"
			}
		},

		function getInfo( _obj )
		{
			if (typeof _obj == "integer") // EntityType
			{
				return this.Infos[_obj];
			}
			else if (::MSU.isKindOf(_obj, "rf_anatomist_potion_effect"))
			{
				local path = ::IO.scriptFilenameByHash(_obj.ClassNameHash);
				foreach (info in this.Infos)
				{
					if (info.EffectScript == path)
						return info;
				}
			}

			throw ::MSU.Exception.KeyNotFound(_obj);
		}
	}

	function isDuelistValid( _weapon )
	{
		if (!_weapon.isItemType(::Const.Items.ItemType.MeleeWeapon))
			return false;

		// An unequipped weapon has no skills, so we equip a copy of it on the dummy player.
		local weapon = _weapon;
		if (!_weapon.isEquipped())
		{
			weapon = ::new(::IO.scriptFilenameByHash(_weapon.ClassNameHash));
			::MSU.getDummyPlayer().getItems().equip(weapon);
		}

		// Don't check skill.isUsable() because it reads CurrentProperties, which are outdated during onUpdate.
		local ret = false;
		foreach (skill in weapon.getSkills())
		{
			if (!skill.isIgnoredAsAOO() && !skill.isHidden() && skill.getBaseValue("ActionPointCost") <= 4 && skill.isDuelistValid())
			{
				ret = true;
				break;
			}
		}

		if (!_weapon.isEquipped())
			::MSU.getDummyPlayer().getItems().unequip(weapon);

		return ret;
	}

	// This function is used to get the skills of an item that one gets from equipping the item.
	function getSkills( _item )
	{
		local data = ::MSU.Class.SerializationData();
		_item.onSerialize(data.getSerializationEmulator());

		local cloneItem = ::new(::IO.scriptFilenameByHash(_item.ClassNameHash));
		cloneItem.onDeserialize(data.getDeserializationEmulator());

		local container = ::MSU.getDummyPlayer().getItems();
		local existingItem = container.getItemAtSlot(cloneItem.getSlotType());
		if (existingItem != null)
		{
			container.unequip(existingItem);
		}

		container.equip(cloneItem);
		local ret = cloneItem.getSkills();
		container.unequip(cloneItem);

		if (existingItem != null)
		{
			container.equip(existingItem);
		}

		// Set the item of the skills to the original _item
		// because cloneItem will become null at the end of this function
		// and skill.m.Item is kept as a WeakTableRef.
		foreach (s in ret)
		{
			s.setItem(_item);
		}

		return ret;
	}

	// Variants of items in the colors of the noble houses with the banners 1 to 10, taken from `colorMatchEquipment` of
	// the vanilla Knight. `null` means that no variant fits the house. Vanilla never gives such an item to its Knights.
	HouseVariants = {
		["armor.body.green_coat_of_plates"] = [126, 126, 125, 124, 43, 126, 43, 126, 124, 43],
		["armor.body.heraldic_mail"] = [121, 121, 119, 121, 120, 36, 120, 119, 36, 120],
		["armor.head.full_helm"] = [150, 150, 151, 183, 149, 148, 4, 151, 183, 149],
		["armor.head.heraldic_mail"] = [264, 264, 265, 263, 266, 53, 262, 265, 263, 262],
		["armor.head.sallet_green"] = [260, 260, 258, 257, 259, 261, 261, 258, 257, 49],
		["armor_upgrade.heraldic_plates"] = [null, null, 17, 16, null, 14, 18, null, 16, 18]
	},

	function getHouseVariant( _itemID, _banner )
	{
		if (!(_itemID in this.HouseVariants) || _banner < 1 || _banner > this.HouseVariants[_itemID].len())
			return null;

		return this.HouseVariants[_itemID][_banner - 1];
	}

	// Returns an array for the `Exclude` option of ::Reforged.ItemTable.ArmorAttachmentNorthern.roll, or null.
	function getExcludedArmorAttachmentsForHouse( _banner )
	{
		if (this.getHouseVariant("armor_upgrade.heraldic_plates", _banner) != null)
			return null;

		return ["scripts/items/armor_upgrades/heraldic_plates_upgrade"];
	}

	// Vanilla's `colorMatchEquipment` only exists in the Knight, rolls the surcoat again and
	// requires both a body armor and a helmet, so we can't use it for all noble units.
	function matchHouseColors( _entity, _banner )
	{
		local armor = _entity.getBodyItem();
		if (armor != null)
		{
			local variant = this.getHouseVariant(armor.getID(), _banner);
			if (variant != null)
				armor.setVariant(variant);

			local upgrade = armor.getUpgrade();
			if (upgrade != null)
			{
				variant = this.getHouseVariant(upgrade.getID(), _banner);
				if (variant != null)
					upgrade.setVariant(variant);
			}

			armor.updateAppearance();
		}

		local helmet = _entity.getHeadItem();
		if (helmet != null)
		{
			local variant = this.getHouseVariant(helmet.getID(), _banner);
			if (variant != null)
			{
				helmet.setVariant(variant);

				// As in vanilla, some Full Helms are not painted.
				if (helmet.getID() == "armor.head.full_helm" && ::Math.rand(1, 100) >= 70)
					helmet.setPlainVariant();

				helmet.updateAppearance();
			}
		}
	}
};

// Automatic hooks on all the research notes items to add tooltips to them
// based on the info in ::Reforged.Items.AnatomistPotions.Infos.
local notesToEntityTypesMap = {};
foreach (entityType, info in ::Reforged.Items.AnatomistPotions.Infos)
{
	if (!(info.ResearchNotesScript in notesToEntityTypesMap))
	{
		notesToEntityTypesMap[info.ResearchNotesScript] <- [];
	}

	notesToEntityTypesMap[info.ResearchNotesScript].push(entityType);
}

foreach (notesScript, _ in notesToEntityTypesMap)
{
	::Reforged.HooksMod.hook(notesScript, function(q) {
		q.getTooltip = @(__original) { function getTooltip()
		{
			local ret = __original();
			foreach (entityType in notesToEntityTypesMap[::IO.scriptFilenameByHash(this.ClassNameHash)])
			{
				local info = ::Reforged.Items.AnatomistPotions.getInfo(entityType);
				if (::World.Statistics.getFlags().get(info.DiscoveredFlagName))
				{
					ret.push({
						id = 15,
						type = "text",
						icon = "ui/icons/special.png",
						text = "" + ::Const.Strings.EntityName[entityType] + ": " + ::Reforged.Mod.Tooltips.parseString(::Reforged.NestedTooltips.getNestedItemName(::new(info.ItemScript)))
					});
				}
				else
				{
					ret.push({
						id = 15,
						type = "text",
						icon = "ui/icons/special.png",
						text = "" + ::Const.Strings.EntityName[entityType] + ": ???"
					});
				}
			}
			return ret;
		}}.getTooltip;
	});
}
