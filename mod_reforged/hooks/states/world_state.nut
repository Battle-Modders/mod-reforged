::Reforged.HooksMod.hook("scripts/states/world_state", function(q) {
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

	q.showCombatDialog = @(__original) { function showCombatDialog( _isPlayerInitiated = true, _isCombatantsVisible = true, _allowFormationPicking = true, _properties = null, _pos = null )
	{
		// Mirror vanilla's condition for listing combatants; skip scripted combats (_properties != null) and blind ambushes
		local listEntities = _isCombatantsVisible && (_isPlayerInitiated || ::World.Assets.getOrigin().getID() == "scenario.rangers" || (::Const.World.TerrainTypeLineBattle[this.m.Player.getTile().Type] && ::World.getTime().IsDaytime));
		if (_properties != null || !listEntities)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		local pos = _pos != null ? _pos : this.m.Player.getPos();
		local scoutedData = this.RF_buildScoutedCombatDialogData(pos);
		if (scoutedData == null || scoutedData.Entities.len() == 0)
			return __original(_isPlayerInitiated, _isCombatantsVisible, _allowFormationPicking, _properties, _pos);

		// Temporarily wrap CombatDialog.show so vanilla showCombatDialog still handles all setup (pausing, image,
		// disengage rules, MenuStack), while substituting our scouted entities/banners and clearing vanilla's
		// "no idea what you are up against" fallback text. Always restore original_show even if __original throws.
		local dialog = this.m.CombatDialog;
		local original_show = dialog.show;
		local err = null;
		dialog.show = function( _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText = "Cancel" )
		{
			return original_show.call(this, scoutedData.Entities, scoutedData.AllyBanners, scoutedData.EnemyBanners, _allowDisengage, _allowFormationPicking, "", _image, _disengageText);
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

		local isValidCombatParty = @(_p) _p.isAlive() && !_p.isPlayerControlled() && _p.isAttackable() && _p.getFaction() != 0 && _p.getVisibilityMult() != 0.0;

		// Mirror vanilla's combat-party gathering: unique locations fight alone, and joining an ongoing combat doubles the pull radius
		local isAtUniqueLocation = false;
		foreach (party in parties)
		{
			if (!isValidCombatParty(party))
				continue;

			if (party.isLocation() && party.isLocationType(::Const.World.LocationType.Unique))
			{
				isAtUniqueLocation = true;
				break;
			}

			if (party.isInCombat())
			{
				parties = ::World.getAllEntitiesAtPos(_pos, ::Const.World.CombatSettings.CombatPlayerDistance * 2.0);
				break;
			}
		}

		// Filter to participating parties once, respecting unique-location isolation
		local activeParties = parties.filter(@(_, _p) isValidCombatParty(_p) && (!isAtUniqueLocation || (_p.isLocation() && _p.isLocationType(::Const.World.LocationType.Unique))));

		local hasScoutedHiddenLocation = false;
		foreach (party in activeParties)
		{
			if (party.isLocation() && !party.isAlliedWithPlayer() && !party.isShowingDefenders() && party.RF_isScoutingFactionRevealed())
			{
				hasScoutedHiddenLocation = true;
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

		foreach (party in activeParties)
		{
			if (party.isAlliedWithPlayer())
			{
				if (party.getTroops().len() != 0 && allyBanners.find(party.getBanner()) == null)
					allyBanners.push(party.getBanner());
				continue;
			}

			if (party.isLocation() && !party.isShowingDefenders())
			{
				party.RF_ensureDefenders();
				local faction = ::World.FactionManager.getFaction(party.getFaction());
				if (party.RF_isScoutingFactionRevealed() && faction != null)
				{
					local scouted = party.RF_getScoutedTroops();
					if (scouted.NumRevealed >= 1 && party.RF_hasFortifications())
						hasFortifications = true;

					if (party.getTroops().len() != 0 && enemyBanners.find(party.getBanner()) == null)
						enemyBanners.push(party.getBanner());

					champions.extend(scouted.Champions);
					foreach (g in scouted.EntityGroups)
						entityTypes[g.ID] += g.Count;

					if (scouted.NumRevealed == 0 || scouted.NumRevealed < scouted.TotalTypes)
					{
						unknownEntries.push({
							Name = party.RF_getUnknownGarrisonText(faction, scouted.NumRevealed, scouted.UnrevealedUnitCount, true),
							Icon = faction.RF_getScoutingIconName(),
							Overlay = null
						});
					}
				}
				else
				{
					unknownEntries.push({
						Name = "Unknown garrison",
						Icon = "player_01_orientation",
						Overlay = null
					});
				}
				continue;
			}

			if (party.isLocation() && party.RF_hasFortifications())
				hasFortifications = true;

			if (party.getTroops().len() != 0 && enemyBanners.find(party.getBanner()) == null)
				enemyBanners.push(party.getBanner());

			foreach (t in party.getTroops())
			{
				if (t.Script == "")
					continue;
				if (t.Variant != 0 && ::Const.DLC.Wildmen)
					champions.push(t);
				else
					++entityTypes[t.ID];
			}
		}

		if (hasFortifications)
			entities.push({ Name = "Fortifications", Icon = "palisade_01_orientation", Overlay = null });

		foreach (c in champions)
			entities.push({ Name = c.Name, Icon = ::Const.EntityIcon[c.ID], Overlay = "icons/miniboss.png" });

		foreach (id, count in entityTypes)
		{
			if (count > 0)
				entities.push({ Name = ::Reforged.Text.getEntityCountText(id, count), Icon = ::Const.EntityIcon[id], Overlay = null });
		}

		// WorldCombatDialog JS renders at most 7 rows (i <= 6); keep unknownEntries visible at the end if truncated
		local maxRows = 7;
		if (unknownEntries.len() != 0 && entities.len() + unknownEntries.len() > maxRows)
			entities = entities.slice(0, ::Math.max(0, maxRows - unknownEntries.len()));
		entities.extend(unknownEntries);

		return {
			Entities = entities,
			AllyBanners = allyBanners,
			EnemyBanners = enemyBanners
		};
	}}.RF_buildScoutedCombatDialogData;
});
