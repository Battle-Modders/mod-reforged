::Reforged.HooksMod.hook("scripts/entity/tactical/enemies/zombie_player", function(q) {
	q.onInit = @() function()
	{
		this.zombie.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.ZombiePlayer);
		// b.SurroundedBonus = 10; // We add perk_backstabber to base zombie class instead.
		b.IsAffectedByNight = false;
		b.IsAffectedByInjuries = false;
		b.IsImmuneToBleeding = true;
		b.IsImmuneToPoison = true;
		b.FatigueDealtPerHitMult = 2.0;
		this.m.ActionPoints = b.ActionPoints;
		this.m.Hitpoints = b.Hitpoints;
		this.m.CurrentProperties = clone b;
		this.m.InjuryType = 1;
		local injury = this.getSprite("injury");
		injury.setBrush("zombify_01");
	}
});
