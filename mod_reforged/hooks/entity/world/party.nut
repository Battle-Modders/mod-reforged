::Reforged.HooksMod.hook("scripts/entity/world/party", function(q) {
	// Set during ai_world_attack.onExecute when this party is actively chasing the player or escorted caravan.
	q.m.RF_IsTargetingPlayer <- false;
	// Latched while a party stays visible and targeting so we alert once per approach rather than every tick.
	q.m.RF_IsLookoutAlerted <- false;
	// Prevents repeated alerts if a chasing party flickers in and out of vision or fog of war.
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

		// Don't alert for a party the player explicitly clicked to attack.
		if (!::MSU.isNull(::World.State.m.AutoAttack) && ::World.State.m.AutoAttack.getID() == this.getID())
			return;

		this.m.RF_IsLookoutAlerted = true;
		this.m.RF_LookoutPauseCooldownUntil = ::Time.getVirtualTimeF() + 10.0;

		// Only check for manual pause: if a screen was opened since the check above, world_state holds the alert until it closes.
		if (!::World.State.m.IsGamePaused)
		{
			// Defer to world_state.onUpdate (main thread): party.onUpdate runs in onProcessInThread
			// (background thread), where Coherent UI calls (topbar buttons and pause message) are dropped.
			::World.State.RF_queueLookoutAlert(mode);
		}
	}}.onUpdate;
});
