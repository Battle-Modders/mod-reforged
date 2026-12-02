::Reforged.HooksMod.hook("scripts/retinue/followers/lookout_follower", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.m.Effects.push("Pauses the game whenever a visible enemy party targets your company");
		this.m.Effects.push("Prevents your formation from being scattered when ambushed");
	}}.create;
});
