::Reforged.HooksMod.hook("scripts/ai/world/behaviors/ai_world_attack", function(q) {
	// Mark hostile parties actively chasing the player (or an escorted caravan) for the Lookout alert.
	// Both ai_world_attack and intercept_order execute through this method; parties already within
	// CombatDistance are skipped since they are about to engage immediately.
	q.onExecute = @(__original) { function onExecute( _entity, _hasChanged )
	{
		if (!::MSU.isNull(this.m.Target) && _entity.isAlive() && _entity.getStrength() > 0 && _entity.isAttackable() && _entity.getVisibilityMult() > 0.0 && !_entity.isAlliedWithPlayer())
		{
			local escorted = ::World.State.getEscortedEntity();
			local isTargetingPlayer = this.m.Target.isPlayerControlled() || (!::MSU.isNull(escorted) && this.m.Target.getID() == escorted.getID());

			if (isTargetingPlayer && ::getVecDistance(this.m.Target.getPos(), _entity.getPos()) > ::Const.World.CombatSettings.CombatDistance)
			{
				_entity.m.RF_IsTargetingPlayer = true;
			}
		}

		return __original(_entity, _hasChanged);
	}}.onExecute;
});
