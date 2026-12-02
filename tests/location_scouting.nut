// Runtime tests for camping-based hidden garrison scouting

local function hasTooltipText( _tooltip, _text )
{
	foreach (e in _tooltip)
	{
		if ("text" in e && e.text == _text)
			return true;
	}
	return false;
}

local function findTooltipEntry( _tooltip, _text )
{
	foreach (e in _tooltip)
	{
		if ("text" in e && e.text == _text)
			return e;
	}
	return null;
}

local function getGarrisonTextEntries( _tooltip )
{
	local ret = [];
	foreach (e in _tooltip)
	{
		if (e.id == 20 && e.type == "text")
			ret.push(e);
	}
	return ret;
}

local function spawnTestLocation( _script, _tile, _factionType )
{
	local loc = ::World.spawnLocation(_script, _tile.Coords);
	local faction = ::World.FactionManager.getFactionOfType(_factionType);
	::BBTest.assert(faction != null, "faction not found for type " + _factionType);
	loc.setFaction(faction.getID());
	loc.setDiscovered(true);
	loc.onSpawned();
	return loc;
}

local function findTileAtDistance( _origin, _minDist, _maxDist )
{
	local size = ::World.getMapSize();
	for (local x = 2; x < size.X - 2; x++)
	{
		for (local y = 2; y < size.Y - 2; y++)
		{
			local t = ::World.getTileSquare(x, y);
			if (t == null || t.IsOccupied || t.Type == ::Const.World.TerrainType.Ocean || t.Type == ::Const.World.TerrainType.Impassable)
				continue;

			local d = _origin.getDistanceTo(t);
			if (d >= _minDist && d <= _maxDist)
				return t;
		}
	}
	return null;
}

