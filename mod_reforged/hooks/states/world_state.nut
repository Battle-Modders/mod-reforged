::Reforged.HooksMod.hook("scripts/states/world_state", function(q) {
	// The entity that the player attacked or entered, or that attacked the player. Weak reference or null.
	// Vanilla's LastEnteredLocation can't be used for this because it isn't updated when a party is fought.
	q.m.RF_CombatTarget <- null;

	// The locations chosen for the combat dialog, see RF_chooseCombatLocations(). Only set while the dialog is open.
	q.m.RF_CombatChoice <- null;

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

	// The enter events of some unique locations start the combat without calling onEnteringCombatWithPlayer()
	q.enterLocation = @(__original) { function enterLocation( _location )
	{
		local oldTarget = this.m.RF_CombatTarget;
		this.m.RF_CombatTarget = ::MSU.asWeakTableRef(_location);
		local ret = __original(_location);
		// Vanilla refuses to enter while e.g. a combat dialog is open, but a pending auto-enter retries every frame
		if (ret == false)
			this.m.RF_CombatTarget = oldTarget;
		return ret;
	}}.enterLocation;

	// Also reset when the combat dialog closes, see world_combat_dialog.hide(). Some scripted combats don't open it.
	q.onCombatFinished = @(__original) { function onCombatFinished()
	{
		this.m.RF_CombatTarget = null;
		this.m.RF_CombatChoice = null;
		return __original();
	}}.onCombatFinished;

	// VanillaFix: Vanilla lets every location near a combat join it, and a nearby unique location (e.g. Black Monolith)
	// replaces the party that the player is actually fighting. Now:
	// - At most one location joins a combat: the nearest one that isn't unique.
	// - A unique location only joins when the player attacks it directly, and then nothing else joins.
	// Vanilla gathers the combatants with ::World.getAllEntitiesAtPos(), both here and in getLocalCombatProperties(),
	// so we filter its result while vanilla does that.
	// Vanilla gathers them again when the player engages. A location without defenders has forfeited and died by then,
	// so we keep the choice while the dialog is open. Otherwise a location that the dialog didn't list would join instead.
	q.showCombatDialog = @(__original) { function showCombatDialog( _isPlayerInitiated = true, _isCombatantsVisible = true, _allowFormationPicking = true, _properties = null, _pos = null )
	{
		if (_properties != null)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		if (_pos == null)
			_pos = this.m.Player.getPos();

		this.m.RF_CombatChoice = this.RF_chooseCombatLocations(_pos);
		local ret = this.RF_callWithCombatFilter(_pos, @() __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos));
		// Vanilla doesn't open the dialog if there are no opponents
		if (this.m.EngageCombatPos == null)
			this.m.RF_CombatChoice = null;

		return ret;
	}}.showCombatDialog;

	// VanillaFix: See showCombatDialog()
	q.getLocalCombatProperties = @(__original) { function getLocalCombatProperties( _pos, _ignoreNoEnemies = false )
	{
		return this.RF_callWithCombatFilter(_pos, @() __original(_pos, _ignoreNoEnemies));
	}}.getLocalCombatProperties;

	// VanillaFix: Vanilla gets stuck in the loading screen if there is nobody to fight, e.g. at a camp that a contract emptied.
	// Close the dialog instead and let the undefended location forfeit, as it does in vanilla when a combat starts.
	q.combat_dialog_module_onEngagePressed = @(__original) { function combat_dialog_module_onEngagePressed()
	{
		// Scripted combats bring their own combatants
		if (this.m.CombatProperties != null)
			return __original();

		// The normal radius is enough, because vanilla only uses the larger one if there is a party in the normal one
		local pos = this.m.EngageCombatPos;
		local combatants = this.RF_callWithCombatFilter(pos, @() ::World.getAllEntitiesAtPos(pos, ::Const.World.CombatSettings.CombatPlayerDistance));
		combatants = combatants.filter(@(_, _e) !_e.isPlayerControlled() && _e.RF_canJoinCombat());
		foreach (entity in combatants)
		{
			if (!entity.isLocation() || entity.RF_hasDefenders())
				return __original();
		}

		// Forfeit after closing the dialog, because events can't be shown while it is open
		if (this.m.MenuStack.pop())
		{
			foreach (location in combatants)
				location.onBeforeCombatStarted();
		}
	}}.combat_dialog_module_onEngagePressed;

	// The fields are weak references, or null if there is no such location. A chosen location that has died since still
	// counts as chosen, so compare the fields with null instead of using ::MSU.isNull().
	// Nearest is filled in when the combatants are gathered.
	q.RF_chooseCombatLocations <- { function RF_chooseCombatLocations( _pos )
	{
		local unique = this.RF_getAttackedUniqueLocation(_pos);
		return {
			Unique = unique == null ? null : ::MSU.asWeakTableRef(unique),
			Nearest = null
		};
	}}.RF_chooseCombatLocations;

	// Calls _func while we change ::World.getAllEntitiesAtPos() to leave out the entities that may not join a combat at _pos
	q.RF_callWithCombatFilter <- { function RF_callWithCombatFilter( _pos, _func )
	{
		local state = this;
		// Kept between queries, because vanilla repeats the query with a larger radius if there is an ongoing battle
		local choice = this.m.RF_CombatChoice != null ? this.m.RF_CombatChoice : this.RF_chooseCombatLocations(_pos);

		local original_getAllEntitiesAtPos = ::World.getAllEntitiesAtPos;
		::World.getAllEntitiesAtPos = function( _queryPos, _radius )
		{
			local entities = original_getAllEntitiesAtPos.call(::World, _queryPos, _radius);
			// Leave unrelated queries alone, e.g. from callbacks
			if (_queryPos.X != _pos.X || _queryPos.Y != _pos.Y)
				return entities;

			if (choice.Unique != null)
				return entities.filter(@(_, _e) _e.isPlayerControlled() || ::MSU.isEqual(_e, choice.Unique));

			if (choice.Nearest == null)
			{
				local nearest = state.RF_getNearestCombatLocation(entities, _pos);
				if (nearest != null)
					choice.Nearest = ::MSU.asWeakTableRef(nearest);
			}

			return entities.filter(@(_, _e) !_e.isLocation() || !_e.RF_canJoinCombat() || ::MSU.isEqual(_e, choice.Nearest));
		};

		local ret = _func();

		::World.getAllEntitiesAtPos = original_getAllEntitiesAtPos;

		return ret;
	}}.RF_callWithCombatFilter;

	// The unique location that the player is attacking at _pos, or null
	q.RF_getAttackedUniqueLocation <- { function RF_getAttackedUniqueLocation( _pos )
	{
		if (::MSU.isNull(this.m.RF_CombatTarget))
			return null;

		local target = this.m.RF_CombatTarget.get();
		if (!target.isLocation() || !target.isLocationType(::Const.World.LocationType.Unique) || !target.RF_canJoinCombat())
			return null;

		foreach (entity in ::World.getAllEntitiesAtPos(_pos, ::Const.World.CombatSettings.CombatPlayerDistance))
		{
			if (::MSU.isEqual(entity, target))
				return target;
		}

		return null;
	}}.RF_getAttackedUniqueLocation;

	// Locations without defenders (e.g. a town that a contract made attackable) only count if there is no other, so they
	// don't keep a real camp out of the combat. The location that the player entered always counts, otherwise a camp on the
	// next tile would replace it.
	// Then compares the tile distance first: the player enters a location from anywhere on its tile, so at the edge of the tile
	// a location on the next tile could otherwise be nearer than the entered one.
	q.RF_getNearestCombatLocation <- { function RF_getNearestCombatLocation( _entities, _pos )
	{
		local tile = ::World.getTile(::World.worldToTile(_pos));
		local ret = null;
		local bestHasDefenders = false;
		local bestTileDistance = 0;
		local bestDistance = 0;

		foreach (entity in _entities)
		{
			if (!entity.isLocation() || entity.isLocationType(::Const.World.LocationType.Unique) || !entity.RF_canJoinCombat())
				continue;

			local hasDefenders = entity.RF_hasDefenders() || ::MSU.isEqual(entity, this.m.RF_CombatTarget);
			if (ret != null && bestHasDefenders && !hasDefenders)
				continue;

			local tileDistance = tile.getDistanceTo(entity.getTile());
			local distance = ::getVecDistance(_pos, entity.getPos());
			if (ret == null || hasDefenders != bestHasDefenders || tileDistance < bestTileDistance || (tileDistance == bestTileDistance && distance < bestDistance))
			{
				ret = entity;
				bestHasDefenders = hasDefenders;
				bestTileDistance = tileDistance;
				bestDistance = distance;
			}
		}

		return ret;
	}}.RF_getNearestCombatLocation;

	q.showCombatDialog = @(__original) { function showCombatDialog( _isPlayerInitiated = true, _isCombatantsVisible = true, _allowFormationPicking = true, _properties = null, _pos = null )
	{
		local listEntities = _isCombatantsVisible && (_isPlayerInitiated || ::World.Assets.getOrigin().getID() == "scenario.rangers" || (::Const.World.TerrainTypeLineBattle[this.m.Player.getTile().Type] && ::World.getTime().IsDaytime));
		if (_properties != null || !listEntities)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		local pos = _pos != null ? _pos : this.m.Player.getPos();
		local scoutedData = this.RF_buildScoutedCombatDialogData(pos);
		if (scoutedData == null || scoutedData.Entities.len() == 0)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		local dialog = this.m.CombatDialog;
		local origShow = dialog.show;
		local err = null;
		dialog.show = function( _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText = "Cancel" )
		{
			return origShow.call(this, scoutedData.Entities, scoutedData.AllyBanners, scoutedData.EnemyBanners, _allowDisengage, _allowFormationPicking, "", _image, _disengageText);
		};

		try
		{
			__original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);
		}
		catch (_e)
		{
			err = _e;
		}

		dialog.show = origShow;
		if (err != null)
			throw err;
	}}.showCombatDialog;

	// Builds combat dialog entities and banners when at least one hidden-defender location at _pos has been scouted.
	// Returns null if no scouted hidden-defender location is involved so vanilla showCombatDialog runs unchanged.
	q.RF_buildScoutedCombatDialogData <- { function RF_buildScoutedCombatDialogData( _pos )
	{
		local parties = ::World.getAllEntitiesAtPos(_pos, ::Const.World.CombatSettings.CombatPlayerDistance);
		if (parties.len() <= 1)
			return null;

		local isAtUniqueLocation = false;
		local hasScoutedHiddenLocation = false;
		foreach (party in parties)
		{
			if (!party.isAlive() || party.isPlayerControlled())
				continue;
			if (!party.isAttackable() || party.getFaction() == 0 || party.getVisibilityMult() == 0.0)
				continue;

			if (party.isLocation() && !party.isAlliedWithPlayer() && !party.isShowingDefenders() && party.RF_isScoutingFactionRevealed())
				hasScoutedHiddenLocation = true;

			if (party.isLocation() && party.isLocationType(::Const.World.LocationType.Unique))
			{
				isAtUniqueLocation = true;
				break;
			}

			if (party.isInCombat())
			{
				parties = ::World.getAllEntitiesAtPos(_pos, ::Const.World.CombatSettings.CombatPlayerDistance * 2.0);
				foreach (p in parties)
				{
					if (p.isAlive() && !p.isPlayerControlled() && p.isAttackable() && p.getFaction() != 0 && p.getVisibilityMult() != 0.0
						&& p.isLocation() && !p.isAlliedWithPlayer() && !p.isShowingDefenders() && p.RF_isScoutingFactionRevealed())
					{
						hasScoutedHiddenLocation = true;
						break;
					}
				}
				break;
			}
		}

		if (!hasScoutedHiddenLocation)
			return null;

		local entities = [];
		local allyBanners = [::World.Assets.getBanner()];
		local enemyBanners = [];
		local champions = [];
		local entityTypes = array(::Const.EntityType.len(), 0);
		local unknownEntries = [];
		local hasFortifications = false;

		foreach (party in parties)
		{
			if (!party.isAlive() || party.isPlayerControlled())
				continue;
			if (!party.isAttackable() || party.getFaction() == 0 || party.getVisibilityMult() == 0.0)
				continue;
			if (isAtUniqueLocation && (!party.isLocation() || !party.isLocationType(::Const.World.LocationType.Unique)))
				continue;

			if (party.isAlliedWithPlayer())
			{
				if (party.getTroops().len() != 0 && allyBanners.find(party.getBanner()) == null)
					allyBanners.push(party.getBanner());
				continue;
			}

			if (party.isLocation() && !party.isShowingDefenders())
			{
				// Ensure defenders exist without re-triggering unique locations' onBeforeCombatStarted troop recovery
				if (party.m.IsSpawningDefenders && party.m.DefenderSpawnList != null && party.m.Resources != 0)
				{
					if (!(party.m.Troops.len() != 0 && party.m.DefenderSpawnDay != 0 && ::World.getTime().Days - party.m.DefenderSpawnDay < 10))
					{
						party.createDefenders();
					}
				}

				local scouting = party.RF_getCombatDialogScoutingData();
				if (scouting.IsFactionRevealed)
				{
					if (scouting.ShowFortifications && !hasFortifications && party.getCombatLocation().Template[0] != null && party.getCombatLocation().Fortification != 0 && !party.getCombatLocation().ForceLineBattle)
					{
						hasFortifications = true;
					}

					if (party.getTroops().len() != 0 && enemyBanners.find(party.getBanner()) == null)
						enemyBanners.push(party.getBanner());

					champions.extend(scouting.RevealedChampions);
					foreach (id, count in scouting.RevealedEntityCounts)
					{
						entityTypes[id] += count;
					}

					if (scouting.UnknownEntry != null)
						unknownEntries.push(scouting.UnknownEntry);
				}
				else
				{
					unknownEntries.push({
						Name = format("<span style=\"color:%s\">Unknown garrison</span>", ::Const.UI.Color.NegativeValue),
						Icon = "player_01_orientation",
						Overlay = null
					});
				}
				continue;
			}

			if (party.isLocation() && !hasFortifications && party.getCombatLocation().Template[0] != null && party.getCombatLocation().Fortification != 0 && !party.getCombatLocation().ForceLineBattle)
			{
				hasFortifications = true;
			}

			if (party.getTroops().len() != 0 && enemyBanners.find(party.getBanner()) == null)
				enemyBanners.push(party.getBanner());

			foreach (t in party.getTroops())
			{
				if (t.Script != "")
				{
					if (t.Variant != 0 && ::Const.DLC.Wildmen)
						champions.push(t);
					else
						++entityTypes[t.ID];
				}
			}
		}

		if (hasFortifications)
		{
			entities.push({
				Name = "Fortifications",
				Icon = "palisade_01_orientation",
				Overlay = null
			});
		}

		foreach (c in champions)
		{
			entities.push({
				Name = c.Name,
				Icon = ::Const.EntityIcon[c.ID],
				Overlay = "icons/miniboss.png"
			});
		}

		foreach (i, count in entityTypes)
		{
			if (count <= 0)
				continue;

			if (count == 1)
			{
				entities.push({
					Name = ::Const.Strings.getArticleCapitalized(::Const.Strings.EntityName[i]) + ::removeFromBeginningOfText("The ", ::Const.Strings.EntityName[i]),
					Icon = ::Const.EntityIcon[i],
					Overlay = null
				});
			}
			else
			{
				local num = ::Const.Strings.EngageEnemyNumbers[::Math.max(0, ::Math.floor(::Math.minf(1.0, count / 14.0) * (::Const.Strings.EngageEnemyNumbers.len() - 1)))];
				entities.push({
					Name = num + " " + ::Const.Strings.EntityNamePlural[i],
					Icon = ::Const.EntityIcon[i],
					Overlay = null
				});
			}
		}

		// WorldCombatDialog JS renders at most 7 rows (i <= 6); keep unknownEntries visible at the end if truncated
		local maxRows = 7;
		if (unknownEntries.len() != 0 && entities.len() + unknownEntries.len() > maxRows)
		{
			local keepRevealed = ::Math.max(0, maxRows - unknownEntries.len());
			entities = entities.slice(0, keepRevealed);
		}
		entities.extend(unknownEntries);

		return {
			Entities = entities,
			AllyBanners = allyBanners,
			EnemyBanners = enemyBanners
		};
	}}.RF_buildScoutedCombatDialogData;
});
