::Reforged.HooksMod.hook("scripts/entity/tactical/enemies/zombie_treasure_hunter", function(q) {
	q.onInit = @() function()
	{
		this.zombie_knight.onInit();
		local b = this.m.BaseProperties;
		b.setValues(::Const.Tactical.Actor.ZombieTreasureHunter);
		// b.SurroundedBonus = 10; // We add perk_backstabber to base zombie class instead.
		b.IsAffectedByNight = false;
		b.IsAffectedByInjuries = false;
		b.IsImmuneToBleeding = true;
		b.IsImmuneToPoison = true;
		b.FatigueDealtPerHitMult = 2.0;
		b.DamageTotalMult = 1.25;
		b.DamageReceivedArmorMult = 0.75;
		this.m.Skills.update();
	}
});
