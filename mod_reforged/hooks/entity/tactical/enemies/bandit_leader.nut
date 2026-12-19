::Reforged.HooksMod.hook("scripts/entity/tactical/enemies/bandit_leader", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.m.AIAgent = ::new("scripts/ai/tactical/agents/rf_bandit_leader_agent");
		this.m.AIAgent.setActor(this);
	}}.create;

	q.onInit = @() { function onInit()
	{
		this.human.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.BanditLeader);
		this.m.ActionPoints = b.ActionPoints;
		this.m.Hitpoints = b.Hitpoints;
		this.m.CurrentProperties = clone b;
		this.setAppearance();
		this.getSprite("socket").setBrush("bust_base_bandits");
		local dirt = this.getSprite("dirt");
		dirt.Visible = true;
		dirt.Alpha = ::Math.rand(150, 255);
		this.getSprite("armor").Saturation = 0.85;
		this.getSprite("helmet").Saturation = 0.85;
		this.getSprite("helmet_damage").Saturation = 0.85;
		this.getSprite("shield_icon").Saturation = 0.85;
		this.getSprite("shield_icon").setBrightness(0.85);

		this.m.Skills.add(::new("scripts/skills/perks/perk_battle_forged"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_bully"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_captain"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_rotation"));
		// this.m.Skills.add(::new("scripts/skills/perks/perk_recover"));	// Now granted to all humans by default

		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_onslaught"));
		this.m.Skills.add(::Reforged.new("scripts/skills/perks/perk_inspiring_presence", function(o) {
			o.m.IsForceEnabled = true;
		}));
		this.m.Skills.add(::new("scripts/skills/perks/perk_rally_the_troops"));
		local rtt = this.m.Skills.getSkillByID("actives.rally_the_troops");
		if (rtt != null)
		{
			rtt.setBaseValue("ActionPointCost", 1);
			rtt.m.Cooldown = 3;
		}
	}}.onInit;

	q.assignRandomEquipment = @() { function assignRandomEquipment()
	{
		// Get shield if 1h named weapon otherwise roll chance for it
		if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Offhand) && ::Math.rand(1, 100) <= 50)
		{
			local shield = ::MSU.Class.WeightedContainer([
				[1.0, "scripts/items/shields/heater_shield"],
				[1.0, "scripts/items/shields/kite_shield"]
			]).roll();

			this.m.Items.equip(::new(shield));
		}

		if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Mainhand))
		{
			// If no shield then forced to be 2-handed weapon
			if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Offhand))
			{
				local weapon = ::MSU.Class.WeightedContainer([
					[1, "scripts/items/weapons/greataxe"],
					[1, "scripts/items/weapons/greatsword"],
					[1, "scripts/items/weapons/rf_greatsword"],
					[1, "scripts/items/weapons/longsword"],
					[1, "scripts/items/weapons/rf_kriegsmesser"],
					[1, "scripts/items/weapons/rf_swordstaff"],
					[1, "scripts/items/weapons/poleaxe"],
					[1, "scripts/items/weapons/exesword"]
				]).roll();

				this.m.Items.equip(::new(weapon));
			}
			else
			{
				local weapon = ::MSU.Class.WeightedContainer([
					[1, "scripts/items/weapons/fighting_axe"],
					[1, "scripts/items/weapons/fighting_spear"],
					[1, "scripts/items/weapons/military_cleaver"],
					[1, "scripts/items/weapons/noble_sword"],
					[1, "scripts/items/weapons/warhammer"],
					[1, "scripts/items/weapons/winged_mace"]
				]).roll();

				this.m.Items.equip(::new(weapon));
			}
		}

		// Improved non-named armor and helmet for champions
		if (this.m.IsMiniboss)
		{
			if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Body))
			{
				this.m.Items.equip(::new(::MSU.Class.WeightedContainer([
					[1, "scripts/items/armor/rf_breastplate"],
					[1, "scripts/items/armor/rf_brigandine_armor"],
					[1, "scripts/items/armor/sellsword_armor"]
				]).roll()));
			}

			if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Head))
			{
				this.m.Items.equip(::new(::MSU.Class.WeightedContainer([
					[1, "scripts/items/helmets/barbute_helmet"],
					[1, "scripts/items/helmets/rf_half_closed_sallet"],
					[1, "scripts/items/helmets/rf_conical_billed_helmet"],
					[1, "scripts/items/helmets/rf_sallet_helmet_with_mail"],
					[1, "scripts/items/helmets/rf_padded_conical_billed_helmet"]
				]).roll()));
			}
		}
		else
		{
			if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Body))
			{
				local armor = ::Reforged.ItemTable.BanditArmorLeader.roll({
					Apply = function ( _script, _weight )
					{
						local conditionMax = ::ItemTables.ItemInfoByScript[_script].ConditionMax;
						if (conditionMax < 210 || conditionMax > 240) return 0.0;
						return _weight;
					}
				})
				if (armor != null) this.m.Items.equip(::new(armor))
			}

			if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Head))
			{
				local helmet = ::Reforged.ItemTable.BanditHelmetLeader.roll({
					Apply = function ( _script, _weight )
					{
						local conditionMax = ::ItemTables.ItemInfoByScript[_script].ConditionMax;
						if (conditionMax < 180 || conditionMax > 230) return 0.0;
						return _weight;
					}
				})
				if (helmet != null) this.m.Items.equip(::new(helmet));
			}
		}

		local bodyItem = this.getBodyItem();
		if (bodyItem != null && !bodyItem.isItemType(::Const.Items.ItemType.Named) && ::Math.rand(1, 100) <= ::Reforged.Config.ArmorAttachmentChance.Tier2)
		{
			local armorAttachment = ::Reforged.ItemTable.ArmorAttachmentNorthern.roll({
				Apply = function ( _script, _weight )
				{
					local conditionModifier = ::ItemTables.ItemInfoByScript[_script].ConditionModifier;
					if (conditionModifier < 30) return 0.0;
					return _weight;
				}
			});

			if (armorAttachment != null)
				bodyItem.setUpgrade(::new(armorAttachment));
		}
	}}.assignRandomEquipment;

	q.makeMiniboss = @() { function makeMiniboss()
	{
		if (!this.actor.makeMiniboss())
		{
			return false;
		}

		this.getSprite("miniboss").setBrush("bust_miniboss");

		local r = ::Math.rand(1, 100);
		if (r <= 25)
		{
			local weapon = ::Reforged.ItemTable.NamedNorthernWeaponMelee.roll({
				Exclude = [
					"scripts/items/weapons/named/named_poleaxe",
					"scripts/items/weapons/named/named_spetum",
					"scripts/items/weapons/named/named_two_handed_flail",
					"scripts/items/weapons/named/named_two_handed_hammer",
					"scripts/items/weapons/named/named_two_handed_mace"
				]
			});
			if (weapon != null) this.m.Items.equip(::new(weapon));
		}
		else if (r <= 45)
		{
			local shields = clone ::Const.Items.NamedShields;
			shields.extend([
				"shields/named/named_bandit_kite_shield",
				"shields/named/named_bandit_heater_shield"
			]);
			this.m.Items.equip(::new("scripts/items/" + shields[::Math.rand(0, shields.len() - 1)]));
		}
		else if (r <= 75)
		{
			local armor = ::Reforged.ItemTable.NamedArmorNorthern.roll({
				Apply = function ( _script, _weight )
				{
					local conditionMax = ::ItemTables.ItemInfoByScript[_script].ConditionMax;
					if (conditionMax < 210 || conditionMax > 260) return 0.0;
					return _weight;
				}
			})
			if (armor != null) this.m.Items.equip(::new(armor));
		}
		else
		{
			local helmet = ::Reforged.ItemTable.NamedHelmetNorthern.roll({
				Apply = function ( _script, _weight )
				{
					local conditionMax = ::ItemTables.ItemInfoByScript[_script].ConditionMax;
					if (conditionMax < 210 || conditionMax > 265) return 0.0;
					return _weight;
				}
			})
			if (helmet != null) this.m.Items.equip(::new(helmet));
		}

		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_battle_fervor"));
		return true;
	}}.makeMiniboss;

	q.onSpawned = @() { function onSpawned()
	{
		local mainhandItem = this.getMainhandItem();
		if (mainhandItem != null)
		{
			if (mainhandItem.isWeaponType(::Const.Items.WeaponType.Sword))
			{
				if (mainhandItem.isWeaponType(::Const.Items.WeaponType.Cleaver)) // Sword/Cleaver hybrid
				{
					this.m.Skills.add(::new("scripts/skills/perks/perk_crippling_strikes"));
					this.m.Skills.add(::new("scripts/skills/perks/perk_mastery_cleaver"));
					this.m.Skills.add(::new("scripts/skills/perks/perk_mastery_sword"));
					this.m.Skills.add(::new("scripts/skills/perks/perk_rf_en_garde"));
				}
				else if (mainhandItem.isWeaponType(::Const.Items.WeaponType.Spear)) // Sword/Spear hybrid
				{
					this.m.Skills.add(::new("scripts/skills/perks/perk_mastery_spear"));
					this.m.Skills.add(::new("scripts/skills/perks/perk_rf_king_of_all_weapons"));
					this.m.Skills.add(::new("scripts/skills/perks/perk_rf_tempo"));
					this.m.Skills.add(::new("scripts/skills/perks/perk_rf_en_garde"));
				}
				else
				{
					::Reforged.Skills.addPerkGroupOfEquippedWeapon(this);
				}
			}
			else
			{
				::Reforged.Skills.addPerkGroupOfEquippedWeapon(this);
			}

			if (::Reforged.Items.isDuelistValid(mainhandItem))
			{
				this.m.Skills.add(::new("scripts/skills/perks/perk_duelist"));
			}
			else
			{
				this.m.Skills.add(::new("scripts/skills/perks/perk_rf_formidable_approach"));
			}
		}

		local offhandItem = this.getOffhandItem();
		if (offhandItem != null && offhandItem.isItemType(::Const.Items.ItemType.Shield))
		{
			this.m.Skills.add(::new("scripts/skills/perks/perk_shield_expert"));
		}
	}}.onSpawned;
});
