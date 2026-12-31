::Reforged.HooksMod.hook("scripts/skills/actives/skewer_skill", function(q) {
	q.m.MeleeSkillAdd <- -10;

	q.create = @(__original) { function create()
	{
		__original();
		this.m.AIBehaviorID = ::Const.AI.Behavior.ID.AttackSpecial;
		this.m.DirectDamageMult = 0.25;
		this.m.ActionPointCost = 5;
		this.m.FatigueCost = 30;
	}}.create;

	q.getTooltip = @() { function getTooltip()
	{
		local ret = this.getDefaultTooltip();
		ret.push(
			{
				id = 6,
				type = "text",
				icon = "ui/icons/special.png",
				text = ::Reforged.Mod.Tooltips.parseString("Inflicts additional damage, the higher the user\'s current [Initiative|Concept.Initiative]")
			});

		// Only player controlled characters have this modifier, see onAnySkillUsed
		if (this.m.MeleeSkillAdd != 0 && this.getContainer().getActor().isPlayerControlled())
		{
			ret.push({
				id = 10,
				type = "text",
				icon = "ui/icons/hitchance.png",
				text = "Has " + ::MSU.Text.colorizeValue(this.m.MeleeSkillAdd, {AddSign = true, AddPercent = true}) + " chance to hit"
			});
		}

		return ret;
	}}.getTooltip;

	q.onAfterUpdate = @() { function onAfterUpdate( _properties )
	{
        // Use sword mastery instead of dagger
		if (_properties.IsSpecializedInSwords)
		{
			this.m.FatigueCostMult *= ::Const.Combat.WeaponSpecFatigueMult;
		}
	}}.onAfterUpdate;

	q.onAnySkillUsed = @() { function onAnySkillUsed( _skill, _targetEntity, _properties )
	{
		if (_skill == this)
		{
			local a = this.getContainer().getActor();
			local s = ::Math.minf(2.0, 2.0 * (::Math.max(0, a.getInitiative() + (_targetEntity != null ? this.getFatigueCost() * a.getCurrentProperties().FatigueToInitiativeRate : 0)) / 175.0));
			_properties.DamageTotalMult *= s;

			if (this.getContainer().getActor().isPlayerControlled())
			{
				_properties.MeleeSkill += this.m.MeleeSkillAdd;
				this.m.HitChanceBonus += this.m.MeleeSkillAdd;
			}
		}
	}}.onAnySkillUsed;
});
