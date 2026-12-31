::Reforged.HooksMod.hook("scripts/retinue/followers/blacksmith_follower", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		// In Reforged player weapons always drop. The other equipment of the player only needs the
		// blacksmith if it is broken or nearly broken, otherwise it drops in vanilla without him too.
		this.m.Effects[0] = "Recovers armor, helmets and shields of your men even if they are broken";
	}}.create;
});
