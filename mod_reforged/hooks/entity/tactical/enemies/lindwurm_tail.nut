::Reforged.HooksMod.hook("scripts/entity/tactical/enemies/lindwurm_tail", function(q) {
	q.onInit = @() { function onInit()
	{
		if (this.m.ParentID != 0)
		{
			this.m.Body = ::Tactical.getEntityByID(this.m.ParentID);
			this.m.Items = this.m.Body.m.Items;
			// All damage to the tail is recorded on the body. We share the record because the tail dies together with the body
			// and, as in vanilla, pays its own XP, which we distribute by the damage done.
			this.m.RF_DamageReceived = this.m.Body.m.RF_DamageReceived;
		}

		this.actor.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.Lindwurm);
		// b.IsAffectedByNight = false;			// Now handled by racial effect
		// b.IsImmuneToKnockBackAndGrab = true;	// Now handled by racial effect
		// b.IsImmuneToStun = true;				// Now handled by racial effect
		b.IsMovable = false;
		// b.IsImmuneToDisarm = true;			// Now handled by racial effect
		// b.IsImmuneToRoot = true;				// Now handled by racial effect
		b.IsImmuneToHeadshots = true;

		// if (!::Tactical.State.isScenarioMode() && ::World.getTime().Days >= ::Const.World.Scaling.Beasts.LindwurmTailStatIncreaseDay)
		// {
		// 	b.MeleeSkill += 10;
		// 	b.DamageTotalMult += 0.1;
		// }

		this.m.ActionPoints = b.ActionPoints;
		this.m.Hitpoints = b.Hitpoints;
		this.m.CurrentProperties = clone b;
		this.m.ActionPointCosts = ::Const.DefaultMovementAPCost;
		this.m.FatigueCosts = ::Const.DefaultMovementFatigueCost;
		this.addSprite("socket").setBrush("bust_base_beasts");
		local body = this.addSprite("body");
		body.setBrush("bust_lindwurm_tail_0" + ::Math.rand(1, 1));

		if (::Math.rand(0, 100) < 90)
		{
			body.varySaturation(0.2);
		}

		if (::Math.rand(0, 100) < 90)
		{
			body.varyColor(0.08, 0.08, 0.08);
		}

		local head = this.addSprite("head");
		head.Color = body.Color;
		head.Saturation = body.Saturation;
		local injury = this.addSprite("injury");
		injury.Visible = false;
		injury.setBrush("bust_lindwurm_tail_01_injured");
		local body_blood = this.addSprite("body_blood");
		this.addDefaultStatusSprites();
		this.getSprite("status_rooted").Scale = 0.54;
		this.setSpriteOffset("status_rooted", this.createVec(0, 0));
		this.m.Racial = ::new("scripts/skills/racial/lindwurm_racial");
		this.m.Skills.add(this.m.Racial);
		this.m.Skills.add(::new("scripts/skills/actives/tail_slam_skill"));
		this.m.Skills.add(::new("scripts/skills/actives/tail_slam_big_skill"));
		this.m.Skills.add(::new("scripts/skills/actives/tail_slam_split_skill"));
		this.m.Skills.add(::new("scripts/skills/actives/tail_slam_zoc_skill"));
		this.m.Skills.add(::new("scripts/skills/actives/move_tail_skill"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_hold_out"));
		// this.m.Skills.add(::new("scripts/skills/perks/perk_reach_advantage"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_fearsome"));

		// Reforged
		this.m.BaseProperties.Reach = ::Reforged.Reach.Default.BeastHuge;
		this.m.Skills.add(::new("scripts/skills/perks/perk_rf_sweeping_strikes"));
	}}.onInit;
});
