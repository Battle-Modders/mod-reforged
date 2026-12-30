// Vanilla's Impale only knows Polearm Mastery. The Poleaxe is an axe, so its Impale uses Axe Mastery
// instead, like vanilla's Strike does after `setApplyAxeMastery(true)`.
this.rf_poleaxe_impale_skill <- ::inherit("scripts/skills/actives/impale", {
	m = {
		AdjacentHitChanceModifier = -15
	},
	function create()
	{
		this.impale.create();
		this.m.Icon = "skills/rf_poleaxe_impale_skill.png";
		this.m.IconDisabled = "skills/rf_poleaxe_impale_skill_sw.png";
		this.m.Overlay = "rf_poleaxe_impale_skill";
		this.m.IsIgnoredAsAOO = true;
	}

	function getTooltip()
	{
		local ret = this.skill.getDefaultTooltip();
		ret.push({
			id = 7,
			type = "text",
			icon = "ui/icons/vision.png",
			text = "Has a range of " + ::MSU.Text.colorPositive(this.getMaxRange()) + " tiles"
		});
		ret.push({
			id = 6,
			type = "text",
			icon = "ui/icons/hitchance.png",
			text = "Has " + ::MSU.Text.colorizeValue(this.getHitChanceModifier(), {AddSign = true, AddPercent = true}) + " chance to hit"
		});

		if (!this.getContainer().getActor().getCurrentProperties().IsSpecializedInAxes)
		{
			ret.push({
				id = 6,
				type = "text",
				icon = "ui/icons/hitchance.png",
				text = "Has " + ::MSU.Text.colorizeValue(this.m.AdjacentHitChanceModifier, {AddSign = true, AddPercent = true}) + " chance to hit targets directly adjacent"
			});
		}

		return ret;
	}

	function onAfterUpdate( _properties )
	{
		if (_properties.IsSpecializedInAxes)
		{
			this.m.FatigueCostMult *= ::Const.Combat.WeaponSpecFatigueMult;
		}
	}

	function onAnySkillUsed( _skill, _targetEntity, _properties )
	{
		if (_skill != this)
			return;

		local modifier = this.getHitChanceModifier();
		local actor = this.getContainer().getActor();
		if (_targetEntity != null && !actor.getCurrentProperties().IsSpecializedInAxes && actor.getTile().getDistanceTo(_targetEntity.getTile()) == 1)
		{
			modifier += this.m.AdjacentHitChanceModifier;
		}

		_properties.MeleeSkill += modifier;
		this.m.HitChanceBonus += modifier;
	}
});
