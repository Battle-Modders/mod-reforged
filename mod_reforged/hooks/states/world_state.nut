::Reforged.HooksMod.hook("scripts/states/world_state", function(q) {
	// Set only while showCombatDialog() runs: { Location = the joining location that hides its defenders, or null,
	// IsScouted = whether its faction was scouted }.
	// One is enough because at most one location joins a combat (see the VanillaFix below).
	// The location hooks (isShowingDefenders, getTroops, getCombatLocation, onBeforeCombatStarted) use it so vanilla's showCombatDialog
	// gathers, merges and formats the troops while only seeing what was scouted.
	q.m.RF_CombatDialogScouting <- null;

	q.onUpdate = @(__original) { function onUpdate()
	{
		__original();
		::Reforged.ScoutingOverlay.onFrame();
	}}.onUpdate;

	q.onHide = @(__original) { function onHide()
	{
		// Clear overlay bars when leaving the world map (e.g. entering tactical combat or main menu)
		::Reforged.ScoutingOverlay.clear();
		__original();
	}}.onHide;

	q.onFinish = @(__original) { function onFinish()
	{
		// Reset cached overlay state when tearing down the campaign world
		::Reforged.ScoutingOverlay.reset();
		__original();
	}}.onFinish;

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

	// Lets vanilla list the scouted troops of a location that hides its defenders instead of showing
	// "You can't make out who you'll be facing", and adds a row for what the player doesn't know about it.
	// See the location hooks for how the context is used.
	q.showCombatDialog = @(__original) { function showCombatDialog( _isPlayerInitiated = true, _isCombatantsVisible = true, _allowFormationPicking = true, _properties = null, _pos = null )
	{
		if (_properties != null)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		local ctx = { Location = null, IsScouted = false };
		this.m.RF_CombatDialogScouting = ctx;

		// Temporarily wrap this dialog's show() so the rows are fixed up before anything else sees them,
		// including other mods' hooks on world_combat_dialog.show(). Restored below even if __original throws.
		local dialog = this.m.CombatDialog;
		local original_show = dialog.show;
		local err = null;
		dialog.show = function( _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText = "Cancel" )
		{
			// A non-empty _text means vanilla hid the combatants (e.g. an ambush), so there is nothing to add
			if (ctx.Location == null || _text != "")
				return original_show.call(this, _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText);

			// Drop the placeholder row of a location without revealed troops (see location.getTroops())
			local entities = _entities.filter(@(_, _e) _e.Name != "__RF_SENTINEL__");

			local lastRow = ctx.Location.RF_getCombatDialogUnknownRow(ctx.IsScouted);

			// WorldCombatDialog JS renders at most 7 rows and silently drops the rest, so name the dropped ones in the last row
			local numOther = entities.len() - 6;
			if (numOther > (lastRow == null ? 1 : 0))
			{
				entities = entities.slice(0, 6);
				local text = numOther + " other enemy type" + (numOther == 1 ? "" : "s");
				if (lastRow == null)
				{
					lastRow = { Name = text, Icon = "player_01_orientation", Overlay = null };
				}
				else
				{
					lastRow.Name += " and " + text;
				}
			}

			if (lastRow != null)
				entities.push(lastRow);

			return original_show.call(this, entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText);
		};

		try
		{
			__original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);
		}
		catch (_e)
		{
			err = _e;
		}

		dialog.show = original_show;
		this.m.RF_CombatDialogScouting = null;
		if (err != null)
			throw err;
	}}.showCombatDialog;
});
