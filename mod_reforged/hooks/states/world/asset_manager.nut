::Reforged.HooksMod.hook("scripts/states/world/asset_manager", function(q) {
	q.m.RF_ScoutingSpeedMult <- 1.0;
	q.m.RF_LastScoutingUpdateTime <- 0.0;

	q.resetToDefaults = @(__original) { function resetToDefaults()
	{
		// Reset before __original() because __original() invokes World.Retinue.update() (e.g. lookout_follower.onUpdate())
		this.m.RF_ScoutingSpeedMult = 1.0;
		__original();
	}}.resetToDefaults;

	q.clear = @(__original) { function clear()
	{
		__original();
		this.m.RF_LastScoutingUpdateTime = 0.0;
	}}.clear;

	q.onDeserialize = @(__original) { function onDeserialize( _in )
	{
		__original(_in);
		this.m.RF_LastScoutingUpdateTime = 0.0;
	}}.onDeserialize;

	q.update = @(__original) { function update( _worldState )
	{
		__original(_worldState);
		this.RF_updateLocationScouting();
	}}.update;

	q.RF_updateLocationScouting <- { function RF_updateLocationScouting()
	{
		local now = ::Time.getVirtualTimeF();
		if (this.m.RF_LastScoutingUpdateTime <= 0.0 || now < this.m.RF_LastScoutingUpdateTime)
		{
			this.m.RF_LastScoutingUpdateTime = now;
			return;
		}

		local dt = now - this.m.RF_LastScoutingUpdateTime;
		if (dt < ::Reforged.Config.Scouting.UpdateInterval)
			return;

		this.m.RF_LastScoutingUpdateTime = now;

		local isCamping = this.isCamping();
		local speedMult = this.m.RF_ScoutingSpeedMult;

		foreach (loc in ::World.EntityManager.getLocations())
		{
			if (loc.RF_isScoutable() || loc.RF_getScoutingScoreFaction() > 0.0 || loc.RF_getScoutingScoreGarrison() > 0.0)
			{
				loc.RF_updateScouting(dt, isCamping, speedMult);
			}
		}
	}}.RF_updateLocationScouting;
});