::BBTest.add("location scouting: eligibility", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	::BBTest.assert(nearTile != null, "could not find free nearby tile");

	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local hiddenLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	local visibleTile = findTileAtDistance(playerTile, 2, 3);
	local visibleLoc = spawnTestLocation("scripts/entity/world/locations/orc_camp_location", visibleTile, ::Const.FactionType.Orcs);

	local err = null;
	try
	{
		::BBTest.assert(hiddenLoc.RF_isScoutable(), "discovered hidden-defender lair should be scoutable");
		::BBTest.assert(!visibleLoc.RF_isScoutable(), "visible camp should not be scoutable");

		local settlement = ::BBTest.getNearestSettlement();
		::BBTest.assert(!settlement.RF_isScoutable(), "friendly settlement should not be scoutable");

		hiddenLoc.setDiscovered(false);
		::BBTest.assert(!hiddenLoc.RF_isScoutable(), "undiscovered location should not be scoutable");
		hiddenLoc.setDiscovered(true);

		devSetting.set(true);
		::BBTest.assert(!hiddenLoc.RF_isScoutable(), "location should not be scoutable when Dev_SpawnsInfo is enabled");
		devSetting.set(false);
		::BBTest.assert(hiddenLoc.RF_isScoutable(), "location should be scoutable again when Dev_SpawnsInfo is disabled");
	}
	catch (_e)
	{
		err = _e;
	}

	devSetting.set(oldDev);
	hiddenLoc.die();
	visibleLoc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: faction names and icons", function() {
	local expected = [
		[::Const.FactionType.Bandits, "Bandits", "ui/orientation/bandit_raider_orientation.png"],
		[::Const.FactionType.Barbarians, "Barbarians", "ui/orientation/wildman_02_orientation.png"],
		[::Const.FactionType.OrientalBandits, "Nomads", "ui/orientation/nomad_02_orientation.png"],
		[::Const.FactionType.Orcs, "Orcs", "ui/orientation/orc_02_orientation.png"],
		[::Const.FactionType.Goblins, "Goblins", "ui/orientation/goblin_01_orientation.png"],
		[::Const.FactionType.Undead, "Ancient Dead", "ui/orientation/skeleton_01_orientation.png"],
		[::Const.FactionType.Zombies, "Undead", "ui/orientation/zombie_01_orientation.png"],
		[::Const.FactionType.RF_Draugr, "Barrowkin", "ui/orientation/rf_draugr_thrall_orientation.png"],
		[::Const.FactionType.Beasts, "Beasts", "ui/orientation/direwolf_01_orientation.png"]
	];

	foreach (row in expected)
	{
		local f = ::World.FactionManager.getFactionOfType(row[0]);
		::BBTest.assert(f != null, "faction missing for type " + row[0]);
		::BBTest.assertEq(row[1], f.RF_getScoutingName(), "scouting name mismatch for type " + row[0]);
		::BBTest.assertEq(row[2], f.RF_getScoutingIcon(), "scouting icon mismatch for type " + row[0]);
	}
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: faction linear gain, spillover, and logarithmic garrison curve", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	local cfg = ::Reforged.Config.Scouting;
	local secPerHour = ::World.getTime().SecondsPerHour.tofloat();

	local err = null;
	try
	{
		// Before scouting: tooltip shows Unknown garrison, 0% / 0%, and camping hint
		local tt0 = loc.getTooltip();
		::BBTest.assert(hasTooltipText(tt0, "Unknown garrison"), "initial tooltip should show Unknown garrison");
		::BBTest.assert(hasTooltipText(tt0, "Faction scouted: 0%"), "initial tooltip should show Faction scouted: 0%");
		::BBTest.assert(hasTooltipText(tt0, "Garrison scouted: 0%"), "initial tooltip should show Garrison scouted: 0%");
		::BBTest.assert(hasTooltipText(tt0, "Camp nearby to scout the garrison"), "initial tooltip should show camping hint");

		// Half of faction duration -> 50% faction, still hidden
		loc.RF_updateScouting(cfg.FactionDurationHours * 0.5 * secPerHour, true, 1.0);
		::BBTest.assertNear(50.0, loc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assertNear(0.0, loc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assert(!loc.RF_isScoutingFactionRevealed(), "faction should not be revealed at 50%");

		// Remaining half of faction duration -> 100% faction, 0% garrison, faction revealed
		loc.RF_updateScouting(cfg.FactionDurationHours * 0.5 * secPerHour, true, 1.0);
		::BBTest.assertNear(100.0, loc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assertNear(0.0, loc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assert(loc.RF_isScoutingFactionRevealed(), "faction should be revealed at 100%");

		local ttFaction = loc.getTooltip();
		local factionEntry = findTooltipEntry(ttFaction, "Unknown garrison of Orcs");
		::BBTest.assert(factionEntry != null, "tooltip should show 'Unknown garrison of Orcs'");
		::BBTest.assertEq("ui/orientation/orc_02_orientation.png", factionEntry.icon);

		// Verify logarithmic garrison curve: 4 quarters of GarrisonDurationHours
		local qHours = cfg.GarrisonDurationHours * 0.25;
		loc.RF_updateScouting(qHours * secPerHour, true, 1.0);
		local s25 = loc.RF_getScoutingScoreGarrison();

		loc.RF_updateScouting(qHours * secPerHour, true, 1.0);
		local s50 = loc.RF_getScoutingScoreGarrison();

		loc.RF_updateScouting(qHours * secPerHour, true, 1.0);
		local s75 = loc.RF_getScoutingScoreGarrison();

		loc.RF_updateScouting(qHours * secPerHour, true, 1.0);
		local s100 = loc.RF_getScoutingScoreGarrison();

		local g1 = s25;
		local g2 = s50 - s25;
		local g3 = s75 - s50;
		local g4 = s100 - s75;

		::BBTest.assert(g1 > g2 && g2 > g3 && g3 > g4, format("garrison curve must slow down monotonically (%.2f > %.2f > %.2f > %.2f)", g1, g2, g3, g4));
		::BBTest.assertNear(100.0, s100, 0.01);
		::BBTest.assert(cfg.FactionDurationHours + cfg.GarrisonDurationHours <= 12.0, "total scouting duration should finish within half an in-game day (12h)");

		// Verify spillover from faction to garrison in a single step
		loc.RF_resetScouting();
		loc.RF_updateScouting((cfg.FactionDurationHours + 1.0) * secPerHour, true, 1.0);
		::BBTest.assertNear(100.0, loc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assert(loc.RF_getScoutingScoreGarrison() > 0.0, "spillover time past faction 100% should advance garrison score");
	}
	catch (_e)
	{
		err = _e;
	}

	devSetting.set(oldDev);
	loc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: progressive reveal, vanilla display order, and fortifications", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);

	local err = null;
	try
	{
		// Build a 4-group garrison where count order is the reverse of vanilla display order:
		// Vanilla display order: Champion -> OrcYoung (2) -> OrcBerserker (4) -> OrcWarrior (6)
		// Revelation order:      OrcWarrior (6) -> OrcBerserker (4) -> OrcYoung (2) -> Champion (1)
		loc.m.IsSpawningDefenders = false;
		loc.m.Troops = [];
		for (local i = 0; i < 6; i++)
			::Const.World.Common.addTroop(loc, { Type = ::Const.World.Spawn.Troops.OrcWarrior }, false);
		for (local i = 0; i < 4; i++)
			::Const.World.Common.addTroop(loc, { Type = ::Const.World.Spawn.Troops.OrcBerserker }, false);
		for (local i = 0; i < 2; i++)
			::Const.World.Common.addTroop(loc, { Type = ::Const.World.Spawn.Troops.OrcYoung }, false);
		local champ = ::Const.World.Common.addTroop(loc, { Type = ::Const.World.Spawn.Troops.OrcWarlord }, false);
		champ.Variant = 1;
		champ.Name = "Grimjaw the Champion";

		loc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		loc.getFlags().set("RF_ScoutingFactionRevealed", true);

		// 24%: 0 of 4 revealed, fortifications still hidden
		loc.getFlags().set("RF_ScoutingScoreGarrison", 24.0);
		local tt24 = loc.getTooltip();
		::BBTest.assert(hasTooltipText(tt24, "Unknown garrison of Orcs"), "at 24% no units should be revealed");
		::BBTest.assert(!hasTooltipText(tt24, "This location has fortifications"), "fortifications should be hidden before first unit reveal");

		// 25%: 1 of 4 revealed (OrcWarriors - largest count), fortifications NOW revealed, remaining unknown shown
		loc.getFlags().set("RF_ScoutingScoreGarrison", 25.0);
		local tt25 = loc.getTooltip();
		local g25 = getGarrisonTextEntries(tt25);
		::BBTest.assertEq(2, g25.len(), "25% should show 1 unit entry + remaining unknown");
		::BBTest.assert(g25[0].text.find("Orc Warriors") != null, "1st revealed should be Orc Warriors, got: " + g25[0].text);
		::BBTest.assertEq("Unknown remaining garrison of Orcs", g25[1].text);
		::BBTest.assert(hasTooltipText(tt25, "This location has fortifications"), "fortifications should reveal along with the 1st unit");

		// 50%: 2 of 4 revealed (OrcBerserkers + OrcWarriors) in VANILLA display order (Berserkers before Warriors)
		loc.getFlags().set("RF_ScoutingScoreGarrison", 50.0);
		local tt50 = loc.getTooltip();
		local g50 = getGarrisonTextEntries(tt50);
		::BBTest.assertEq(3, g50.len(), "50% should show 2 unit entries + remaining unknown");
		::BBTest.assert(g50[0].text.find("Orc Berserkers") != null, "vanilla order puts Orc Berserkers before Orc Warriors, got: " + g50[0].text);
		::BBTest.assert(g50[1].text.find("Orc Warriors") != null, "2nd displayed should be Orc Warriors, got: " + g50[1].text);
		::BBTest.assertEq("Unknown remaining garrison of Orcs", g50[2].text);

		// 75%: 3 of 4 revealed (OrcYoung, OrcBerserkers, OrcWarriors in vanilla order)
		loc.getFlags().set("RF_ScoutingScoreGarrison", 75.0);
		local tt75 = loc.getTooltip();
		local g75 = getGarrisonTextEntries(tt75);
		::BBTest.assertEq(4, g75.len());
		::BBTest.assert(g75[0].text.find("Orc Young") != null, "got: " + g75[0].text);
		::BBTest.assert(g75[1].text.find("Orc Berserkers") != null, "got: " + g75[1].text);
		::BBTest.assert(g75[2].text.find("Orc Warriors") != null, "got: " + g75[2].text);
		::BBTest.assertEq("Unknown remaining garrison of Orcs", g75[3].text);

		// 100%: all 4 revealed in vanilla order (Champion first!), no remaining unknown, no camping hint
		loc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);
		local tt100 = loc.getTooltip();
		local g100 = getGarrisonTextEntries(tt100);
		::BBTest.assertEq(4, g100.len(), "100% should show all 4 units and no unknown line");
		::BBTest.assertEq("Grimjaw the Champion", g100[0].text);
		::BBTest.assert(g100[1].text.find("Orc Young") != null);
		::BBTest.assert(g100[2].text.find("Orc Berserkers") != null);
		::BBTest.assert(g100[3].text.find("Orc Warriors") != null);
		::BBTest.assert(!hasTooltipText(tt100, "Camp nearby to scout the garrison"), "camping hint should hide at 100%");
		::BBTest.assert(hasTooltipText(tt100, "Garrison scouted: 100%"));
	}
	catch (_e)
	{
		err = _e;
	}

	devSetting.set(oldDev);
	loc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: hold nearby, decay order, and faction hysteresis", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local farTile = findTileAtDistance(playerTile, 8, 12);
	::BBTest.assert(farTile != null, "could not find free distant tile");

	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local nearLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	local farLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", farTile, ::Const.FactionType.Orcs);
	local cfg = ::Reforged.Config.Scouting;
	local secPerHour = ::World.getTime().SecondsPerHour.tofloat();

	local err = null;
	try
	{
		// Nearby & not camping -> hold steady
		nearLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		nearLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		nearLoc.getFlags().set("RF_ScoutingScoreGarrison", 60.0);
		nearLoc.RF_updateScouting(10.0 * secPerHour, false, 1.0);
		::BBTest.assertNear(100.0, nearLoc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assertNear(60.0, nearLoc.RF_getScoutingScoreGarrison(), 0.01);

		// Away -> decay garrison first, keeping faction at 100
		farLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		farLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		farLoc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);

		farLoc.RF_updateScouting(cfg.GarrisonDecayDurationHours * 0.5 * secPerHour, false, 1.0);
		::BBTest.assertNear(50.0, farLoc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assertNear(100.0, farLoc.RF_getScoutingScoreFaction(), 0.01);

		// Finish garrison decay + half of faction decay -> garrison 0, faction 50, faction STILL revealed (hysteresis)
		farLoc.RF_updateScouting((cfg.GarrisonDecayDurationHours * 0.5 + cfg.FactionDecayDurationHours * 0.5) * secPerHour, false, 1.0);
		::BBTest.assertNear(0.0, farLoc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assert(!farLoc.getFlags().has("RF_ScoutingScoreGarrison"), "zeroed garrison flag should be removed");
		::BBTest.assertNear(50.0, farLoc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assert(farLoc.RF_isScoutingFactionRevealed(), "faction should stay revealed while decaying above 0%");
		::BBTest.assert(hasTooltipText(farLoc.getTooltip(), "Unknown garrison of Orcs"), "tooltip should keep faction revealed during decay");

		// Finish faction decay -> faction 0, all flags cleared, reverts to Unknown garrison
		farLoc.RF_updateScouting(cfg.FactionDecayDurationHours * 0.5 * secPerHour, false, 1.0);
		::BBTest.assertNear(0.0, farLoc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assert(!farLoc.getFlags().has("RF_ScoutingScoreFaction"), "zeroed faction flag should be removed");
		::BBTest.assert(!farLoc.RF_isScoutingFactionRevealed(), "faction should hide once decayed to 0%");
		::BBTest.assert(hasTooltipText(farLoc.getTooltip(), "Unknown garrison"), "tooltip should revert to Unknown garrison at 0%");
	}
	catch (_e)
	{
		err = _e;
	}

	devSetting.set(oldDev);
	nearLoc.die();
	farLoc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: conditional createDefenders reset", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local farTile = findTileAtDistance(playerTile, 8, 12);

	local nearLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	local farLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", farTile, ::Const.FactionType.Orcs);

	local err = null;
	try
	{
		nearLoc.createDefenders();
		nearLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		nearLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		nearLoc.getFlags().set("RF_ScoutingScoreGarrison", 80.0);

		// Nearby + same spawnlist -> preserve garrison scouting
		nearLoc.createDefenders();
		::BBTest.assertNear(80.0, nearLoc.RF_getScoutingScoreGarrison(), 0.01, "createDefenders nearby with same spawnlist should preserve garrison scouting");

		// Nearby + changed spawnlist -> clear garrison scouting
		nearLoc.setDefenderSpawnList(::Const.World.Spawn.OrcDefenders);
		nearLoc.createDefenders();
		::BBTest.assertNear(0.0, nearLoc.RF_getScoutingScoreGarrison(), 0.01, "createDefenders with changed spawnlist should reset garrison scouting");
		::BBTest.assertNear(100.0, nearLoc.RF_getScoutingScoreFaction(), 0.01, "faction scouting should remain intact");

		// Away + same spawnlist -> clear garrison scouting
		farLoc.createDefenders();
		farLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		farLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		farLoc.getFlags().set("RF_ScoutingScoreGarrison", 80.0);
		farLoc.createDefenders();
		::BBTest.assertNear(0.0, farLoc.RF_getScoutingScoreGarrison(), 0.01, "createDefenders while player is away should reset garrison scouting");
	}
	catch (_e)
	{
		err = _e;
	}

	nearLoc.die();
	farLoc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: lookout follower doubles speed without runaway", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local oldSlot0 = ::World.Retinue.m.Slots[0];
	local lookout = ::World.Retinue.getFollower("follower.lookout");
	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);

	local err = null;
	try
	{
		::BBTest.assert(lookout != null, "lookout follower should exist");
		local hasEffectText = false;
		foreach (eff in lookout.getEffects())
		{
			if (eff.find("scouting") != null)
				hasEffectText = true;
		}
		::BBTest.assert(hasEffectText, "lookout follower effects should mention scouting");

		::BBTest.assertNear(1.0, ::World.Assets.m.RF_ScoutingSpeedMult, 0.001);

		::World.Retinue.setFollower(0, lookout);
		::BBTest.assertNear(2.0, ::World.Assets.m.RF_ScoutingSpeedMult, 0.001);

		// Calling resetToDefaults multiple times must not compound the multiplier
		::World.Assets.resetToDefaults();
		::World.Assets.resetToDefaults();
		::BBTest.assertNear(2.0, ::World.Assets.m.RF_ScoutingSpeedMult, 0.001, "RF_ScoutingSpeedMult must not compound across resets");

		// Half of FactionDurationHours should reach 100% with Lookout
		local secPerHour = ::World.getTime().SecondsPerHour.tofloat();
		loc.RF_updateScouting(::Reforged.Config.Scouting.FactionDurationHours * 0.5 * secPerHour, true, ::World.Assets.m.RF_ScoutingSpeedMult);
		::BBTest.assertNear(100.0, loc.RF_getScoutingScoreFaction(), 0.01);
	}
	catch (_e)
	{
		err = _e;
	}

	::World.Retinue.m.Slots[0] = oldSlot0;
	::World.Assets.resetToDefaults();
	devSetting.set(oldDev);
	loc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: flags survive save and reload", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	local locID = loc.getID();

	loc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
	loc.getFlags().set("RF_ScoutingFactionRevealed", true);
	loc.getFlags().set("RF_ScoutingScoreGarrison", 42.5);

	yield ::BBTest.saveAndReload();

	local reloaded = ::World.getEntityByID(locID);
	::BBTest.assert(reloaded != null, "reloaded location not found");

	local err = null;
	try
	{
		::BBTest.assertNear(100.0, reloaded.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assertNear(42.5, reloaded.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assert(reloaded.RF_isScoutingFactionRevealed(), "RF_ScoutingFactionRevealed should survive reload");
	}
	catch (_e)
	{
		err = _e;
	}

	reloaded.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });
