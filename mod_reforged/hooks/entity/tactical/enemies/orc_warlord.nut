::Reforged.HooksMod.hook("scripts/entity/tactical/enemies/orc_warlord", function(q) {
	q.onInit = @() { function onInit()
	{
		this.actor.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.OrcWarlord);

		// if (!::Tactical.State.isScenarioMode() && ::World.getTime().Days >= ::Const.World.Scaling.Orcs.WarlordStatIncreaseDay)
		// {
		// 	b.MeleeSkill += 5;
		// 	b.DamageTotalMult += 0.1;
		// }

		// b.IsSpecializedInAxes = true;
		// b.IsSpecializedInCleavers = true;
		this.m.ActionPoints = b.ActionPoints;
		this.m.Hitpoints = b.Hitpoints;
		this.m.CurrentProperties = clone b;
		this.m.ActionPointCosts = ::Const.DefaultMovementAPCost;
		this.m.FatigueCosts = ::Const.DefaultMovementFatigueCost;
		this.m.Items.getAppearance().Body = "bust_orc_04_body";
		this.addSprite("socket").setBrush("bust_base_orcs");
		local body = this.addSprite("body");
		body.setBrush("bust_orc_04_body");
		body.varyColor(0.1, 0.1, 0.1);
		local injury_body = this.addSprite("injury_body");
		injury_body.Visible = false;
		injury_body.setBrush("bust_orc_04_body_injured");
		this.addSprite("armor");
		local head = this.addSprite("head");
		head.setBrush("bust_orc_04_head_01");
		head.Saturation = body.Saturation;
		head.Color = body.Color;
		local injury = this.addSprite("injury");
		injury.Visible = false;
		injury.setBrush("bust_orc_04_head_injured");
		this.addSprite("helmet");
		local body_blood = this.addSprite("body_blood");
		body_blood.setBrush("bust_orc_04_body_bloodied");
		body_blood.Visible = false;
		this.addDefaultStatusSprites();
		this.setSpriteOffset("arms_icon", this.createVec(-8, 0));
		this.setSpriteOffset("shield_icon", this.createVec(-5, 0));
		this.setSpriteOffset("stunned", this.createVec(0, 10));
		this.getSprite("status_rooted").Scale = 0.65;
		this.setSpriteOffset("status_rooted", this.createVec(0, 16));
		this.setSpriteOffset("status_stunned", this.createVec(-5, 30));
		this.setSpriteOffset("arrow", this.createVec(-5, 30));
		this.m.Skills.add(::new("scripts/skills/special/double_grip"));
		this.m.Skills.add(::new("scripts/skills/actives/hand_to_hand_orc"));
		this.m.Skills.add(::new("scripts/skills/actives/warcry"));
		this.m.Skills.add(::new("scripts/skills/actives/line_breaker"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_captain"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_battering_ram"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_hold_out"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_stalwart"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_shield_bash"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_fearsome"));
		this.m.Skills.add(::new("scripts/skills/effects/captain_effect"));

		// Reforged
		this.m.BaseProperties.Reach = ::Reforged.Reach.Default.Orc + 1;
		this.m.Skills.add(::new("scripts/skills/racial/rf_orc_racial"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_menacing"));
	}}.onInit;

	q.assignRandomEquipment = @() { function assignRandomEquipment()
	{
		if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Mainhand))
		{
			local weapon;
			if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Offhand))
			{
				weapon = ::MSU.Class.WeightedContainer([
					[3, "scripts/items/weapons/greenskins/orc_axe_2h"],
					[1, "scripts/items/weapons/greenskins/rf_orc_mace_2h"]
				]).roll();
			}
			else
			{
				weapon = ::MSU.Class.WeightedContainer([
					[1, "scripts/items/weapons/greenskins/orc_axe"],
					[1, "scripts/items/weapons/greenskins/orc_cleaver"]
				]).roll();
			}

			this.m.Items.equip(::new(weapon));
		}

		if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Body))
		{
			this.m.Items.equip(::new("scripts/items/armor/greenskins/orc_warlord_armor"));
		}

		if (this.m.Items.hasEmptySlot(::Const.ItemSlot.Head))
		{
			this.m.Items.equip(::new("scripts/items/helmets/greenskins/orc_warlord_helmet"));
		}
	}}.assignRandomEquipment;

	q.onSpawned = @(__original) { function onSpawned()
	{
		__original();
		::Reforged.Skills.addPerkGroupOfEquippedWeapon(this);
	}}.onSpawned;

	q.makeMiniboss = @(__original) { function makeMiniboss()
	{
		local ret = __original();
		if (ret)
		{
			this.m.Skills.add(::new("scripts/skills/perks/perk_rf_unstoppable"));
		}

		return ret;
	}}.makeMiniboss;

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
		ret.Type = "scripts/entity/tactical/enemies/rf_zombie_orc_warlord";
		// Vanilla rates a fresh human corpse (8.0) 5 points higher than the zombie that it becomes (3.0),
		// because it rises with full Hitpoints. We do the same relative to the ResurrectionValue of our zombie orc.
		ret.Value = 18.5;
		ret.Hitpoints = 1.0;
		return ret;
	}}.generateCorpse;
});
