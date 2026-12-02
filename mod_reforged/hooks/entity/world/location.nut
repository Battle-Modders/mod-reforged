::Reforged.HooksMod.hook("scripts/entity/world/location", function(q) {
	q.m.RF_LastDefenderSpawnList <- null;

	q.setBanner = @(__original) { function setBanner( _banner )
	{
		__original(_banner);
		this.adjustBannerOffset();
	}}.setBanner;

	q.onAfterInit = @(__original) { function onAfterInit()
	{
		__original();
		this.adjustBannerOffset();	// onAfterInit is called before deserialization, so this will only affect newly created locations
	}}.onAfterInit;

	q.onDeserialize = @(__original) { function onDeserialize(_in)
	{
		__original(_in);
		this.adjustBannerOffset();	// onAfterInit is called before deserialization, so we need this adjustment to catch all deserialized locations too
		this.m.RF_LastDefenderSpawnList = this.m.DefenderSpawnList;
	}}.onDeserialize;

	// Always show defenders when dev spawns info is turned on.
	q.isShowingDefenders = @(__original) { function isShowingDefenders()
	{
		return ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo").getValue() ? true : __original();
	}}.isShowingDefenders;

	q.createDefenders = @(__original) { function createDefenders()
	{
		local hadTroops = this.m.Troops.len() != 0;
		local spawnListChanged = this.m.RF_LastDefenderSpawnList != null && this.m.RF_LastDefenderSpawnList != this.m.DefenderSpawnList;
		__original();
		this.m.RF_LastDefenderSpawnList = this.m.DefenderSpawnList;

		if (hadTroops && (!this.RF_isPlayerNearby() || spawnListChanged))
		{
			this.RF_resetGarrisonScouting();
		}
	}}.createDefenders;

	q.setFaction = @(__original) { function setFaction( _f )
	{
		local oldFaction = this.getFaction();
		__original(_f);
		if (_f != oldFaction)
		{
			this.RF_resetScouting();
		}
	}}.setFaction;

	q.clearTroops = @(__original) { function clearTroops()
	{
		__original();
		this.RF_resetGarrisonScouting();
	}}.clearTroops;

	q.onCombatWon = @(__original) { function onCombatWon()
	{
		__original();
		if (this.m.IsDespawningDefenders)
		{
			this.RF_resetGarrisonScouting();
		}
	}}.onCombatWon;

	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret = __original();
		if (!this.RF_isScoutable())
			return ret;

		local faction = ::World.FactionManager.getFaction(this.getFaction());
		local factionScore = this.RF_getScoutingScoreFaction();
		local garrisonScore = this.RF_getScoutingScoreGarrison();
		local isFactionRevealed = this.RF_isScoutingFactionRevealed();

		local garrisonEntries = [];
		local numRevealed = 0;

		if (!isFactionRevealed || faction == null)
		{
			garrisonEntries.push({
				id = 20,
				type = "text",
				icon = "ui/orientation/player_01_orientation.png",
				text = "Unknown garrison"
			});
		}
		else
		{
			local scouted = this.RF_getScoutedTroopComposition();
			numRevealed = scouted.NumRevealed;

			if (numRevealed == 0)
			{
				garrisonEntries.push({
					id = 20,
					type = "text",
					icon = faction.RF_getScoutingIcon(),
					text = ::MSU.Text.colorNegative("Unknown garrison") + " of " + faction.RF_getScoutingName()
				});
			}
			else
			{
				garrisonEntries.extend(scouted.Entries);
				if (numRevealed < scouted.TotalTypes)
				{
					garrisonEntries.push({
						id = 20,
						type = "text",
						icon = faction.RF_getScoutingIcon(),
						text = this.RF_getUnknownUnitsText(faction, scouted.UnrevealedUnitCount)
					});
				}
			}
		}

		local replaced = false;
		foreach (i, entry in ret)
		{
			if (entry.id == 20 && entry.type == "text" && entry.text == "Unknown garrison")
			{
				ret.remove(i);
				for (local j = garrisonEntries.len() - 1; j >= 0; j--)
				{
					ret.insert(i, garrisonEntries[j]);
				}
				replaced = true;
				break;
			}
		}

		if (!replaced)
		{
			ret.extend(garrisonEntries);
		}

		// Reveal fortifications along with the first unit's revelation
		if (isFactionRevealed && numRevealed >= 1 && this.getCombatLocation().Template[0] != null && this.getCombatLocation().Fortification != 0 && !this.getCombatLocation().ForceLineBattle)
		{
			ret.push({
				id = 20,
				type = "hint",
				icon = "ui/orientation/palisade_01_orientation.png",
				text = "This location has fortifications"
			});
		}

		local isCampingNearby = ::World.Assets.isCamping() && this.RF_isPlayerNearby();
		local hasProgress = factionScore > 0.0 || garrisonScore > 0.0;
		local scoutingEntry = {
			id = 22,
			type = "hint",
			icon = "ui/icons/vision.png",
			text = garrisonScore >= 100.0 ? "Scouted" : (isCampingNearby ? "Scouting" : "Camp nearby to scout the garrison")
		};

		if (isCampingNearby || hasProgress)
		{
			scoutingEntry.children <- [
				{
					id = 23,
					type = "hint",
					icon = "ui/orientation/player_01_orientation.png",
					text = format("Faction: %i%%", ::Math.floor(factionScore).tointeger())
				},
				{
					id = 24,
					type = "hint",
					icon = "ui/orientation/player_01_orientation.png",
					text = format("Garrison: %i%%", ::Math.floor(garrisonScore).tointeger())
				}
			];
		}

		ret.push(scoutingEntry);

		return ret;
	}}.getTooltip;

