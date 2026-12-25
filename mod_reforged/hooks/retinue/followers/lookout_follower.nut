::Reforged.HooksMod.hook("scripts/retinue/followers/lookout_follower", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.m.Effects.push("Doubles the speed of scouting hidden garrisons while camping");
	}}.create;

	q.onUpdate = @(__original) { function onUpdate()
	{
		__original();
		::World.Assets.m.RF_ScoutingSpeedMult *= ::Reforged.Config.Scouting.LookoutSpeedMult;
	}}.onUpdate;
});
