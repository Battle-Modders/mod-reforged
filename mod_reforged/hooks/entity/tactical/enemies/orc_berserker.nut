::Reforged.HooksMod.hook("scripts/entity/tactical/enemies/orc_berserker", function(q) {
	q.onInit = @() { function onInit()
	{
		this.actor.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.OrcBerserker);

		// if (!::Tactical.State.isScenarioMode() && ::World.getTime().Days >= ::Const.World.Scaling.Orcs.BerserkerStatIncreaseDay)
		// {
		// 	b.MeleeSkill += 5;
		// 	b.DamageTotalMult += 0.1;
		// 	b.Bravery += 5;
		// }

		// b.IsSpecializedInAxes = true;
		// b.IsSpecializedInCleavers = true;
		// b.IsSpecializedInFlails = true;
		b.IsAffectedByFreshInjuries = false;
		this.m.ActionPoints = b.ActionPoints;
		this.m.Hitpoints = b.Hitpoints;
		this.m.CurrentProperties = clone b;
		this.m.ActionPointCosts = ::Const.DefaultMovementAPCost;
		this.m.FatigueCosts = ::Const.DefaultMovementFatigueCost;
		this.m.Items.getAppearance().Body = "bust_orc_02_body";
		this.addSprite("socket").setBrush("bust_base_orcs");
		local body = this.addSprite("body");
		body.setBrush("bust_orc_02_body");
		body.varySaturation(0.1);
		body.varyColor(0.08, 0.08, 0.08);
		local tattoo_body = this.addSprite("tattoo_body");

		if (::Math.rand(1, 100) <= 50)
		{
			tattoo_body.setBrush("bust_orc_02_body_paint_0" + ::Math.rand(1, 3));
		}

		local injury_body = this.addSprite("injury_body");
		injury_body.Visible = false;
		injury_body.setBrush("bust_orc_02_body_injured");
		this.addSprite("armor");
		local head = this.addSprite("head");
		head.setBrush("bust_orc_02_head_0" + ::Math.rand(1, 3));
		head.Saturation = body.Saturation;
		head.Color = body.Color;
		local tattoo_head = this.addSprite("tattoo_head");

		if (::Math.rand(1, 100) <= 50)
		{
			tattoo_head.setBrush("bust_orc_02_head_paint_0" + ::Math.rand(1, 3));
		}

		local injury = this.addSprite("injury");
		injury.Visible = false;
		injury.setBrush("bust_orc_02_head_injured");
		this.addSprite("helmet");
		local body_rage = this.addSprite("body_rage");
		body_rage.Visible = false;
		body_rage.Alpha = 220;
		this.addDefaultStatusSprites();
		this.getSprite("status_rooted").Scale = 0.6;
		this.m.Skills.add(::new("scripts/skills/special/double_grip"));
		this.m.Skills.add(::new("scripts/skills/actives/hand_to_hand_orc"));
		this.m.Skills.add(::new("scripts/skills/actives/charge"));
		this.m.Skills.add(::new("scripts/skills/effects/berserker_rage_effect"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_battering_ram"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_berserk"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_battle_flow"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_pathfinder"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_hold_out"));

		// Reforged
		this.m.BaseProperties.Reach = ::Reforged.Reach.Default.Orc;
		this.m.Skills.add(::new("scripts/skills/racial/rf_orc_racial"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_menacing"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_vigorous_assault"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_survival_instinct"));
	}}.onInit;

	q.assignRandomEquipment = @(__original) { function assignRandomEquipment()
	{
		__original();

		// 1 in 5 chance to replace existing non-named weapon with the Reforged 2h orc mace
		if (::Math.rand(1, 100) <= 20)
		{
			local weapon = this.getMainhandItem();
			if (weapon != null && !weapon.isItemType(::Const.Items.ItemType.Named))
			{
				this.m.Items.unequip(weapon);
				this.m.Items.equip(::new("scripts/items/weapons/greenskins/rf_orc_mace_2h"));
			}
		}
	}}.assignRandomEquipment;

	q.onSpawned = @(__original) { function onSpawned()
	{
		__original();
		::Reforged.Skills.addPerkGroupOfEquippedWeapon(this, 4);
	}}.onSpawned;

	q.onSkillsUpdated = @(__original) { function onSkillsUpdated()
	{
		__original();
		local weapon = this.getMainhandItem();
		if (weapon == null) return;

		if (weapon.isWeaponType(::Const.Items.WeaponType.Axe))
		{
			this.m.Skills.removeByID("actives.rf_bearded_blade");
			this.m.Skills.removeByID("actives.rf_hook_shield");
		}
	}}.onSkillsUpdated;

	// Allow to be resurrected.
	q.generateCorpse = @(__original) { function generateCorpse( _tile, _fatalityType, _killer )
	{
		local ret = __original(_tile, _fatalityType, _killer);
		ret.IsResurrectable = _fatalityType != ::Const.FatalityType.Decapitated && _fatalityType != ::Const.FatalityType.Smashed;
		ret.Type = "scripts/entity/tactical/enemies/rf_zombie_orc_berserker";
		// Vanilla rates a fresh human corpse (8.0) 5 points higher than the zombie that it becomes (3.0),
		// because it rises with full Hitpoints. We do the same relative to the ResurrectionValue of our zombie orc.
		ret.Value = 14.5;
		ret.Hitpoints = 1.0;
		return ret;
	}}.generateCorpse;
});
