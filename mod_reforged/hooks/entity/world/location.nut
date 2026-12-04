::Reforged.HooksMod.hook("scripts/entity/world/location", function(q) {
	// Tracks the last DefenderSpawnList used to generate troops so createDefenders() can detect if a contract/event swapped it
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
		// Seed last spawn list on load so a subsequent swap (e.g. by a contract) is detected by createDefenders()
		this.m.RF_LastDefenderSpawnList = this.m.DefenderSpawnList;
	}}.onDeserialize;

	// Always show defenders when dev spawns info is turned on.
	// During world_state.showCombatDialog() scouting interception, also report true for hostile hidden locations
	// so vanilla's party loop does not break early; onBeforeCombatStarted and getTroops then restrict output to revealed intel.
	q.isShowingDefenders = @(__original) { function isShowingDefenders()
	{
		if (::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo").getValue())
			return true;

		local ret = __original();
		if (!ret && !::MSU.isNull(::World.State) && ::World.State.m.RF_CombatDialogScouting != null && !this.isAlliedWithPlayer())
			return true;

		return ret;
	}}.isShowingDefenders;

	// During showCombatDialog() scouting interception, vanilla calls getTroops() twice per enemy location:
	//   1) Before onBeforeCombatStarted() for the enemy-banner check (hide unscouted hidden locations so they don't leak banners)
	//   2) After onBeforeCombatStarted() for troop counting (return the revealed subset staged in ctx.ScoutedTroops)
	// While onBeforeCombatStarted() is running (BeforeCombatDepth > 0), always return the real writable troop array.
	q.getTroops = @(__original) { function getTroops()
	{
		local ctx = !::MSU.isNull(::World.State) ? ::World.State.m.RF_CombatDialogScouting : null;
		if (ctx != null && ctx.BeforeCombatDepth == 0)
		{
			local id = this.getID();
			if (id in ctx.ScoutedTroops)
				return ctx.ScoutedTroops[id];

			if (!this.RF_isScoutingFactionRevealed())
			{
				::World.State.m.RF_CombatDialogScouting = null;
				local actuallyShowing = this.isShowingDefenders();
				::World.State.m.RF_CombatDialogScouting = ctx;
				if (!actuallyShowing)
					return [];
			}
		}

		return __original();
	}}.getTroops;

	q.createDefenders = @(__original) { function createDefenders()
	{
		local hadTroops = this.m.Troops.len() != 0;
		local spawnListChanged = this.m.RF_LastDefenderSpawnList != null && this.m.RF_LastDefenderSpawnList != this.m.DefenderSpawnList;
		__original();
		this.m.RF_LastDefenderSpawnList = this.m.DefenderSpawnList;

		// Only reset garrison scouting when existing defenders are replaced (not on initial lazy spawn).
		// Keep garrison intel if the player is watching nearby unless the spawn list itself was changed (e.g. by a contract).
		if (hadTroops && (!this.RF_isPlayerNearby() || spawnListChanged))
		{
			this.RF_resetGarrisonScouting();
		}
	}}.createDefenders;

	q.setFaction = @(__original) { function setFaction( _f )
	{
		local oldFaction = this.getFaction();
		__original(_f);
		// A faction change invalidates both faction and garrison scouting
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
		// If surviving defenders despawn after combat, next engagement will spawn fresh ones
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

		if (this.RF_isScoutingFactionRevealed() && faction != null)
		{
			local scouted = this.RF_getScoutedTroops();
			local garrisonEntries = [];

			foreach (c in scouted.Champions)
			{
				garrisonEntries.push({
					id = 20,
					type = "text",
					icon = "ui/orientation/" + ::Const.EntityIcon[c.ID] + ".png",
					text = c.Name
				});
			}

			foreach (g in scouted.EntityGroups)
			{
				garrisonEntries.push({
					id = 20,
					type = "text",
					icon = "ui/orientation/" + ::Const.EntityIcon[g.ID] + ".png",
					text = ::Reforged.Text.getEntityCountText(g.ID, g.Count)
				});
			}

			if (scouted.NumRevealed == 0 || scouted.NumRevealed < scouted.TotalTypes)
			{
				garrisonEntries.push({
					id = 20,
					type = "text",
					icon = faction.RF_getScoutingIcon(),
					text = this.RF_getUnknownGarrisonText(faction, scouted.NumRevealed, scouted.UnrevealedUnitCount)
				});
			}

			// Replace vanilla's "Unknown garrison" entry in-place to preserve tooltip ordering;
			// fall back to appending if another hook removed or altered it
			local replaced = false;
			foreach (i, entry in ret)
			{
				if (entry.id == 20 && entry.type == "text" && entry.text == "Unknown garrison")
				{
					ret.remove(i);
					for (local j = garrisonEntries.len() - 1; j >= 0; j--)
						ret.insert(i, garrisonEntries[j]);
					replaced = true;
					break;
				}
			}

			if (!replaced)
				ret.extend(garrisonEntries);

			// Reveal fortifications along with the first unit's revelation
			if (scouted.NumRevealed >= 1 && this.RF_hasFortifications())
			{
				ret.push({
					id = 20,
					type = "hint",
					icon = "ui/orientation/palisade_01_orientation.png",
					text = "This location has fortifications"
				});
			}
		}

		local isCampingNearby = ::World.Assets.isCamping() && this.RF_isPlayerNearby();
		local scoutingEntry = {
			id = 22,
			type = "hint",
			icon = "ui/icons/vision.png",
			text = garrisonScore >= 100.0 ? "Scouted" : (isCampingNearby ? "Scouting" : "Camp nearby to scout the garrison")
		};

		if (isCampingNearby || factionScore > 0.0 || garrisonScore > 0.0)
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

	// Mirrors vanilla's fortification check used in location tooltips and combat dialogs
	q.RF_hasFortifications <- { function RF_hasFortifications()
	{
		local loc = this.getCombatLocation();
		return loc.Template[0] != null && loc.Fortification != 0 && !loc.ForceLineBattle;
	}}.RF_hasFortifications;

	// Only hostile, discovered, attackable locations that hide their defenders and have (or can spawn) troops can be scouted
	q.RF_isScoutable <- { function RF_isScoutable()
	{
		if (!this.isAlive() || !this.isDiscovered() || !this.isAttackable() || this.getFaction() == 0 || this.isAlliedWithPlayer() || this.isShowingDefenders())
			return false;

		return this.m.Troops.len() != 0 || (this.m.IsSpawningDefenders && this.m.DefenderSpawnList != null && this.m.Resources != 0);
	}}.RF_isScoutable;

	q.RF_isPlayerNearby <- { function RF_isPlayerNearby()
	{
		if (::MSU.isNull(::World.State) || ::MSU.isNull(::World.State.getPlayer()))
			return false;

		return this.getTile().getDistanceTo(::World.State.getPlayer().getTile()) <= ::Reforged.Config.Scouting.MaxTileDistance;
	}}.RF_isPlayerNearby;

	// Scouting state is stored in entity flags so it automatically serializes with the location in savegames
	q.RF_getScoutingScoreFaction <- { function RF_getScoutingScoreFaction()
	{
		return this.getFlags().getAsFloat("RF_ScoutingScoreFaction");
	}}.RF_getScoutingScoreFaction;

	q.RF_getScoutingScoreGarrison <- { function RF_getScoutingScoreGarrison()
	{
		return this.getFlags().getAsFloat("RF_ScoutingScoreGarrison");
	}}.RF_getScoutingScoreGarrison;

	// Separate boolean flag is needed because once the faction reaches 100%, it stays revealed while decaying until faction score hits 0%
	q.RF_isScoutingFactionRevealed <- { function RF_isScoutingFactionRevealed()
	{
		return this.getFlags().get("RF_ScoutingFactionRevealed") == true || this.RF_getScoutingScoreFaction() >= 100.0;
	}}.RF_isScoutingFactionRevealed;

	q.RF_resetGarrisonScouting <- { function RF_resetGarrisonScouting()
	{
		this.getFlags().remove("RF_ScoutingScoreGarrison");
	}}.RF_resetGarrisonScouting;

	q.RF_resetScouting <- { function RF_resetScouting()
	{
		local flags = this.getFlags();
		flags.remove("RF_ScoutingScoreFaction");
		flags.remove("RF_ScoutingScoreGarrison");
		flags.remove("RF_ScoutingFactionRevealed");
	}}.RF_resetScouting;

	// Advances two-stage scouting (faction -> garrison) while camping nearby, pauses while nearby without camping,
	// and linearly decays progress in reverse order (garrison -> faction) while away or no longer scoutable.
	q.RF_updateScouting <- { function RF_updateScouting( _dtSeconds, _isCamping, _speedMult )
	{
		if (_dtSeconds <= 0.0)
			return;

		local cfg = ::Reforged.Config.Scouting;
		local flags = this.getFlags();
		local factionScore = flags.getAsFloat("RF_ScoutingScoreFaction");
		local garrisonScore = flags.getAsFloat("RF_ScoutingScoreGarrison");

		if (this.RF_isScoutable() && this.RF_isPlayerNearby())
		{
			// Standing nearby without camping holds current progress without advancing or decaying
			if (!_isCamping)
				return;

			local remaining = _dtSeconds * _speedMult;

			// Stage 1: linear faction scouting (0 -> 100%); any leftover time carries over into stage 2
			if (factionScore < 100.0)
			{
				local duration = cfg.FactionDurationSeconds.tofloat();
				local needed = duration * (100.0 - factionScore) / 100.0;
				if (remaining >= needed)
				{
					factionScore = 100.0;
					remaining -= needed;
					flags.set("RF_ScoutingFactionRevealed", true);
				}
				else
				{
					factionScore += (remaining / duration) * 100.0;
					remaining = 0.0;
				}
				flags.set("RF_ScoutingScoreFaction", factionScore);
			}

			// Stage 2: logarithmic garrison scouting (fast early reveals, diminishing returns for the last unit types).
			// Invert S(u) = 100 * ln(1 + k*u) / ln(1 + k) to recover normalized time u, advance u, then re-evaluate S(uNew).
			if (factionScore >= 100.0 && garrisonScore < 100.0 && remaining > 0.0)
			{
				flags.set("RF_ScoutingFactionRevealed", true);

				local k = cfg.GarrisonCurveSteepness;
				local duration = cfg.GarrisonDurationSeconds.tofloat();
				local u = (::Math.pow(1.0 + k, garrisonScore / 100.0) - 1.0) / k;
				local uNew = ::Math.minf(1.0, u + remaining / duration);
				garrisonScore = uNew >= 1.0 ? 100.0 : ::Math.minf(100.0, 100.0 * ::log(1.0 + k * uNew) / ::log(1.0 + k));
				flags.set("RF_ScoutingScoreGarrison", garrisonScore);
			}
			return;
		}

		if (garrisonScore <= 0.0 && factionScore <= 0.0)
		{
			flags.remove("RF_ScoutingFactionRevealed");
			return;
		}

		// Away from location: linearly decay garrison first, then carry leftover time into faction decay.
		// Faction stays revealed until factionScore actually reaches 0.
		local remaining = _dtSeconds;

		if (garrisonScore > 0.0)
		{
			local duration = cfg.GarrisonDecayDurationSeconds.tofloat();
			local timeToZero = duration * (garrisonScore / 100.0);
			if (remaining >= timeToZero)
			{
				garrisonScore = 0.0;
				remaining -= timeToZero;
				flags.remove("RF_ScoutingScoreGarrison");
			}
			else
			{
				flags.set("RF_ScoutingScoreGarrison", garrisonScore - (remaining / duration) * 100.0);
				remaining = 0.0;
			}
		}

		if (garrisonScore <= 0.0 && factionScore > 0.0 && remaining > 0.0)
		{
			local duration = cfg.FactionDecayDurationSeconds.tofloat();
			local timeToZero = duration * (factionScore / 100.0);
			if (remaining >= timeToZero)
			{
				flags.remove("RF_ScoutingScoreFaction");
				flags.remove("RF_ScoutingFactionRevealed");
			}
			else
			{
				flags.set("RF_ScoutingScoreFaction", factionScore - (remaining / duration) * 100.0);
			}
		}
	}}.RF_updateScouting;

	q.RF_getScoutedTroops <- { function RF_getScoutedTroops()
	{
		local champions = [];
		local entityTypes = array(::Const.EntityType.len(), 0);
		foreach (t in this.m.Troops)
		{
			if (t.Script == "")
				continue;

			if (t.Variant != 0 && ::Const.DLC.Wildmen)
				champions.push(t);
			else
				++entityTypes[t.ID];
		}

		// Build groups in vanilla display order (champions first, then EntityType index ascending)
		local groups = [];
		local totalUnitCount = 0;
		foreach (c in champions)
		{
			groups.push({ VanillaIndex = groups.len(), Count = 1, IsChampion = true, ID = c.ID, Troop = c });
			++totalUnitCount;
		}
		foreach (id, count in entityTypes)
		{
			if (count <= 0)
				continue;

			groups.push({ VanillaIndex = groups.len(), Count = count, IsChampion = false, ID = id, Troop = null });
			totalUnitCount += count;
		}

		local totalTypes = groups.len();
		local garrisonScore = this.RF_getScoutingScoreGarrison();
		local numRevealed = totalTypes == 0 ? 0 : (garrisonScore >= 100.0 ? totalTypes : ::Reforged.Math.clamp(::Math.floor(totalTypes * (garrisonScore / 100.0)).tointeger(), 0, totalTypes));

		local revealedChampions = [];
		local revealedEntityGroups = [];
		local revealedUnitCount = 0;

		if (numRevealed > 0)
		{
			// Reveal largest count first, non-champions before champions, vanilla order tie-break
			groups.sort(function( _a, _b ) {
				if (_a.Count != _b.Count)
					return _b.Count <=> _a.Count;
				if (_a.IsChampion != _b.IsChampion)
					return (_a.IsChampion ? 1 : 0) <=> (_b.IsChampion ? 1 : 0);
				return _a.VanillaIndex <=> _b.VanillaIndex;
			});

			// Take the top numRevealed groups, then restore vanilla display order for presentation
			local revealed = groups.slice(0, numRevealed);
			revealed.sort(@(_a, _b) _a.VanillaIndex <=> _b.VanillaIndex);

			foreach (g in revealed)
			{
				revealedUnitCount += g.Count;
				if (g.IsChampion)
					revealedChampions.push(g.Troop);
				else
					revealedEntityGroups.push({ ID = g.ID, Count = g.Count });
			}
		}

		return {
			Champions = revealedChampions,
			EntityGroups = revealedEntityGroups,
			NumRevealed = numRevealed,
			TotalTypes = totalTypes,
			UnrevealedUnitCount = totalUnitCount - revealedUnitCount
		};
	}}.RF_getScoutedTroops;

	// Formats the summary line for unrevealed defenders of a faction-revealed location.
	// _useHTML switches between MSU tooltip BBCode (location tooltip) and raw HTML (WorldCombatDialog).
	q.RF_getUnknownGarrisonText <- { function RF_getUnknownGarrisonText( _faction, _numRevealed, _unrevealedUnitCount, _useHTML = false )
	{
		local colorNeg = _useHTML
			? @(_s) format("<span style=\"color:%s\">%s</span>", ::Const.UI.Color.NegativeValue, _s)
			: @(_s) ::MSU.Text.colorNegative(_s);

		// Instead of showing "unknown garrison" we show the amount of troops e.g. "Many unknown Brigands".
		// if (_numRevealed == 0)
		// 	return colorNeg("Unknown garrison") + " of " + _faction.RF_getScoutingName();

		// Factions with a unit noun (e.g. "Bandit"/"Bandits") read "An unknown Bandit";
		// named factions without one (e.g. noble houses) fall back to "An unknown unit of <FactionName>".
		local singular = _faction.RF_getScoutingNameSingular();
		if (_unrevealedUnitCount <= 1)
		{
			return singular != null
				? colorNeg("An unknown") + " " + singular
				: colorNeg("An unknown unit") + " of " + _faction.RF_getScoutingName();
		}

		local num = ::Reforged.Text.getEngageEnemyNumber(_unrevealedUnitCount);
		return singular != null
			? colorNeg(num + " unknown") + " " + _faction.RF_getScoutingName()
			: colorNeg(num + " unknown units") + " of " + _faction.RF_getScoutingName();
	}}.RF_getUnknownGarrisonText;
});

// Hook the entire location tree in the Late bucket so subclasses that override onBeforeCombatStarted()
// (e.g. black_monolith_location adding reinforcements after calling this.location.onBeforeCombatStarted())
// keep getTroops() authoritative during defender preparation and stage scouted preview troops only after
// all subclass preparation has finished.
::Reforged.QueueBucket.Late.push(function() {
	::Reforged.HooksMod.hookTree("scripts/entity/world/location", function(q) {
		q.onBeforeCombatStarted = @(__original) { function onBeforeCombatStarted()
		{
			local ctx = !::MSU.isNull(::World.State) ? ::World.State.m.RF_CombatDialogScouting : null;
			if (ctx == null || ctx.BeforeCombatDepth > 0)
				return __original();

			// Check real visibility with interception paused so other hooks on isShowingDefenders() are respected
			::World.State.m.RF_CombatDialogScouting = null;
			local actuallyShowing = this.isShowingDefenders();
			::World.State.m.RF_CombatDialogScouting = ctx;

			local id = this.getID();
			local faction = ::World.FactionManager.getFaction(this.getFaction());
			if (!actuallyShowing && (!this.RF_isScoutingFactionRevealed() || faction == null))
			{
				// Unscouted hidden location sharing a fight with a scouted one: skip __original() so we don't spawn its defenders
				ctx.ScoutedTroops[id] <- [];
				ctx.UnknownEntries.push({
					Name = "Unknown garrison",
					Icon = "player_01_orientation",
					Overlay = null
				});
				return;
			}

			++ctx.BeforeCombatDepth;
			local err = null;
			try
			{
				__original();
			}
			catch (_e)
			{
				err = _e;
			}
			--ctx.BeforeCombatDepth;
			if (err != null)
				throw err;

			if (actuallyShowing)
			{
				if (this.RF_hasFortifications())
					ctx.HasVisibleFortifications = true;
				return;
			}

			ctx.HasScoutedLocation = true;

			local scouted = this.RF_getScoutedTroops();
			if (scouted.NumRevealed >= 1 && this.RF_hasFortifications())
				ctx.HasVisibleFortifications = true;

			// Record banner after __original() in case m.Troops was still empty during vanilla's earlier banner check
			if (this.m.Troops.len() != 0)
				ctx.EnemyBanners.push(this.getBanner());

			// Vanilla's combat-dialog troop loop only reads Script, Variant, ID (and Name for champions),
			// so lightweight stubs are enough to feed revealed non-champion counts into vanilla's aggregator.
			local revealedTroops = clone scouted.Champions;
			foreach (g in scouted.EntityGroups)
			{
				for (local i = 0; i < g.Count; i++)
					revealedTroops.push({ Script = "x", Variant = 0, ID = g.ID });
			}

			if (scouted.TotalTypes > 0 && (scouted.NumRevealed == 0 || scouted.NumRevealed < scouted.TotalTypes))
			{
				ctx.UnknownEntries.push({
					Name = this.RF_getUnknownGarrisonText(faction, scouted.NumRevealed, scouted.UnrevealedUnitCount, true),
					Icon = faction.RF_getScoutingIconName(),
					Overlay = null
				});

				// Sentinel champion keeps vanilla's entities.len() > 0 when NumRevealed == 0 so vanilla preserves
				// all banners while still letting vanilla's !listEntities check hide combatants in blind ambushes
				if (revealedTroops.len() == 0)
					revealedTroops.push({ Script = "x", Variant = 1, ID = 0, Name = "__RF_SENTINEL__" });
			}

			ctx.ScoutedTroops[id] <- revealedTroops;
		}}.onBeforeCombatStarted;
	});
});