// New Functions
	// Whether this location has defenders or vanilla's onBeforeCombatStarted() would spawn some
	q.RF_hasDefenders <- { function RF_hasDefenders()
	{
		return this.m.Troops.len() != 0 || (this.m.IsSpawningDefenders && this.m.DefenderSpawnList != null && this.m.Resources != 0);
	}}.RF_hasDefenders;

	q.adjustBannerOffset <- { function adjustBannerOffset()	// This has to be called everytime that a brush for the banner sprite is set because that will reset the previous offset
	{
		if (this.hasSprite("location_banner"))
		{
			this.getSprite("location_banner").setOffset(::createVec(0, ::Reforged.Config.UI.WorldBannerYOffset));
		}
	}}.adjustBannerOffset;

	q.RF_isScoutable <- { function RF_isScoutable()
	{
		if (!this.isAlive() || !this.isDiscovered() || this.isAlliedWithPlayer() || this.isShowingDefenders())
			return false;

		return this.m.Troops.len() != 0 || (this.m.IsSpawningDefenders && this.m.DefenderSpawnList != null && this.m.Resources != 0);
	}}.RF_isScoutable;

	q.RF_isPlayerNearby <- { function RF_isPlayerNearby()
	{
		if (!("State" in ::World) || ::MSU.isNull(::World.State) || ::MSU.isNull(::World.State.getPlayer()))
			return false;

		return this.getTile().getDistanceTo(::World.State.getPlayer().getTile()) <= ::Reforged.Config.Scouting.MaxTileDistance;
	}}.RF_isPlayerNearby;

	q.RF_getScoutingScoreFaction <- { function RF_getScoutingScoreFaction()
	{
		return this.m.Flags != null ? this.m.Flags.getAsFloat("RF_ScoutingScoreFaction") : 0.0;
	}}.RF_getScoutingScoreFaction;

	q.RF_getScoutingScoreGarrison <- { function RF_getScoutingScoreGarrison()
	{
		return this.m.Flags != null ? this.m.Flags.getAsFloat("RF_ScoutingScoreGarrison") : 0.0;
	}}.RF_getScoutingScoreGarrison;

	q.RF_isScoutingFactionRevealed <- { function RF_isScoutingFactionRevealed()
	{
		if (this.m.Flags == null)
			return false;

		return this.m.Flags.get("RF_ScoutingFactionRevealed") == true || this.RF_getScoutingScoreFaction() >= 100.0;
	}}.RF_isScoutingFactionRevealed;

	q.RF_resetGarrisonScouting <- { function RF_resetGarrisonScouting()
	{
		if (this.m.Flags == null)
			return;

		this.m.Flags.remove("RF_ScoutingScoreGarrison");
	}}.RF_resetGarrisonScouting;

	q.RF_resetScouting <- { function RF_resetScouting()
	{
		if (this.m.Flags == null)
			return;

		this.m.Flags.remove("RF_ScoutingScoreFaction");
		this.m.Flags.remove("RF_ScoutingScoreGarrison");
		this.m.Flags.remove("RF_ScoutingFactionRevealed");
	}}.RF_resetScouting;

	q.RF_updateScouting <- { function RF_updateScouting( _dtSeconds, _isCamping, _speedMult )
	{
		if (_dtSeconds <= 0.0 || this.m.Flags == null)
			return;

		local cfg = ::Reforged.Config.Scouting;
		local secondsPerHour = ::World.getTime().SecondsPerHour.tofloat();
		if (secondsPerHour <= 0.0)
			return;

		local flags = this.m.Flags;
		local factionScore = flags.getAsFloat("RF_ScoutingScoreFaction");
		local garrisonScore = flags.getAsFloat("RF_ScoutingScoreGarrison");

		local isScoutable = this.RF_isScoutable();
		local isNearby = isScoutable && this.RF_isPlayerNearby();

		if (isNearby)
		{
			if (!_isCamping)
				return;

			local remainingSeconds = _dtSeconds * _speedMult;

			if (factionScore < 100.0)
			{
				local factionDurationSeconds = cfg.FactionDurationHours * secondsPerHour;
				local ratePerSecond = 100.0 / factionDurationSeconds;
				local neededSeconds = (100.0 - factionScore) / ratePerSecond;

				if (remainingSeconds >= neededSeconds)
				{
					factionScore = 100.0;
					remainingSeconds -= neededSeconds;
					flags.set("RF_ScoutingFactionRevealed", true);
				}
				else
				{
					factionScore += remainingSeconds * ratePerSecond;
					remainingSeconds = 0.0;
				}
				flags.set("RF_ScoutingScoreFaction", factionScore);
			}

			if (factionScore >= 100.0 && garrisonScore < 100.0 && remainingSeconds > 0.0)
			{
				if (flags.get("RF_ScoutingFactionRevealed") != true)
					flags.set("RF_ScoutingFactionRevealed", true);

				local k = cfg.GarrisonCurveSteepness;
				local garrisonDurationSeconds = cfg.GarrisonDurationHours * secondsPerHour;
				local u = (::Math.pow(1.0 + k, garrisonScore / 100.0) - 1.0) / k;
				local uNew = ::Math.minf(1.0, u + remainingSeconds / garrisonDurationSeconds);

				if (uNew >= 1.0)
				{
					garrisonScore = 100.0;
				}
				else
				{
					garrisonScore = ::Math.minf(100.0, 100.0 * ::log(1.0 + k * uNew) / ::log(1.0 + k));
				}
				flags.set("RF_ScoutingScoreGarrison", garrisonScore);
			}
		}
		else
		{
			if (garrisonScore <= 0.0 && factionScore <= 0.0)
			{
				if (flags.has("RF_ScoutingFactionRevealed"))
					flags.remove("RF_ScoutingFactionRevealed");
				return;
			}

			local remainingSeconds = _dtSeconds;

			if (garrisonScore > 0.0)
			{
				local garrisonDecayDurationSeconds = cfg.GarrisonDecayDurationHours * secondsPerHour;
				local decayRate = 100.0 / garrisonDecayDurationSeconds;
				local timeToZero = garrisonScore / decayRate;

				if (remainingSeconds >= timeToZero)
				{
					garrisonScore = 0.0;
					remainingSeconds -= timeToZero;
					flags.remove("RF_ScoutingScoreGarrison");
				}
				else
				{
					garrisonScore -= remainingSeconds * decayRate;
					remainingSeconds = 0.0;
					flags.set("RF_ScoutingScoreGarrison", garrisonScore);
				}
			}

			if (garrisonScore <= 0.0 && factionScore > 0.0 && remainingSeconds > 0.0)
			{
				local factionDecayDurationSeconds = cfg.FactionDecayDurationHours * secondsPerHour;
				local decayRate = 100.0 / factionDecayDurationSeconds;
				local timeToZero = factionScore / decayRate;

				if (remainingSeconds >= timeToZero)
				{
					factionScore = 0.0;
					flags.remove("RF_ScoutingScoreFaction");
					flags.remove("RF_ScoutingFactionRevealed");
				}
				else
				{
					factionScore -= remainingSeconds * decayRate;
					flags.set("RF_ScoutingScoreFaction", factionScore);
				}
			}
		}
	}}.RF_updateScouting;

	q.RF_getScoutedTroopData <- { function RF_getScoutedTroopData()
	{
		local champions = [];
		local entityTypes = array(::Const.EntityType.len(), 0);

		foreach (t in this.m.Troops)
		{
			if (t.Script != "")
			{
				if (t.Variant != 0 && ::Const.DLC.Wildmen)
				{
					champions.push(t);
				}
				else
				{
					++entityTypes[t.ID];
				}
			}
		}

		// Build entries in vanilla display order (champions first, then EntityType index ascending)
		local groups = [];
		foreach (c in champions)
		{
			groups.push({
				VanillaIndex = groups.len(),
				Count = 1,
				IsChampion = true,
				ID = c.ID,
				Troop = c,
				Entry = {
					id = 20,
					type = "text",
					icon = "ui/orientation/" + ::Const.EntityIcon[c.ID] + ".png",
					text = c.Name
				}
			});
		}

		foreach (i, count in entityTypes)
		{
			if (count <= 0)
				continue;

			local text;
			if (count == 1)
			{
				text = ::Const.Strings.getArticleCapitalized(::Const.Strings.EntityName[i]) + ::removeFromBeginningOfText("The ", ::Const.Strings.EntityName[i]);
			}
			else
			{
				local num = ::Const.Strings.EngageEnemyNumbers[::Math.max(0, ::Math.floor(::Math.minf(1.0, count / 14.0) * (::Const.Strings.EngageEnemyNumbers.len() - 1)))];
				text = num + " " + ::Const.Strings.EntityNamePlural[i];
			}

			groups.push({
				VanillaIndex = groups.len(),
				Count = count,
				IsChampion = false,
				ID = i,
				Troop = null,
				Entry = {
					id = 20,
					type = "text",
					icon = "ui/orientation/" + ::Const.EntityIcon[i] + ".png",
					text = text
				}
			});
		}

		local totalTypes = groups.len();
		local totalUnitCount = 0;
		foreach (g in groups)
		{
			totalUnitCount += g.Count;
		}

		if (totalTypes == 0)
		{
			return {
				RevealedGroups = [],
				NumRevealed = 0,
				TotalTypes = 0,
				UnrevealedUnitCount = 0
			};
		}

		local garrisonScore = this.RF_getScoutingScoreGarrison();
		local numRevealed = garrisonScore >= 100.0 ? totalTypes : ::Math.floor(totalTypes * (garrisonScore / 100.0)).tointeger();
		numRevealed = ::Reforged.Math.clamp(numRevealed, 0, totalTypes);

		if (numRevealed == 0)
		{
			return {
				RevealedGroups = [],
				NumRevealed = 0,
				TotalTypes = totalTypes,
				UnrevealedUnitCount = totalUnitCount
			};
		}

		// Determine revelation order: largest count first, non-champions before champions, vanilla order tie-break
		local revealOrder = clone groups;
		revealOrder.sort(function( _a, _b ) {
			if (_a.Count != _b.Count)
				return _b.Count <=> _a.Count;
			if (_a.IsChampion != _b.IsChampion)
				return (_a.IsChampion ? 1 : 0) <=> (_b.IsChampion ? 1 : 0);
			return _a.VanillaIndex <=> _b.VanillaIndex;
		});

		// Take top numRevealed and restore vanilla display order
		local revealed = revealOrder.slice(0, numRevealed);
		local revealedUnitCount = 0;
		foreach (g in revealed)
		{
			revealedUnitCount += g.Count;
		}

		revealed.sort(@(_a, _b) _a.VanillaIndex <=> _b.VanillaIndex);

		return {
			RevealedGroups = revealed,
			NumRevealed = numRevealed,
			TotalTypes = totalTypes,
			UnrevealedUnitCount = totalUnitCount - revealedUnitCount
		};
	}}.RF_getScoutedTroopData;

	q.RF_getScoutedTroopComposition <- { function RF_getScoutedTroopComposition()
	{
		local data = this.RF_getScoutedTroopData();
		return {
			Entries = data.RevealedGroups.map(@(_g) _g.Entry),
			NumRevealed = data.NumRevealed,
			TotalTypes = data.TotalTypes,
			UnrevealedUnitCount = data.UnrevealedUnitCount
		};
	}}.RF_getScoutedTroopComposition;

	q.RF_getCombatDialogScoutingData <- { function RF_getCombatDialogScoutingData()
	{
		local faction = ::World.FactionManager.getFaction(this.getFaction());
		if (!this.RF_isScoutingFactionRevealed() || faction == null)
		{
			return {
				IsFactionRevealed = false,
				ShowFortifications = false,
				RevealedChampions = [],
				RevealedEntityCounts = {},
				UnknownEntry = null
			};
		}

		local data = this.RF_getScoutedTroopData();
		local revealedChampions = [];
		local revealedEntityCounts = {};
		foreach (g in data.RevealedGroups)
		{
			if (g.IsChampion)
			{
				revealedChampions.push(g.Troop);
			}
			else
			{
				revealedEntityCounts[g.ID] <- g.Count;
			}
		}

		local unknownEntry = null;
		if (data.NumRevealed == 0)
		{
			unknownEntry = {
				Name = format("<span style=\"color:%s\">Unknown garrison</span> of %s", ::Const.UI.Color.NegativeValue, faction.RF_getScoutingName()),
				Icon = faction.RF_getScoutingIconName(),
				Overlay = null
			};
		}
		else if (data.NumRevealed < data.TotalTypes)
		{
			unknownEntry = {
				Name = this.RF_getUnknownUnitsText(faction, data.UnrevealedUnitCount, true),
				Icon = faction.RF_getScoutingIconName(),
				Overlay = null
			};
		}

		return {
			IsFactionRevealed = true,
			ShowFortifications = data.NumRevealed >= 1,
			RevealedChampions = revealedChampions,
			RevealedEntityCounts = revealedEntityCounts,
			UnknownEntry = unknownEntry
		};
	}}.RF_getCombatDialogScoutingData;

	q.RF_getUnknownUnitsText <- { function RF_getUnknownUnitsText( _faction, _unrevealedUnitCount, _useHTML = false )
	{
		local colorNeg = _useHTML
			? @(_s) format("<span style=\"color:%s\">%s</span>", ::Const.UI.Color.NegativeValue, _s)
			: @(_s) ::MSU.Text.colorNegative(_s);

		local singular = _faction.RF_getScoutingNameSingular();
		if (_unrevealedUnitCount <= 1)
		{
			if (singular != null)
				return colorNeg("An unknown") + " " + singular;

			return colorNeg("An unknown unit") + " of " + _faction.RF_getScoutingName();
		}

		local num = ::Const.Strings.EngageEnemyNumbers[::Math.max(0, ::Math.floor(::Math.minf(1.0, _unrevealedUnitCount / 14.0) * (::Const.Strings.EngageEnemyNumbers.len() - 1)))];
		if (singular != null)
			return colorNeg(num + " unknown") + " " + _faction.RF_getScoutingName();

		return colorNeg(num + " unknown units") + " of " + _faction.RF_getScoutingName();
	}}.RF_getUnknownUnitsText;
});
