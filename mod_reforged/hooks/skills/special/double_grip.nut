::Reforged.HooksMod.hook("scripts/skills/special/double_grip", function(q) {
	// Is set during onUpdate so that hybrid weapons are properly dealt with in functions other than onUpdate
	// because we go through weapon types alphabetically and choose the first applicable type
	q.m.CurrWeaponType <- null;
	q.m.MeleeDamageMult_Dagger <- 1.25;

	q.create = @(__original) { function create()
	{
		__original();
		this.m.Description = "With the second hand free, this character can adopt a more versatile fighting style or get a firm double grip on his weapon to inflict additional damage."
		// Set the order to be as early as possible so that it runs before all perks and items
		// (primarily because of the fact that it applies Dazed in onTargetHit and other skills may check for the presence of dazed effect)
		this.m.Order = ::Const.SkillOrder.First;
	}}.create;

	// Allow double-gripping with southern swords with the perk_rf_en_garde perk, except with bucklers.
	// Allow double-gripping with bucklers while engaged with at most one opponent. This limit also applies with En Garde.
	q.canDoubleGrip = @(__original) { function canDoubleGrip()
	{
		local engarde = this.getContainer().getSkillByID("perk.rf_en_garde");
		if (engarde != null)
		{
			local actor = this.getContainer().getActor();
			if (!actor.isDisarmed())
			{
				local weapon = actor.getMainhandItem();
				if (weapon != null && weapon.isDoubleGrippable())
				{
					local offhand = actor.getOffhandItem();
					if (offhand != null && offhand.getID().find("buckler") == null)
					{
						if (engarde.isWeaponValid(weapon) && engarde.isOffhandItemValid(offhand))
						{
							return true;
						}
					}
				}
			}
		}

		local actor = this.getContainer().getActor();
		local weapon = actor.getMainhandItem();
		local offhand = actor.getOffhandItem();
		if (weapon != null && weapon.isDoubleGrippable() && offhand != null && offhand.getID().find("buckler") != null)
		{
			if (!actor.isPlacedOnMap() || actor.getTile().getZoneOfControlCountOtherThan(actor.getAlliedFactions()) <= 1)
				return true;
		}

		return __original();
	}}.canDoubleGrip;

	q.applyBonusOnUpdate <- { function applyBonusOnUpdate( _properties )
	{
		switch (this.m.CurrWeaponType)
		{
			case ::Const.Items.WeaponType.Axe:
				_properties.MeleeDamageMult *= 1.15;
				_properties.DamageDirectAdd += 0.15;
				_properties.HitChance[::Const.BodyPart.Head] += 20;
				break;

			case ::Const.Items.WeaponType.Cleaver:
				_properties.MeleeDamageMult *= 1.3;
				break;

			case ::Const.Items.WeaponType.Dagger:
				_properties.MeleeDamageMult *= this.m.MeleeDamageMult_Dagger;
				break;

			case ::Const.Items.WeaponType.Flail:
				_properties.Reach += 1;
				_properties.MeleeDamageMult *= 1.1;
				_properties.HitChance[::Const.BodyPart.Head] += 10;
				_properties.DamageDirectAdd += 0.2;
				break;

			case ::Const.Items.WeaponType.Hammer:
				_properties.MeleeDamageMult *= 1.25;
				break;

			case ::Const.Items.WeaponType.Mace:
				_properties.MeleeDamageMult *= 1.2;
				break;

			case ::Const.Items.WeaponType.Spear:
				_properties.Reach += 1;
				_properties.MeleeDamageMult *= 1.1;
				_properties.DamageDirectAdd += 0.1;
				break;

			case ::Const.Items.WeaponType.Sword:
				_properties.MeleeDamageMult *= 1.1;
				_properties.DamageDirectAdd += 0.2;
				break;

			case "SouthernSword":
				_properties.MeleeDamageMult *= 1.25;
				break;

			case "FencingSword":
				_properties.DamageDirectAdd += 0.25;
				break;
		}
	}}.applyBonusOnUpdate;

	q.getBonusTooltip <- { function getBonusTooltip()
	{
		local ret = [];
		switch (this.m.CurrWeaponType)
		{
			case ::Const.Items.WeaponType.Axe:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorPositive("15%") + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/direct_damage.png",
					text = ::MSU.Text.colorPositive("+15%") + " damage ignores armor"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/chance_to_hit_head.png",
					text = ::MSU.Text.colorPositive("+20%") + " chance to hit the head"
				});
				break;

			case ::Const.Items.WeaponType.Cleaver:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorPositive("30%") + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/fatigue.png",
					text = ::Reforged.Mod.Tooltips.parseString("Skills build up " + ::MSU.Text.colorPositive("25%") + " less [Fatigue|Concept.Fatigue]")
				});
				break;

			case ::Const.Items.WeaponType.Dagger:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorizeMult(this.m.MeleeDamageMult_Dagger) + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/melee_defense.png",
					text = ::Reforged.Mod.Tooltips.parseString("Gain " + ::MSU.Text.colorPositive("+10%") + " of your [Initiative|Concept.Initiative] as additional [Melee Defense|Concept.MeleeDefense] and [Ranged Defense|Concept.RangeDefense] against opponents who act after you in a [round|Concept.Round]")
				});
				break;

			case ::Const.Items.WeaponType.Flail:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/rf_reach.png",
					text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+1") + " [Reach|Concept.Reach]")
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/chance_to_hit_head.png",
					text = ::MSU.Text.colorPositive("10%") + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/chance_to_hit_head.png",
					text = ::MSU.Text.colorPositive("+10%") + " chance to hit the head"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/direct_damage.png",
					text = ::MSU.Text.colorPositive("+20%") + " damage ignores armor"
				});
				break;

			case ::Const.Items.WeaponType.Hammer:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorPositive("25%") + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/fatigue.png",
					text = ::Reforged.Mod.Tooltips.parseString("Skills build up " + ::MSU.Text.colorPositive("25%") + " less [Fatigue|Concept.Fatigue]")
				});
				break;

			case ::Const.Items.WeaponType.Mace:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorPositive("20%") + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/special.png",
					text = ::Reforged.Mod.Tooltips.parseString("Hits that deal at least " + ::MSU.Text.colorDamage(::Const.Combat.MinDamageToApplyBleeding) + " damage to [Hitpoints|Concept.Hitpoints] apply the [$ $|Skill+dazed_effect] effect")
				});
				break;

			case ::Const.Items.WeaponType.Spear:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/rf_reach.png",
					text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+1") + " [Reach|Concept.Reach]")
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorPositive("10%") + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/direct_damage.png",
					text = ::MSU.Text.colorPositive("+10%") + " damage ignores armor"
				});
				break;

			case ::Const.Items.WeaponType.Sword:
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorPositive("10%") + " more damage"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/direct_damage.png",
					text = ::MSU.Text.colorPositive("+20%") + " damage ignores armor"
				});
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/fatigue.png",
					text = ::Reforged.Mod.Tooltips.parseString("Skills build up " + ::MSU.Text.colorPositive("33%") + " less [Fatigue|Concept.Fatigue]")
				});
				break;

			case "SouthernSword":
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/regular_damage.png",
					text = ::MSU.Text.colorPositive("25%") + " more damage"
				});
				break;

			case "FencingSword":
				ret.push({
					id = 7,
					type = "text",
					icon = "ui/icons/direct_damage.png",
					text = ::MSU.Text.colorPositive("+25%") + " damage ignores armor"
				});
				break;
		}

		return ret;
	}}.getBonusTooltip;

	q.getName = @() { function getName()
	{
		switch (this.m.CurrWeaponType)
		{
			case null:
				return this.m.Name;

			case "SouthernSword":
				return format("%s (%s)", this.m.Name, "Southern Sword");

			case "FencingSword":
				return format("%s (%s)", this.m.Name, "Fencing Sword");

			default:
				return format("%s (%s)", this.m.Name, ::Const.Items.getWeaponTypeName(this.m.CurrWeaponType));
		}
	}}.getName;

	q.getTooltip = @() { function getTooltip()
	{
		local ret = this.skill.getTooltip();
		ret.extend(this.getBonusTooltip());
		local offhand = this.getContainer().getActor().getOffhandItem();
		if (offhand != null && offhand.getID().find("buckler") != null)
		{
			ret.push({
				id = 10, type = "text", icon = "ui/icons/warning.png",
				text = ::Reforged.Mod.Tooltips.parseString("Will expire when [engaged in melee|Concept.ZoneOfControl] with multiple opponents")
			});
		}
		return ret;
	}}.getTooltip;

	q.onUpdate = @() { function onUpdate( _properties )
	{
		this.m.CurrWeaponType = null;

		if (!this.canDoubleGrip())
			return;

		local weapon = this.getContainer().getActor().getMainhandItem();
		if (weapon.isWeaponType(::Const.Items.WeaponType.Axe)) 			this.m.CurrWeaponType = ::Const.Items.WeaponType.Axe;
		else if (weapon.isWeaponType(::Const.Items.WeaponType.Dagger))	this.m.CurrWeaponType = ::Const.Items.WeaponType.Dagger;
		else if (weapon.isWeaponType(::Const.Items.WeaponType.Flail))	this.m.CurrWeaponType = ::Const.Items.WeaponType.Flail;
		else if (weapon.isWeaponType(::Const.Items.WeaponType.Hammer))	this.m.CurrWeaponType = ::Const.Items.WeaponType.Hammer;
		else if (weapon.isWeaponType(::Const.Items.WeaponType.Mace))	this.m.CurrWeaponType = ::Const.Items.WeaponType.Mace;
		else if (weapon.isWeaponType(::Const.Items.WeaponType.Spear))	this.m.CurrWeaponType = ::Const.Items.WeaponType.Spear;
		else if (weapon.isWeaponType(::Const.Items.WeaponType.Sword))
		{
			if (weapon.isItemType(::Const.Items.ItemType.RF_Southern))
			{
				this.m.CurrWeaponType = "SouthernSword";
			}
			else if (weapon.isItemType(::Const.Items.ItemType.RF_Fencing))
			{
				this.m.CurrWeaponType = "FencingSword";
			}
			else
			{
				this.m.CurrWeaponType = ::Const.Items.WeaponType.Sword;
			}
		}
		else if (weapon.isWeaponType(::Const.Items.WeaponType.Cleaver)) this.m.CurrWeaponType = ::Const.Items.WeaponType.Cleaver; // Check cleaver after Sword so fencing and southern are assigned properly

		this.applyBonusOnUpdate(_properties);
	}}.onUpdate;

	q.onAfterUpdate = @(__original) { function onAfterUpdate( _properties )
	{
		__original(_properties);

		if (this.m.CurrWeaponType == ::Const.Items.WeaponType.Hammer || this.m.CurrWeaponType == ::Const.Items.WeaponType.Cleaver)
		{
			foreach (skill in this.getContainer().getActor().getMainhandItem().getSkills())
			{
				skill.m.FatigueCostMult *= 0.75;
			}
		}
		else if (this.m.CurrWeaponType == ::Const.Items.WeaponType.Sword)
		{
			foreach (skill in this.getContainer().getActor().getMainhandItem().getSkills())
			{
				skill.m.FatigueCostMult *= 0.66;
			}
		}
	}}.onAfterUpdate;

	q.onAnySkillUsed = @(__original) { function onAnySkillUsed( _skill, _targetEntity, _properties )
	{
		__original(_skill, _targetEntity, _properties);

		if (_skill.getID() == "actives.puncture" && this.m.CurrWeaponType == ::Const.Items.WeaponType.Dagger)
		{
			_properties.MeleeDamageMult /= this.m.MeleeDamageMult_Dagger;
		}
	}}.onAnySkillUsed;

	q.onBeingAttacked = @(__original) { function onBeingAttacked( _attacker, _skill, _properties )
	{
		__original(_attacker, _skill, _properties);

		if (this.m.CurrWeaponType == ::Const.Items.WeaponType.Dagger)
		{
			local actor = this.getContainer().getActor();
			// If I have already ended or started my turn this means the attacker is acting AFTER me in this round
			if (actor.m.IsTurnDone || actor.isTurnStarted())
			{
				local bonus = ::Math.floor(actor.getCurrentProperties().getInitiative() * 0.1);
				if (bonus > 0)
				{
					_properties.MeleeDefense += bonus;
					_properties.RangedDefense += bonus;
				}
			}
		}
	}}.onBeingAttacked;

	q.onTargetHit = @(__original) { function onTargetHit( _skill, _targetEntity, _bodyPart, _damageInflictedHitpoints, _damageInflictedArmor )
	{
		__original(_skill, _targetEntity, _bodyPart, _damageInflictedHitpoints, _damageInflictedArmor);

		switch (this.m.CurrWeaponType)
		{
			case ::Const.Items.WeaponType.Mace:
				if (!_targetEntity.isAlive() || _targetEntity.getCurrentProperties().IsImmuneToDaze || _damageInflictedHitpoints < ::Const.Combat.MinDamageToApplyBleeding)
					return;

				if (!this.RF_isNewSkillUseOrEntity(_targetEntity))
					return;

				_targetEntity.getSkills().add(::new("scripts/skills/effects/dazed_effect"));
				local actor = this.getContainer().getActor();
				if (!actor.isHiddenToPlayer() && _targetEntity.getTile().IsVisibleForPlayer)
				{
					::Tactical.EventLog.log(::Const.UI.getColorizedEntityName(actor) + " struck a blow that leaves " + ::Const.UI.getColorizedEntityName(_targetEntity) + " dazed");
				}
				break;
		}
	}}.onTargetHit;

	q.onGetHitFactorsAsTarget = @(__original) { function onGetHitFactorsAsTarget( _skill, _targetTile, _tooltip )
	{
		__original(_skill, _targetTile, _tooltip);

		if (this.m.CurrWeaponType == ::Const.Items.WeaponType.Dagger)
		{
			local actor = this.getContainer().getActor();
			// If I have already ended or started my turn this means the attacker is acting AFTER me in this round
			if (actor.m.IsTurnDone || actor.isTurnStarted())
			{
				local bonus = ::Math.floor(actor.getCurrentProperties().getInitiative() * 0.1);
				if (bonus != 0)
				{
					_tooltip.push({
						icon = "ui/tooltips/negative.png",
						text = ::MSU.Text.colorNegative(bonus + "%") + " " + this.getName()
					});
				}
			}
		}
	}}.onGetHitFactorsAsTarget;
});
