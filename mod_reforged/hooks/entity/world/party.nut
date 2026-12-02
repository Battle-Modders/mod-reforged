::Reforged.HooksMod.hook("scripts/entity/world/party", function(q) {
	q.m.RF_IsTargetingPlayer <- false;
	q.m.RF_IsLookoutAlerted <- false;
	q.m.RF_LookoutPauseCooldownUntil <- 0.0;

	q.onUpdate = @(__original) { function onUpdate()
	{
		this.m.RF_IsTargetingPlayer = false;
		__original();

		if (this.m.IsPlayer || !this.isAlive() || this.isInCombat() || this.isAlliedWithPlayer())
			return;

		if (this.m.StunTime > ::Time.getVirtualTimeF())
			return;

		if (!("Retinue" in ::World) || ::World.Retinue == null || !::World.Retinue.hasFollower("follower.lookout"))
		{
			this.m.RF_IsLookoutAlerted = false;
			return;
		}

		local mode = ::Reforged.Mod.ModSettings.getSetting("LookoutEnemyAlertMode").getValue();
		if (mode == "Disabled")
		{
			this.m.RF_IsLookoutAlerted = false;
			return;
		}

		if (!this.m.RF_IsTargetingPlayer || this.isHiddenToPlayer())
		{
			this.m.RF_IsLookoutAlerted = false;
			return;
		}

		if (this.m.RF_IsLookoutAlerted || ::Time.getVirtualTimeF() < this.m.RF_LookoutPauseCooldownUntil)
			return;

		if (::World.State.m.IsGameAutoPaused || ::World.State.getMenuStack().hasBacksteps())
			return;

		if (!::MSU.isNull(::World.State.m.AutoAttack) && ::World.State.m.AutoAttack.getID() == this.getID())
			return;

		this.m.RF_IsLookoutAlerted = true;
		this.m.RF_LookoutPauseCooldownUntil = ::Time.getVirtualTimeF() + 10.0;

		if (!::World.State.isPaused())
		{
			if (mode == "Pause")
			{
				::World.State.setPause(true);
				::World.State.playEnemyDiscoveredSound();
				if (("TopbarDayTimeModule" in ::World) && ::World.TopbarDayTimeModule != null)
				{
					::World.TopbarDayTimeModule.showMessage("ENEMY APPROACHING", "(Press Spacebar)");
				}
			}
			else if (mode == "Slow Motion")
			{
				::World.State.RF_triggerLookoutSlowMotion(1.0);
				::World.State.playEnemyDiscoveredSound();
			}
		}
	}}.onUpdate;
});
