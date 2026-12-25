::Reforged.HooksMod.hook("scripts/states/world_state", function(q) {
	q.m.RF_LookoutSlowMoEndTime <- 0.0;
	q.m.RF_LookoutSlowMoSpeedMult <- 0.25;
	q.m.RF_PendingLookoutAlert <- null;

	// Queued from party.onUpdate (background thread) and consumed at the start of onUpdate (main thread)
	// so pause/slow-motion state and Coherent UI updates execute safely on the main thread.
	q.RF_queueLookoutAlert <- { function RF_queueLookoutAlert( _mode )
	{
		this.m.RF_PendingLookoutAlert = _mode;
	}}.RF_queueLookoutAlert;

	q.RF_executeLookoutAlert <- { function RF_executeLookoutAlert( _mode )
	{
		if (this.isPaused())
			return;

		if (_mode == "Pause")
		{
			this.setPause(true);
			this.playEnemyDiscoveredSound();
			if (("TopbarDayTimeModule" in ::World) && ::World.TopbarDayTimeModule != null)
			{
				::World.TopbarDayTimeModule.showMessage("ENEMY APPROACHING", "Paused (Press Spacebar)");
			}
		}
		else if (_mode == "Slow Motion")
		{
			this.RF_triggerLookoutSlowMotion(1.0);
			this.playEnemyDiscoveredSound();
		}
	}}.RF_executeLookoutAlert;

	q.RF_isLookoutSlowMotionActive <- { function RF_isLookoutSlowMotionActive()
	{
		return this.m.RF_LookoutSlowMoEndTime > ::Time.getRealTimeF();
	}}.RF_isLookoutSlowMotionActive;

	q.RF_triggerLookoutSlowMotion <- { function RF_triggerLookoutSlowMotion( _duration = 1.0 )
	{
		this.m.RF_LookoutSlowMoEndTime = ::Time.getRealTimeF() + _duration;
		::World.setSpeedMult(::Const.World.SpeedSettings.NormalMult * this.m.RF_LookoutSlowMoSpeedMult);

		if (("TopbarDayTimeModule" in ::World) && ::World.TopbarDayTimeModule != null)
		{
			::World.TopbarDayTimeModule.showMessage("ENEMY APPROACHING", "Slowing Down (Press Spacebar to Pause)");
		}
	}}.RF_triggerLookoutSlowMotion;

	q.RF_cancelLookoutSlowMotion <- { function RF_cancelLookoutSlowMotion( _restoreMessage = true )
	{
		if (this.m.RF_LookoutSlowMoEndTime <= 0.0)
			return;

		this.m.RF_LookoutSlowMoEndTime = 0.0;

		// Check IsGamePaused instead of isPaused(): vanilla only updates the message when IsGamePaused changes,
		// so when an auto-pause (e.g. opening a screen) cancels the slow motion we have to restore it ourselves.
		if (_restoreMessage && !this.m.IsGamePaused && ("TopbarDayTimeModule" in ::World) && ::World.TopbarDayTimeModule != null)
		{
			if (::World.Assets.isCamping())
			{
				::World.TopbarDayTimeModule.showMessage("ENCAMPED", "");
			}
			else
			{
				::World.TopbarDayTimeModule.hideMessage();
			}
		}
	}}.RF_cancelLookoutSlowMotion;

	q.onUpdate = @(__original) { function onUpdate()
	{
		// Hold the alert while a screen is open, because the party won't queue another one for this approach.
		if (this.m.RF_PendingLookoutAlert != null && !this.m.IsGameAutoPaused && !this.getMenuStack().hasBacksteps())
		{
			local mode = this.m.RF_PendingLookoutAlert;
			this.m.RF_PendingLookoutAlert = null;
			this.RF_executeLookoutAlert(mode);
		}

		local slowMoWasActive = this.m.RF_LookoutSlowMoEndTime > 0.0;
		local slowMoActive = slowMoWasActive && !this.isPaused() && ::Time.getRealTimeF() < this.m.RF_LookoutSlowMoEndTime;

		if (slowMoActive)
		{
			// Vanilla onUpdate() resets World speed to max(LastWorldSpeedMult, MinWorldSpeedMult) every frame.
			// Swap both temporarily so slow motion holds without overwriting the player's selected speed.
			local savedLastSpeed = this.m.LastWorldSpeedMult;
			local savedMinSpeed = this.m.MinWorldSpeedMult;
			local slowSpeed = ::Const.World.SpeedSettings.NormalMult * this.m.RF_LookoutSlowMoSpeedMult;
			this.m.LastWorldSpeedMult = slowSpeed;
			this.m.MinWorldSpeedMult = slowSpeed;

			local err = null;
			try
			{
				__original();
			}
			catch (_e)
			{
				err = _e;
			}

			if (this.m.LastWorldSpeedMult == slowSpeed)
				this.m.LastWorldSpeedMult = savedLastSpeed;
			if (this.m.MinWorldSpeedMult == slowSpeed)
				this.m.MinWorldSpeedMult = savedMinSpeed;

			if (err != null)
				throw err;
		}
		else
		{
			if (slowMoWasActive)
			{
				this.RF_cancelLookoutSlowMotion(!this.isPaused());
			}

			__original();
		}
	}}.onUpdate;

	q.setPause = @(__original) { function setPause( _f )
	{
		if (this.m.RF_LookoutSlowMoEndTime > 0.0)
		{
			this.RF_cancelLookoutSlowMotion(!_f);
			if (_f || this.m.IsGameAutoPaused)
			{
				// Restore pre-slow-mo speed before vanilla setPause() snapshots ::World.getSpeedMult() into LastWorldSpeedMult.
				::World.setSpeedMult(this.m.LastWorldSpeedMult);
			}
		}

		__original(_f);
	}}.setPause;

	q.setNormalTime = @(__original) { function setNormalTime( _force = false )
	{
		this.RF_cancelLookoutSlowMotion(true);
		__original(_force);
	}}.setNormalTime;

	q.setFastTime = @(__original) { function setFastTime( _force = false )
	{
		this.RF_cancelLookoutSlowMotion(true);
		__original(_force);
	}}.setFastTime;

	q.setVeryFastTime = @(__original) { function setVeryFastTime( _force = false )
	{
		this.RF_cancelLookoutSlowMotion(true);
		__original(_force);
	}}.setVeryFastTime;

	q.onHide = @(__original) { function onHide()
	{
		this.m.RF_PendingLookoutAlert = null;
		this.RF_cancelLookoutSlowMotion(false);
		__original();
	}}.onHide;

	q.startNewCampaign = @(__original) { function startNewCampaign()
	{
		__original();
		this.setAutoPause(false);	// VanillaFix: Fix scenarios without intro event locking up the game
	}}.startNewCampaign;

	// Add functionality to allow using more vars in troop names e.g. for champions
	q.startScriptedCombat = @(__original) { function startScriptedCombat( _properties = null, _isPlayerInitiated = true, _isCombatantsVisible = true, _allowFormationPicking = true )
	{
		if (_properties != null)
		{
			foreach (entity in _properties.Entities)
			{
				if (("Name" in entity) && entity.Name != "")
					entity.Name = ::buildTextFromTemplate(entity.Name, ::Const.World.Common.RF_getTroopNameTemplateVars(entity));
			}
		}

		return __original(_properties, _isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking);
	}}.startScriptedCombat;

	q.onMouseInput = @(__original) { function onMouseInput( _mouse )
	{
		local ret = __original(_mouse);

		// Hook, in order to increase the interaction range with towns while on a caravan mission
		if (ret == false)	// If the original function wasn't able to process the mouseclick we try to do that with increased interaction range
		{
			if (!::MSU.isNull(this.m.EscortedEntity) && _mouse.getState() == 1 && !this.isInCameraMovementMode() && !this.m.WasInCameraMovementMode)
			{
				foreach (entity in ::World.getAllEntitiesAndOneLocationAtPos(::World.getCamera().screenToWorld(_mouse.getX(), _mouse.getY()), 1.0))
				{

					if (!::MSU.isKindOf(entity, "settlement")) continue;
					if (!entity.isEnterable()) continue;
					if (!entity.isAlliedWithPlayer()) continue;

					if (this.m.Player.getDistanceTo(entity) <= 200)		// Vanilla uses ::Const.World.CombatSettings.CombatPlayerDistance here which equals to 100 by default
					{
						this.enterLocation(entity);
						return true;
					}
				}
			}
		}

		return ret;
	}}.onMouseInput;
});
