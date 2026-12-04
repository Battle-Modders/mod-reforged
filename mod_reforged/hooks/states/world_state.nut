::Reforged.HooksMod.hook("scripts/states/world_state", function(q) {
	// Transient context populated only while showCombatDialog() runs for a scouted hidden-defender location.
	// Coordinates with location.nut hooks (isShowingDefenders, onBeforeCombatStarted, getTroops) so vanilla's
	// showCombatDialog handles party gathering, troop merging, and formatting while only exposing scouted intel.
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

	// Intercepts vanilla showCombatDialog when a scouted hidden-defender location is involved so the dialog
	// displays revealed scouting intel instead of vanilla's generic "no idea what you'll be facing" screen.
	q.showCombatDialog = @(__original) { function showCombatDialog( _isPlayerInitiated = true, _isCombatantsVisible = true, _allowFormationPicking = true, _properties = null, _pos = null )
	{
		if (_properties != null)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		local pos = _pos != null ? _pos : this.m.Player.getPos();

		// Mirror vanilla's exact participant selection (unique-location isolation and ongoing-combat radius expansion)
		// so scouting interception only activates when a scouted hidden location will actually enter the party loop.
		local parties = ::World.getAllEntitiesAtPos(pos, ::Const.World.CombatSettings.CombatPlayerDistance);
		local isAtUniqueLocation = false;
		foreach (e in parties)
		{
			if (!e.isAlive() || e.isPlayerControlled())
				continue;

			if (!e.isAttackable() || e.getFaction() == 0 || e.getVisibilityMult() == 0.0)
				continue;

			if (e.isLocation() && e.isLocationType(::Const.World.LocationType.Unique))
			{
				isAtUniqueLocation = true;
				break;
			}

			if (e.isInCombat())
			{
				parties = ::World.getAllEntitiesAtPos(pos, ::Const.World.CombatSettings.CombatPlayerDistance * 2.0);
				break;
			}
		}

		local hasScoutedHiddenLocation = false;
		foreach (e in parties)
		{
			if (!e.isAlive() || e.isPlayerControlled())
				continue;

			if (!e.isAttackable() || e.getFaction() == 0 || e.getVisibilityMult() == 0.0)
				continue;

			if (isAtUniqueLocation && (!e.isLocation() || !e.isLocationType(::Const.World.LocationType.Unique)))
				continue;

			if (e.isLocation() && !e.isAlliedWithPlayer() && !e.isShowingDefenders() && e.RF_isScoutingFactionRevealed())
			{
				hasScoutedHiddenLocation = true;
				break;
			}
		}

		if (!hasScoutedHiddenLocation)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		// Shared state between this hook and location.nut while vanilla showCombatDialog runs:
		//   HasScoutedLocation:       true once at least one scouted hidden location actually enters vanilla's party loop
		//   HasVisibleFortifications: true if any visible location or >=1-type-revealed scouted location has fortifications
		//   BeforeCombatDepth:        re-entrancy depth while onBeforeCombatStarted() runs so getTroops() stays authoritative
		//   ScoutedTroops:            map of location ID -> revealed troop stubs returned by location.getTroops()
		//   EnemyBanners:             banners of scouted locations (fallback in case defenders spawned after vanilla's banner check)
		//   UnknownEntries:           formatted rows for unrevealed troops/garrisons, appended in CombatDialog.show
		local ctx = {
			HasScoutedLocation = false,
			HasVisibleFortifications = false,
			BeforeCombatDepth = 0,
			ScoutedTroops = {},
			EnemyBanners = [],
			UnknownEntries = []
		};
		this.m.RF_CombatDialogScouting = ctx;

		// Temporarily wrap CombatDialog.show to post-process vanilla's assembled rows and banners.
		// Both dialog.show and RF_CombatDialogScouting are always restored below even if __original throws.
		local dialog = this.m.CombatDialog;
		local original_show = dialog.show;
		local err = null;
		dialog.show = function( _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText = "Cancel" )
		{
			// If _text is non-empty, vanilla hid combatants (e.g. blind ambush or _isCombatantsVisible == false)
			if (!ctx.HasScoutedLocation || _text != "")
				return original_show.call(this, _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText);

			// Strip sentinel rows used to prevent vanilla's entities.len() == 0 banner wipe when NumRevealed == 0,
			// and reconcile the Fortifications row (vanilla's loop 1 can falsely add it for 0%-garrison locations
			// or miss it when an ongoing combat breaks loop 1 early).
			local entities = _entities.filter(@(_, _e) _e.Name != "__RF_SENTINEL__" && (ctx.HasVisibleFortifications || _e.Name != "Fortifications"));
			if (ctx.HasVisibleFortifications && (entities.len() == 0 || entities[0].Name != "Fortifications"))
				entities.insert(0, { Name = "Fortifications", Icon = "palisade_01_orientation", Overlay = null });

			// WorldCombatDialog JS renders at most 7 rows (i <= 6); keep UnknownEntries visible at the end if truncated
			if (ctx.UnknownEntries.len() != 0)
			{
				local maxRows = 7;
				if (entities.len() + ctx.UnknownEntries.len() > maxRows)
					entities = entities.slice(0, ::Math.max(0, maxRows - ctx.UnknownEntries.len()));
				entities.extend(ctx.UnknownEntries);
			}

			local enemyBanners = clone _enemyBanners;
			foreach (b in ctx.EnemyBanners)
			{
				if (enemyBanners.find(b) == null)
					enemyBanners.push(b);
			}

			return original_show.call(this, entities, _allyBanners, enemyBanners, _allowDisengage, _allowFormationPicking, "", _image, _disengageText);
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
