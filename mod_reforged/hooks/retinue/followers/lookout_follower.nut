::Reforged.HooksMod.hook("scripts/retinue/followers/lookout_follower", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.m.RF_BaseEffects.push("Prevents your formation from being scattered when ambushed");
		this.m.RF_BaseEffects.push("Pauses or Slows down time when a visible enemy party targets your company (depends on mod settings)");
	}}.create;
});
