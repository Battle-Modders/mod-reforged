::Reforged.HooksMod.hook("scripts/skills/actives/perforate_skill", function(q) {
	q.m.MeleeSkillAdd <- -10;
	q.m.__RF_InitiativeBeforeUse <- 0;

	q.create = @(__original) { function create()
	{
		__original();
		this.m.AIBehaviorID = ::Const.AI.Behavior.ID.RF_AttackPerforate;
		this.m.Description = "A series of two or more thrusts made in quick succession. The faster you are compared to your opponent, the more times you can attack.";
		this.m.DirectDamageMult = 0.25;
		this.m.FatigueCost = 30;
	}}.create;

	q.getTooltip = @() { function getTooltip()
	{
		local ret = this.getDefaultTooltip();
		ret.extend([
			{
				id = 7,
				type = "text",
				icon = "ui/icons/special.png",
				text = "Will perform two quick thrusts"
			},
			{
				id = 9,
				type = "text",
				icon = "ui/icons/special.png",
				text = ::Reforged.Mod.Tooltips.parseString("Performs an additional attack for every 75 [Initiative|Concept.Initiative] higher than the target")
			}
		]);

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

	q.onAdded = @(__original) { function onAdded()
	{
		__original();
		local followup = ::new("scripts/skills/actives/rf_perforate_sword_thrust_skill");
		followup.setItem(this.getItem());
		this.getContainer().add(followup);
	}}.onAdded;

	q.onRemoved = @(__original) { function onRemoved()
	{
		__original();
		this.getContainer().removeByID("actives.rf_perforate_sword_thrust");
	}}.onRemoved;

	q.onAfterUpdate = @() { function onAfterUpdate( _properties )
	{
        // Use sword mastery instead of dagger
		if (_properties.IsSpecializedInSwords)
		{
			this.m.FatigueCostMult *= ::Const.Combat.WeaponSpecFatigueMult;
		}
	}}.onAfterUpdate;

	q.onBeforeAnySkillExecuted = @(__original) { function onBeforeAnySkillExecuted( _skill, _targetTile, _targetEntity, _forFree )
	{
		__original(_skill, _targetTile, _targetEntity, _forFree);

		if (_skill == this)
		{
			// Save the Initiative before skill use because onUse is triggered after building Fatigue from skill use
			this.m.__RF_InitiativeBeforeUse = this.getContainer().getActor().getInitiative();
		}
	}}.onBeforeAnySkillExecuted;

    // Overwrite to change injury into init difference
	q.onUse = @() { function onUse( _user, _targetTile )
	{
		this.spawnAttackEffect(_targetTile, ::Const.Tactical.AttackEffectStab);
		local target = _targetTile.getEntity();
		// skill.onUse triggers after paying fatigue cost
        // this can be float
		local count = this.getAttackCount(target, this.m.__RF_InitiativeBeforeUse) - 2; // -2 because count here represents number of attacks beyond the standard 2
		local ret = this.attackEntity(_user, target);
		local timeDelay = 200;
		local followup = this.getContainer().getSkillByID("actives.rf_perforate_sword_thrust");

		if ((::Tactical.TurnSequenceBar.getActiveEntity() == null || ::Tactical.TurnSequenceBar.getActiveEntity().getID() == _user.getID()) && (!_user.isHiddenToPlayer() || _targetTile.IsVisibleForPlayer))
		{
			// this.m.IsDoingAttackMove = false;
			this.getContainer().setBusy(true);
			::Time.scheduleEvent(::TimeUnit.Virtual, 150, this.onAdditionalAttack, {
				User = _user,
				Skill = this,
				SkillFollowUp = followup,
				Target = target,
				IsLast = count < 1
			});

			for (local i = 0; i < count; i++)
			{
				::Time.scheduleEvent(::TimeUnit.Virtual, timeDelay + ::Math.rand(0, 55), this.onAdditionalAttack, {
					User = _user,
					Skill = this,
					SkillFollowUp = followup,
					Target = target,
					IsLast = i == count - 1
				});
				timeDelay = timeDelay + 150;
			}
		}
		else
		{
			if (_user.isAlive() && target.isAlive())
			{
				::Sound.play(::MSU.Array.rand(this.m.SoundOnUse), ::Const.Sound.Volume.Skill, _user.getPos());
				for (local i = 0; i <= count; i++)
				{
					if (!_user.isAlive() || !target.isAlive())
						break;
					followup.m.IsHidden = false;
					followup.useForFree(target.getTile());
					followup.m.IsHidden = true;
				}
			}
		}

		// only the first hit counts for the return value
		return ret;
	}}.onUse;

	// use a different skill such that it works with tempo etc
	q.onAdditionalAttack = @() { function onAdditionalAttack( _tag )
	{
		local user = _tag.User;
		local skill = _tag.Skill;
		local followup = _tag.SkillFollowUp;
		local target = _tag.Target;
		local isLast = _tag.IsLast;

		// The skills are removed if the weapon breaks during the attacks. Their container is then
		// an empty WeakTableRef instead of null, so we have to use ::MSU.isNull.
		if (user.isAlive() && target.isAlive() && !::MSU.isNull(skill.getContainer()) && !::MSU.isNull(followup.getContainer()))
		{
			followup.m.IsHidden = false;
			followup.useForFree(target.getTile());
			followup.m.IsHidden = true;
		}

		if (isLast)
		{
			// skill.m.IsDoingAttackMove = true;
			// Use the container of the user because the skill may have been removed from it by now
			user.getSkills().setBusy(false);
		}
	}}.onAdditionalAttack;

	// only applies to the first hit, follow up attacks uses the field defined in its own script
	q.onAnySkillUsed = @() { function onAnySkillUsed( _skill, _targetEntity, _properties )
	{
		if (_skill == this)
		{
			if (this.getContainer().getActor().isPlayerControlled())
			{
				_properties.MeleeSkill += this.m.MeleeSkillAdd;
				this.m.HitChanceBonus += this.m.MeleeSkillAdd;
			}
		}
	}}.onAnySkillUsed;

	q.getHitFactors = @() { function getHitFactors( _targetTile )
	{
		local ret = this.skill.getHitFactors(_targetTile);
		local targetEntity = _targetTile.IsOccupiedByActor ? _targetTile.getEntity() : null;
		local count = this.getAttackCount(targetEntity);
		if (count > 1)
		{
			ret.push({
				icon = ::Reforged.Mod.Tooltips.parseString(::Reforged.NestedTooltips.getNestedSkillImage(this, "entityId:" + this.getContainer().getActor().getID())),
				text = ::Reforged.Mod.Tooltips.parseString(count + "x " + ::Reforged.NestedTooltips.getNestedSkillName(this, "entityId:" + this.getContainer().getActor().getID()))
			});
		}
		return ret;
	}}.getHitFactors;

	q.getAttackCount <- { function getAttackCount( _targetEntity, _initiative = null )
	{
		if (_targetEntity == null || ::MSU.isNull(this.getContainer()) || ::MSU.isNull(this.getContainer().getActor()))
			return 2;

		if (_initiative == null)
		{
			_initiative = this.getContainer().getActor().getInitiative();
		}

		return 2 + ::Math.floor(::Math.max(0, _initiative - _targetEntity.getInitiative()) / 75);
	}}.getAttackCount;
});
