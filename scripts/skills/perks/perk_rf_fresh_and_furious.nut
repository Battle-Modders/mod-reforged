this.perk_rf_fresh_and_furious <- ::inherit("scripts/skills/skill", {
	m = {
		FatigueThreshold = 0.3,
		ActionPointsRecoveredPct = 0.5,

		// Private
		UsedSkillAPCost = 0,
		IsSpent = true,
		RequiresRecover = false,
		IconMiniBackup = ""
	},
	function create()
	{
		this.m.ID = "perk.rf_fresh_and_furious";
		this.m.Name = ::Const.Strings.PerkName.RF_FreshAndFurious;
		this.m.Description = "This character is exceptionally fast when not fatigued.";
		this.m.Icon = "ui/perks/perk_rf_fresh_and_furious.png";
		this.m.IconMini = "perk_rf_fresh_and_furious_mini";
		this.m.Type = ::Const.SkillType.Perk | ::Const.SkillType.StatusEffect;
		this.m.Order = ::Const.SkillOrder.Any;

		this.m.IconMiniBackup = this.m.IconMini;
	}

	function isHidden()
	{
		return this.m.IsSpent;
	}

	function getName()
	{
		return this.m.RequiresRecover ? this.m.Name + " (Disabled)" : this.m.Name;
	}

	function getTooltip()
	{
		local ret = this.skill.getTooltip();

		if (this.m.RequiresRecover)
		{
			ret.push({
				id = 10,
				type = "text",
				icon = "ui/icons/warning.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorNegative("Disabled until this character uses [$ $|Skill+recover_skill]"))
			});
		}
		else
		{
			ret.push({
				id = 11,
				type = "text",
				icon = "ui/icons/special.png",
				text = ::Reforged.Mod.Tooltips.parseString("The next skill use will refund " + ::MSU.Text.colorizePct(this.m.ActionPointsRecoveredPct) + " of its [Action Point|Concept.ActionPoints] cost")
			});
		}

		ret.push({
			id = 20,
			type = "text",
			icon = "ui/icons/warning.png",
			text = ::Reforged.Mod.Tooltips.parseString("Does not expire when using skills that cost no [Action Points|Concept.ActionPoints] but will expire upon [waiting|Concept.Wait]")
		});

		// For non-dummy actor we also add the actual fatigue value calculated from the threshold
		if (this.getContainer().getActor().getID() == ::MSU.getDummyPlayer().getID())
		{
			ret.push({
				id = 21,
				type = "text",
				icon = "ui/icons/warning.png",
				text = ::Reforged.Mod.Tooltips.parseString("Becomes disabled when starting a turn with " + ::MSU.Text.colorizePct(this.m.FatigueThreshold, {InvertColor = true}) + " or more [Fatigue|Concept.Fatigue] built")
			});
		}
		else
		{
			ret.push({
				id = 21,
				type = "text",
				icon = "ui/icons/warning.png",
				text = ::Reforged.Mod.Tooltips.parseString(format("Becomes disabled when starting a turn with %s (%s) or more [Fatigue|Concept.Fatigue] built", ::MSU.Text.colorizePct(this.m.FatigueThreshold, {InvertColor = true}), ::MSU.Text.colorNegative(::Math.round(this.m.FatigueThreshold * this.getContainer().getActor().getFatigueMax()))))
			});
		}

		return ret;
	}

	function onBeforeAnySkillExecuted( _skill, _targetTile, _targetEntity, _forFree )
	{
		// Sometimes you use a _forFree skill inside the use of a skill that costs AP
		// In that case we don't want to change the value for UsedSkillAPCost that
		// has already been set by the originally used skill.
		if (_forFree)
			return;

		this.m.UsedSkillAPCost = _skill.getActionPointCost();
	}

	function onAnySkillExecuted( _skill, _targetTile, _targetEntity, _forFree )
	{
		if (_skill.getID() == "actives.recover")
		{
			this.m.RequiresRecover = false;
			this.m.IsSpent = true;
		}
		else if (!this.m.IsSpent && !this.m.RequiresRecover && this.m.UsedSkillAPCost != 0)
		{
			this.m.IsSpent = true;
			local actor = this.getContainer().getActor();
			actor.setActionPoints(this.getRefundedActionPoints(actor.getActionPoints(), this.m.UsedSkillAPCost));
		}
	}

	// Modular Vanilla function
	function onCostsPreview( _costsPreview )
	{
		local actor = this.getContainer().getActor();
		// Recover never gets a refund, see onAnySkillExecuted
		if (!this.m.IsSpent && !this.m.RequiresRecover && actor.isPreviewing() && actor.getPreviewSkill() != null && actor.getPreviewSkill().getID() != "actives.recover" && actor.getPreviewSkill().getActionPointCost() != 0)
		{
			_costsPreview.actionPointsPreview = this.getRefundedActionPoints(_costsPreview.actionPointsPreview, actor.getPreviewSkill().getActionPointCost());
		}
	}

	// Shared by the refund and its preview, so that both always give the same result. The refund is rounded down.
	function getRefundedActionPoints( _actionPoints, _skillCost )
	{
		return ::Math.min(this.getContainer().getActor().getActionPointsMax(), _actionPoints + ::Math.floor(_skillCost * this.m.ActionPointsRecoveredPct));
	}

	function onTurnStart()
	{
		this.m.IsSpent = false;

		if (!this.m.RequiresRecover && this.getContainer().getActor().getFatigue() < this.m.FatigueThreshold * this.getContainer().getActor().getFatigueMax())
		{
			this.m.Icon = ::Const.Perks.findById(this.getID()).Icon;
			this.m.IconMini = this.m.IconMiniBackup;
		}
		else
		{
			this.m.RequiresRecover = true;
			this.m.Icon = ::Const.Perks.findById(this.getID()).IconDisabled;
			this.m.IconMini = "";
		}
	}

	function onWaitTurn()
	{
		this.m.IsSpent = true;
	}

	function onCombatFinished()
	{
		this.skill.onCombatFinished();
		this.m.IsSpent = true;
		this.m.RequiresRecover = false;
	}
});
