::Reforged.HooksMod.hook("scripts/states/world_state", function(q) {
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
