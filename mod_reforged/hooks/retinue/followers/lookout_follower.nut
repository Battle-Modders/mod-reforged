::Reforged.HooksMod.hook("scripts/retinue/followers/lookout_follower", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.m.Effects.push("Prevents your formation from being scattered when ambushed");
		this.m.Effects.push("Pauses or Slows down time when a visible enemy party targets your company (depends on mod settings)");
	}}.create;
});
