this.rf_zombie_orc_warlord <- ::inherit("scripts/entity/tactical/enemies/rf_zombie_orc", {
	m = {},
	function create()
	{
		this.m.Type = ::Const.EntityType.RF_ZombieOrcWarlord;
		this.m.XP = ::Const.Tactical.Actor.RF_ZombieOrcWarlord.XP;
		this.rf_zombie_orc.create();

		this.m.BloodSplatterOffset = this.createVec(0, 0);
		this.m.DecapitateSplatterOffset = this.createVec(20, -20);

		this.m.SoundPitch *= 0.8;

		this.m.ResurrectWithScript = "scripts/entity/tactical/enemies/rf_zombie_orc_warlord";
		this.m.ResurrectionValue = 13.5;
		this.m.ResurrectionChance = 90,
		this.m.IsResurrectingOnFatality = true;
	}

	function getZombifyBrushNameHead()
	{
		return "rf_zombify_orc_warlord_" + (this.m.InjuryType < 10 ? "0" : "") + this.m.InjuryType;
	}

	function getZombifyBrushNameBody()
	{
		return "rf_zombify_orc_young_body_" + (this.m.InjuryType < 10 ? "0" : "") + 1;//this.m.InjuryType;
	}

	function setOrcSpecificSprites()
	{
		local body = this.getSprite("body");
		body.setBrush("bust_orc_04_body");

		local head = this.getSprite("head");
		head.setBrush("bust_orc_04_head_01");

		this.setSpriteOffset("arms_icon", this.createVec(-8, 0));
		this.setSpriteOffset("shield_icon", this.createVec(-5, 0));
		this.setSpriteOffset("stunned", this.createVec(0, 10));
		this.getSprite("status_rooted").Scale = 0.65;
		this.setSpriteOffset("status_rooted", this.createVec(0, 16));
		this.setSpriteOffset("status_stunned", this.createVec(-5, 30));
		this.setSpriteOffset("arrow", this.createVec(-5, 30));

		this.setSpriteOffset("status_rage", this.createVec(-5, 10));
	}

	function onInit()
	{
		this.rf_zombie_orc.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.RF_ZombieOrcWarlord);
		b.Reach = ::Reforged.Reach.Default.Orc + 1;
		this.m.ActionPoints = b.ActionPoints;
		this.m.Hitpoints = b.Hitpoints;
		this.m.CurrentProperties = clone b;
		this.m.Skills.add(::new("scripts/skills/perks/perk_battering_ram"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_fearsome"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_hold_out"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_stalwart"));
	}

	function onDamageReceived( _attacker, _skill, _hitInfo )
	{
		if (this.m.IsHeadless)
		{
			_hitInfo.BodyPart = ::Const.BodyPart.Body;
			_hitInfo.BodyDamageMult = 1.0;
		}

		return this.rf_zombie_orc.onDamageReceived(_attacker, _skill, _hitInfo);
	}

	// Same as vanilla zombie_knight. The other zombie orcs don't need this because they can't rise after a decapitation.
	function onResurrected( _info )
	{
		this.rf_zombie_orc.onResurrected(_info);

		if (!_info.IsHeadAttached)
		{
			this.m.IsHeadless = true;
			this.m.Name = "Headless " + ::Const.Strings.EntityName[this.m.Type];
			this.m.Items.unequip(this.m.Items.getItemAtSlot(::Const.ItemSlot.Head));
			this.m.Sound[::Const.Sound.ActorEvent.DamageReceived] = [];
			this.m.Sound[::Const.Sound.ActorEvent.Death] = [];
			this.m.Sound[::Const.Sound.ActorEvent.Resurrect] = [];
			this.m.Sound[::Const.Sound.ActorEvent.Idle] = [];
			this.getSprite("head").setBrush("zombify_no_head");
			this.getSprite("head").Saturation = 1.0;
			this.getSprite("head").Color = ::createColor("#ffffff");
			this.getSprite("injury").Visible = false;
			this.getSprite("status_rage").resetBrush();
			this.getSprite("tattoo_head").resetBrush();
			this.getSprite("helmet").Visible = false;
			this.getSprite("helmet_damage").Visible = false;
			this.getSprite("body_blood").Visible = false;
			this.getSprite("dirt").Visible = false;
		}
	}

	function assignRandomEquipment()
	{
		this.assignRandomEquipmentFromScript("scripts/entity/tactical/enemies/orc_warlord");

		foreach (item in this.m.Items.getAllItems())
		{
			switch (item.getCurrentSlotType())
			{
				// Chance to have damaged armor and helmet
				case ::Const.ItemSlot.Body:
				case ::Const.ItemSlot.Head:
					if (::Math.rand(1, 100) <= 50)
					{
						item.setCondition(item.getConditionMax() * 0.5 - 1);
					}
					break;
			}
		}
	}

	function onSpawned()
	{
		::Reforged.Skills.addPerkGroupOfEquippedWeapon(this);
		local mainhandItem = this.getMainhandItem();
		if (mainhandItem != null)
		{
			if (mainhandItem.isWeaponType(::Const.Items.WeaponType.Axe))
			{
				this.m.Skills.removeByID("actives.rf_bearded_blade");
				this.m.Skills.removeByID("actives.rf_hook_shield");
			}
		}
	}
});
