::Reforged.HooksMod.hook("scripts/entity/world/location", function(q) {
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
	}}.onDeserialize;

	// Always show defenders when dev spawns info is turned on.
	// While world_state.showCombatDialog() runs, a hostile location that hides its defenders also counts as showing them.
	// Otherwise vanilla stops gathering there and lists only the parties it found before, as if they were all enemies.
	// getTroops() then hands vanilla only the revealed troops, and showCombatDialog() adds a row for what is still unknown.
	// Vanilla calls this before any getTroops() or onBeforeCombatStarted() of a party, so this is where such a location is recorded.
	q.isShowingDefenders = @(__original) { function isShowingDefenders()
	{
		if (::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo").getValue() || __original())
			return true;

		local ctx = this.RF_getCombatDialogScouting();
		if (ctx == null)
			return false;

		if (ctx.Location != null)
			return ::MSU.isEqual(ctx.Location, this);

		if (this.isAlliedWithPlayer())
			return false;

		local isScouted = this.RF_isScoutingFactionRevealed() && ::World.FactionManager.getFaction(this.getFaction()) != null;

		// Respawn stale or missing defenders the way vanilla does when the location becomes visible. This must happen
		// before the location is recorded: vanilla's addTroop() pushes into getTroops(), which returns a copy afterwards.
		if (isScouted && this.m.Resources != 0)
			this.onVisibleToPlayer();

		if (isScouted)
			this.RF_prepareForCombat();

		ctx.Location = this;
		ctx.IsScouted = isScouted;
		return true;
	}}.isShowingDefenders;

	q.getTroops = @(__original) { function getTroops()
	{
		local ctx = this.RF_getCombatDialogScouting();
		if (ctx == null || !::MSU.isEqual(ctx.Location, this))
			return __original();

		// Without troops vanilla also leaves out the banner. If nothing else joins the combat, it shows "You can't make out
		// who you'll be facing".
		if (!ctx.IsScouted)
			return [];

		local scouted = this.RF_getScoutedTroops();
		local troops = scouted.Troops;
		// With no revealed troop vanilla would drop all banners and show "You can't make out who you'll be facing".
		// This placeholder keeps the list non-empty; world_state.showCombatDialog() removes its row again.
		if (troops.len() == 0 && scouted.TotalTypes != 0)
			troops.push({ Script = "__RF_SENTINEL__", Variant = 1, ID = 0, Name = "__RF_SENTINEL__" });

		return troops;
	}}.getTroops;

	// Keeps the fortifications of an unscouted location out of the combat dialog
	q.getCombatLocation = @(__original) { function getCombatLocation()
	{
		local ctx = this.RF_getCombatDialogScouting();
		if (ctx != null && !ctx.IsScouted && ::MSU.isEqual(ctx.Location, this))
			return { Template = [null], Fortification = 0, ForceLineBattle = false };

		return __original();
	}}.getCombatLocation;

	q.createDefenders = @(__original) { function createDefenders()
	{
		local hadTroops = this.m.Troops.len() != 0;
		__original();
		this.getFlags().remove("RF_IsPreparedForCombat");
		// Regenerated defenders invalidate garrison intel (but not on the initial spawn), unless the player is watching nearby
		if (hadTroops && !this.RF_isPlayerNearby())
			this.RF_resetGarrisonScouting();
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
		this.getFlags().remove("RF_IsPreparedForCombat");
		this.RF_resetGarrisonScouting();
	}}.clearTroops;

	q.onCombatWon = @(__original) { function onCombatWon()
	{
		__original();
		// If surviving defenders despawn after combat, next engagement will spawn fresh ones
		if (this.m.IsDespawningDefenders)
		{
			this.getFlags().remove("RF_IsPreparedForCombat");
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
			local revealed = this.RF_getScoutedTroops();
			// Vanilla's own rows for the revealed troops
			local garrisonEntries = this.RF_getTroopCompositionOf(revealed.Troops);

			if (revealed.NumRevealed < revealed.TotalTypes)
			{
				garrisonEntries.push({
					id = 20,
					type = "text",
					icon = faction.RF_getScoutingIcon(),
					text = this.RF_getUnknownGarrisonText(faction, revealed.UnrevealedUnitCount)
				});
			}
			else if (revealed.TotalTypes == 0)
			{
				garrisonEntries.push({
					id = 20,
					type = "text",
					icon = "ui/orientation/player_01_orientation.png",
					text = "No garrison"
				});
			}

			// Replace vanilla's "Unknown garrison" entry in-place to preserve tooltip ordering;
			// fall back to appending if another hook removed or altered it
			if (garrisonEntries.len() != 0)
			{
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
			}

			// Fortifications are revealed together with the faction
			if (this.RF_hasFortifications())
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

	// Only hostile, discovered, attackable locations that hide their defenders can be scouted.
	// This includes abandoned camps, otherwise the missing scouting hint would give them away. Locations that have neither
	// troops nor a spawn list aren't camps, e.g. legendary locations that only have an event.
	q.RF_isScoutable <- { function RF_isScoutable()
	{
		if (!this.isAlive() || !this.isDiscovered() || !this.isAttackable() || this.getFaction() == 0 || this.isAlliedWithPlayer() || this.isShowingDefenders())
			return false;

		return this.m.Troops.len() != 0 || this.m.DefenderSpawnList != null;
	}}.RF_isScoutable;

	// Whether this location has no defenders and won't spawn any, e.g. the empty camp of the Free Greenskin Prisoners contract
	q.RF_isAbandoned <- { function RF_isAbandoned()
	{
		return this.m.Troops.len() == 0 && (!this.m.IsSpawningDefenders || this.m.DefenderSpawnList == null || this.m.Resources == 0);
	}}.RF_isAbandoned;

	// Whether vanilla will replace the current defenders the next time the player looks at this location
	q.RF_isGarrisonExpired <- { function RF_isGarrisonExpired()
	{
		return this.m.Troops.len() != 0 && this.m.IsSpawningDefenders && this.m.DefenderSpawnList != null && this.m.Resources != 0
			&& (this.m.DefenderSpawnDay == 0 || ::World.getTime().Days - this.m.DefenderSpawnDay >= 10);
	}}.RF_isGarrisonExpired;

	// Some locations add troops in onBeforeCombatStarted(), e.g. the Black Monolith. To show the player the troops they will
	// actually fight, we call it when the combat dialog opens and skip the call when the combat starts (see the hook at the
	// end of this file). So it still runs once per combat, and reopening the dialog neither adds nor rerolls anything.
	q.RF_prepareForCombat <- { function RF_prepareForCombat()
	{
		// Vanilla destroys locations that have no troops at this point, so leave those for the actual combat
		if (this.m.Troops.len() == 0 || this.getFlags().has("RF_IsPreparedForCombat"))
			return;

		this.onBeforeCombatStarted();
		this.getFlags().set("RF_IsPreparedForCombat", true);
	}}.RF_prepareForCombat;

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
		// There is nothing left to scout. Not stored in the flag, so defenders that spawn here later aren't revealed.
		if (this.RF_isScoutingFactionRevealed() && this.RF_isAbandoned())
			return 100.0;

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
			if (factionScore >= 100.0 && garrisonScore < 100.0 && remaining > 0.0 && !this.RF_isAbandoned())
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

		// What was scouted about an expired garrison doesn't apply to the one that will replace it. This can't wait until
		// createDefenders() because the player may be back nearby by then, which counts as watching the replacement.
		if (garrisonScore > 0.0 && this.RF_isGarrisonExpired())
		{
			this.RF_resetGarrisonScouting();
			garrisonScore = 0.0;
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

	// Splits the garrison into groups the way vanilla lists it (one per champion, one per other entity type) and reveals
	// as many groups as the garrison score allows: largest group first, champions last, vanilla order on ties.
	// Troops holds the actual entries of m.Troops that belong to revealed groups, in their original order.
	q.RF_getScoutedTroops <- { function RF_getScoutedTroops()
	{
		local isChampion = @(_t) _t.Variant != 0 && ::Const.DLC.Wildmen;

		// Groups in vanilla display order (champions first, then EntityType index ascending)
		local groups = [];
		local typeCounts = array(::Const.EntityType.len(), 0);
		foreach (t in this.m.Troops)
		{
			if (t.Script == "")
				continue;

			if (isChampion(t))
				groups.push({ VanillaIndex = groups.len(), Count = 1, ID = t.ID, Champion = t });
			else
				++typeCounts[t.ID];
		}
		foreach (id, count in typeCounts)
		{
			if (count != 0)
				groups.push({ VanillaIndex = groups.len(), Count = count, ID = id, Champion = null });
		}

		local totalTypes = groups.len();
		local garrisonScore = this.RF_getScoutingScoreGarrison();
		local numRevealed = garrisonScore >= 100.0 ? totalTypes : ::Reforged.Math.clamp(::Math.floor(totalTypes * (garrisonScore / 100.0)).tointeger(), 0, totalTypes);

		groups.sort(function( _a, _b ) {
			if (_a.Count != _b.Count)
				return _b.Count <=> _a.Count;
			if ((_a.Champion != null) != (_b.Champion != null))
				return (_a.Champion != null ? 1 : 0) <=> (_b.Champion != null ? 1 : 0);
			return _a.VanillaIndex <=> _b.VanillaIndex;
		});

		local revealedChampions = [];
		local revealedTypes = {};
		local unrevealedUnitCount = 0;
		foreach (i, g in groups)
		{
			if (i >= numRevealed)
				unrevealedUnitCount += g.Count;
			else if (g.Champion != null)
				revealedChampions.push(g.Champion);
			else
				revealedTypes[g.ID] <- true;
		}

		return {
			Troops = this.m.Troops.filter(@(_, _t) _t.Script != "" && (isChampion(_t) ? revealedChampions.find(_t) != null : _t.ID in revealedTypes)),
			NumRevealed = numRevealed,
			TotalTypes = totalTypes,
			UnrevealedUnitCount = unrevealedUnitCount
		};
	}}.RF_getScoutedTroops;

	// Vanilla's tooltip rows (getTroopComposition()) for a subset of this location's troops
	q.RF_getTroopCompositionOf <- { function RF_getTroopCompositionOf( _troops )
	{
		if (_troops.len() == 0)
			return [];

		local troops = this.m.Troops;
		this.m.Troops = _troops;
		try
		{
			local ret = this.getTroopComposition();
			this.m.Troops = troops;
			return ret;
		}
		catch (_e)
		{
			this.m.Troops = troops;
			throw _e;
		}
	}}.RF_getTroopCompositionOf;

	// The context world_state.showCombatDialog() sets while vanilla builds the combat dialog, or null
	q.RF_getCombatDialogScouting <- { function RF_getCombatDialogScouting()
	{
		return ::MSU.isNull(::World.State) ? null : ::World.State.m.RF_CombatDialogScouting;
	}}.RF_getCombatDialogScouting;

	// The combat dialog row for what the player doesn't know about this location's defenders, or null
	q.RF_getCombatDialogUnknownRow <- { function RF_getCombatDialogUnknownRow( _isScouted )
	{
		if (!_isScouted)
		{
			return {
				Name = format("<span style=\"color:%s\">Unknown garrison</span>", ::Const.UI.Color.NegativeValue),
				Icon = "player_01_orientation", // check-images: ignore
				Overlay = null
			};
		}

		local faction = ::World.FactionManager.getFaction(this.getFaction());
		local revealed = this.RF_getScoutedTroops();
		local name = null;
		if (revealed.NumRevealed < revealed.TotalTypes)
			name = this.RF_getUnknownGarrisonText(faction, revealed.UnrevealedUnitCount, true);

		return name == null ? null : { Name = name, Icon = faction.RF_getScoutingIconName(), Overlay = null };
	}}.RF_getCombatDialogUnknownRow;

	// Formats the summary line for unrevealed defenders of a faction-revealed location, e.g. "Many unknown Brigands".
	// _useHTML switches between MSU tooltip BBCode (location tooltip) and raw HTML (WorldCombatDialog).
	q.RF_getUnknownGarrisonText <- { function RF_getUnknownGarrisonText( _faction, _unrevealedUnitCount, _useHTML = false )
	{
		local colorNeg = _useHTML
			? @(_s) format("<span style=\"color:%s\">%s</span>", ::Const.UI.Color.NegativeValue, _s)
			: @(_s) ::MSU.Text.colorNegative(_s);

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

// Vanilla's showCombatDialog() never calls this for a location that hides its defenders. Keep it that way for such a
// location while we make it count as showing them. A scouted one was already prepared by RF_prepareForCombat(), which also
// replaces the call when the combat actually starts.
// Hooked over the whole tree in the Late bucket so this also wraps subclasses that override onBeforeCombatStarted().
::Reforged.QueueBucket.Late.push(function() {
	::Reforged.HooksMod.hookTree("scripts/entity/world/location", function(q) {
		q.onBeforeCombatStarted = @(__original) { function onBeforeCombatStarted()
		{
			local ctx = this.RF_getCombatDialogScouting();
			if (ctx != null && ::MSU.isEqual(ctx.Location, this))
				return;

			if (this.getFlags().has("RF_IsPreparedForCombat"))
			{
				// The combat dialog can get here if the location shows its defenders by now, e.g. through Dev_SpawnsInfo
				if (ctx != null)
					return;

				this.getFlags().remove("RF_IsPreparedForCombat");
				if (this.m.Troops.len() != 0 && !this.RF_isGarrisonExpired())
					return;
			}

			return __original();
		}}.onBeforeCombatStarted;
	});
});
