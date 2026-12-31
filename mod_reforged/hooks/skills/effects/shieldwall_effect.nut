::Reforged.HooksMod.hook("scripts/skills/effects/shieldwall_effect", function(q) {
	q.getTooltip = @(__original) { function getTooltip()
	{
		// The vanilla function needs a shield, which the dummy player used for nested tooltips doesn't have
		if (this.getContainer().getActor().getOffhandItem() != null)
			return __original();

		local ret = this.skill.getTooltip();
		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/melee_defense.png",
			text = ::Reforged.Mod.Tooltips.parseString("Gain additional [Melee Defense|Concept.MeleeDefense] equal to that of the equipped shield")
		});
		ret.push({
			id = 11,
			type = "text",
			icon = "ui/icons/ranged_defense.png",
			text = ::Reforged.Mod.Tooltips.parseString("Gain additional [Ranged Defense|Concept.RangeDefense] equal to that of the equipped shield")
		});
		ret.push({
			id = 12,
			type = "text",
			icon = "ui/icons/special.png",
			text = ::Reforged.Mod.Tooltips.parseString("Gain another " + ::MSU.Text.colorPositive("+5") + " [Melee Defense|Concept.MeleeDefense] and [Ranged Defense|Concept.RangeDefense] for each adjacent ally also using Shieldwall, up to " + ::MSU.Text.colorPositive("+" + (5 * ::Const.Combat.ShieldWallMaxAllies)))
		});
		return ret;
	}}.getTooltip;

	// Part of perk_rf_shield_sergeant functionality
	q.onTurnStart = @(__original) { function onTurnStart()
	{
		__original();

		local actor = this.getContainer().getActor();
		local hasPerk = this.getContainer().hasSkill("perk.rf_shield_sergeant");

		foreach (ally in ::Tactical.Entities.getFactionActors(actor.getFaction(), actor.getTile(), 1, true))
		{
			if (::Math.abs(ally.getTile().Level - actor.getTile().Level) <= 1 && ally.getSkills().hasSkill("actives.shieldwall") && (hasPerk || ally.getSkills().hasSkill("perk.rf_shield_sergeant")))
			{
				this.m.IsGarbage = false;
				if (!actor.isHiddenToPlayer())
				{
					::Tactical.EventLog.log(::Const.UI.getColorizedEntityName(actor) + " retains Shieldwall due to " + ::Const.UI.getColorizedEntityName(hasPerk ? actor : ally) + "\'s Shield Sergeant perk");
				}
				return;
			}
		}
	}}.onTurnStart;
});
