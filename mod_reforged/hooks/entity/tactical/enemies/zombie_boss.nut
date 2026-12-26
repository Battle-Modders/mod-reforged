::Reforged.HooksMod.hook("scripts/entity/tactical/enemies/zombie_boss", function(q) {
	q.onInit = @() function()
	{
		this.actor.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.ZombieBoss);
		// b.SurroundedBonus = 10; Replaced by perk_backstabber
		b.IsAffectedByNight = false;
		b.IsAffectedByInjuries = false;
		b.IsImmuneToBleeding = true;
		b.IsImmuneToPoison = true;
		b.FatigueDealtPerHitMult = 2.0;
		this.m.ActionPoints = b.ActionPoints;
		this.m.Hitpoints = b.Hitpoints;
		this.m.CurrentProperties = clone b;
		this.addSprite("socket").setBrush("bust_base_undead");
		local body = this.addSprite("body");
		body.setBrush("bust_ghost_knight_body_01");
		local head = this.addSprite("head");
		head.setBrush("bust_ghost_knight_01_head_01");
		this.addDefaultStatusSprites();
		this.setSpriteOffset("status_stunned", ::createVec(0, 10));
		this.setSpriteOffset("arrow", ::createVec(0, 10));
		this.m.Skills.add(::new("scripts/skills/special/double_grip"));
		this.m.Skills.add(::new("scripts/skills/actives/zombie_bite"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_battle_forged"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_crippling_strikes"));
		this.m.Skills.add(::new("scripts/skills/perks/perk_hold_out"));

		// Reforged
		b.Reach = ::Reforged.Reach.Default.Human;
		this.m.Skills.add(::new("scripts/skills/perks/perk_backstabber"));
	}
});
