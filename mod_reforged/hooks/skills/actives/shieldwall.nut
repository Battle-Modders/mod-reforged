::Reforged.HooksMod.hook("scripts/skills/actives/shieldwall", function(q) {
	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret;
		if (this.getContainer().getActor().getOffhandItem() != null)
		{
			ret = __original();
		}
		else
		{
			// The vanilla function needs a shield, which the dummy player used for nested tooltips doesn't have
			ret = this.skill.getDefaultUtilityTooltip();
			ret.push({
				id = 4,
				type = "text",
				icon = "ui/icons/melee_defense.png",
				text = ::Reforged.Mod.Tooltips.parseString("Grants additional [Melee Defense|Concept.MeleeDefense] equal to that of the equipped shield for one [turn|Concept.Turn]")
			});
			ret.push({
				id = 5,
				type = "text",
				icon = "ui/icons/ranged_defense.png",
				text = ::Reforged.Mod.Tooltips.parseString("Grants additional [Ranged Defense|Concept.RangeDefense] equal to that of the equipped shield for one [turn|Concept.Turn]")
			});
			ret.push({
				id = 6,
				type = "text",
				icon = "ui/icons/special.png",
				text = ::Reforged.Mod.Tooltips.parseString("Grants another " + ::MSU.Text.colorPositive("+5") + " [Melee Defense|Concept.MeleeDefense] and [Ranged Defense|Concept.RangeDefense] for each adjacent ally also using Shieldwall, up to " + ::MSU.Text.colorPositive("+" + (5 * ::Const.Combat.ShieldWallMaxAllies)))
			});
		}

		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/special.png",
			text = ::Reforged.Mod.Tooltips.parseString("Removes the penalty to shield defenses from built [Fatigue|Concept.Fatigue]")
		});

		return ret;
	}}.getTooltip;

	q.onAfterUpdate = @(__original) { function onAfterUpdate( _properties )
	{
		__original(_properties);

		// Part of perk_rf_shield_sergeant functionality
		local actor = this.getContainer().getActor();
		if (actor.isPlacedOnMap())
		{
			foreach (ally in ::Tactical.Entities.getFactionActors(actor.getFaction(), actor.getTile(), 2))
			{
				if (ally.getID() == actor.getID()) continue;

				if (ally.getSkills().hasSkill("perk.rf_shield_sergeant"))
				{
					this.m.ActionPointCost = ::Math.max(this.m.ActionPointCost * 0.5, 2);
					this.m.FatigueCostMult *= 0.5;
					return;
				}
			}
		}
	}}.onAfterUpdate;

	q.onTurnStart = @() { function onTurnStart()
	{
		// Part of perk_rf_shield_sergeant functionality
		this.RF_checkForShieldSergeant();
	}}.onTurnStart;

	q.onTurnEnd = @() { function onTurnEnd()
	{
		// Part of perk_rf_shield_sergeant functionality
		this.RF_checkForShieldSergeant();
	}}.onTurnEnd;

	// Part of perk_rf_shield_sergeant functionality
	q.RF_checkForShieldSergeant <- { function RF_checkForShieldSergeant()
	{
		local actor = this.getContainer().getActor();
		if (actor.getCurrentProperties().IsStunned || actor.getMoraleState() == ::Const.MoraleState.Fleeing || this.getContainer().hasSkill("effects.shieldwall"))
		{
			return;
		}

		local hasPerk = this.getContainer().hasSkill("perk.rf_shield_sergeant");

		foreach (ally in ::Tactical.Entities.getFactionActors(actor.getFaction(), actor.getTile(), 1, true))
		{
			if (::Math.abs(ally.getTile().Level - actor.getTile().Level) <= 1 && ally.getSkills().hasSkill("actives.shieldwall") && (hasPerk || ally.getSkills().hasSkill("perk.rf_shield_sergeant")))
			{
				this.getContainer().add(::new("scripts/skills/effects/shieldwall_effect"));
				::Sound.play(this.m.SoundOnUse[::Math.rand(0, this.m.SoundOnUse.len() - 1)], ::Const.Sound.Volume.Skill * this.m.SoundVolume, actor.getPos());
				if (!actor.isHiddenToPlayer())
				{
					::Tactical.EventLog.log(::Const.UI.getColorizedEntityName(actor) + " uses Shieldwall due to " + ::Const.UI.getColorizedEntityName(hasPerk ? actor : ally) + "\'s Shield Sergeant perk");
				}
				return;
			}
		}
	}}.RF_checkForShieldSergeant;
});
