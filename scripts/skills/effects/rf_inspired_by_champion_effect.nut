this.rf_inspired_by_champion_effect <- ::inherit("scripts/skills/skill", {
	m = {
		Difference = 0
	},
	function create()
	{
		this.m.ID = "effects.rf_inspired_by_champion";
		this.m.Name = "Inspired by nearby Champion";
		this.m.Description = "This character feels braver in the presence of a glorious champion.";
		this.m.Icon = "ui/perks/perk_26.png";
		this.m.IconMini = "perk_26_mini";
		this.m.Type = ::Const.SkillType.StatusEffect;
		this.m.Order = ::Const.SkillOrder.VeryLast;
	}

	function getTooltip()
	{
		local ret = this.skill.getTooltip();
		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/bravery.png",
			text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+" + this.m.Difference) + " [Resolve|Concept.Bravery]")
		});

		return ret;
	}

	// Expects the _properties from onAfterUpdate. We can't use actor.getBravery() for the Resolve of this character
	// because it returns the result of the previous update, which already includes the bonus from this effect.
	function getBonus( _properties )
	{
		local actor = this.getContainer().getActor();

		if (!actor.isPlacedOnMap() || actor.getMoraleState() == ::Const.MoraleState.Ignore)
		{
			return 0;
		}

		local myTile = actor.getTile();
		local allies = ::Tactical.Entities.getInstancesOfFaction(actor.getFaction());
		local myBravery = _properties.getBravery();
		local bestBravery = 0;

		foreach (ally in allies)
		{
			if (ally.getID() == actor.getID() || !ally.isPlacedOnMap() || ally.isDying() || ally.getTile().getDistanceTo(myTile) > 4 || myBravery >= ally.getBravery())
			{
				continue;
			}

			if (ally.getSkills().hasSkill("racial.champion") && ally.getBravery() > bestBravery)
			{
				bestBravery = ally.getBravery();
			}
		}

		if (bestBravery != 0)
		{
			bestBravery = ::Math.min(bestBravery * 0.15, bestBravery - myBravery);
		}

		return bestBravery;
	}

	function onAfterUpdate( _properties )
	{
		local bonus = this.getBonus(_properties);

		if (bonus != 0)
		{
			this.m.IsHidden = false;
			_properties.Bravery += bonus;
			this.m.Difference = bonus;
		}
		else
		{
			this.m.IsHidden = true;
			this.m.Difference = 0;
		}
	}

	function onCombatFinished()
	{
		this.skill.onCombatFinished();
		this.m.IsHidden = true;
		this.m.Difference = 0;
	}
});
