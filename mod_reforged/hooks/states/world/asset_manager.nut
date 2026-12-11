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
		// Reset timestamp so the first tick of a new campaign does not compute a bogus dt from a prior session
		this.m.RF_LastScoutingUpdateTime = 0.0;
	}}.clear;

	q.onDeserialize = @(__original) { function onDeserialize( _in )
	{
		__original(_in);
		// Reset timestamp on load because Time.getVirtualTimeF() resets per session/save
		this.m.RF_LastScoutingUpdateTime = 0.0;
	}}.onDeserialize;

	q.update = @(__original) { function update( _worldState )
	{
		__original(_worldState);
		this.RF_updateLocationScouting();
	}}.update;

	// Periodically advances scouting progress (when camping nearby) or decays it (when away) for all world locations
	q.RF_updateLocationScouting <- { function RF_updateLocationScouting()
	{
		local now = ::Time.getVirtualTimeF();
		// Initialize on first tick or guard against virtual time jumping backwards (e.g. after a load)
		if (this.m.RF_LastScoutingUpdateTime <= 0.0 || now < this.m.RF_LastScoutingUpdateTime)
		{
			this.m.RF_LastScoutingUpdateTime = now;
			return;
		}

		// Throttle updates to UpdateInterval to avoid iterating all locations every frame
		local dt = now - this.m.RF_LastScoutingUpdateTime;
		if (dt < ::Reforged.Config.Scouting.UpdateInterval)
			return;

		this.m.RF_LastScoutingUpdateTime = now;

		// This setting makes locations show their defenders, so they would count as not scoutable and lose their progress
		if (::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo").getValue())
			return;

		local isCamping = this.isCamping();
		local speedMult = this.m.RF_ScoutingSpeedMult;

		foreach (loc in ::World.EntityManager.getLocations())
		{
			// Also update locations that are no longer scoutable if they still hold scores that need to decay
			if (loc.RF_isScoutable() || loc.RF_getScoutingScoreFaction() > 0.0 || loc.RF_getScoutingScoreGarrison() > 0.0)
			{
				loc.RF_updateScouting(dt, isCamping, speedMult);
			}
		}
	}}.RF_updateLocationScouting;
});
