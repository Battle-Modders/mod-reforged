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

local function findTooltipEntryByID( _tooltip, _id )
{
	foreach (e in _tooltip)
	{
		if ("id" in e && e.id == _id)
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

local function addTestTroop( _loc, _def )
{
	local t = ::Const.World.Common.addTroop(_loc, { Type = _def }, false);
	t.Variant = 0;
	t.Name = "";
	return t;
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

		local oldFaction = hiddenLoc.getFaction();
		hiddenLoc.setFaction(0);
		::BBTest.assert(!hiddenLoc.RF_isScoutable(), "faction-0 location should not be scoutable");
		hiddenLoc.setFaction(oldFaction);

		hiddenLoc.m.IsAttackable = false;
		::BBTest.assert(!hiddenLoc.RF_isScoutable(), "non-attackable location should not be scoutable");
		hiddenLoc.m.IsAttackable = true;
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
		[::Const.FactionType.Bandits, "Brigands", "Brigand", "ui/orientation/bandit_raider_orientation.png"],
		[::Const.FactionType.Barbarians, "Barbarians", "Barbarian", "ui/orientation/wildman_02_orientation.png"],
		[::Const.FactionType.OrientalBandits, "Nomads", "Nomad", "ui/orientation/nomad_02_orientation.png"],
		[::Const.FactionType.Orcs, "Orcs", "Orc", "ui/orientation/orc_02_orientation.png"],
		[::Const.FactionType.Goblins, "Goblins", "Goblin", "ui/orientation/goblin_01_orientation.png"],
		[::Const.FactionType.Undead, "Ancient Dead", "Ancient Dead", "ui/orientation/skeleton_01_orientation.png"],
		[::Const.FactionType.Zombies, "Undead", "Undead", "ui/orientation/zombie_01_orientation.png"],
		[::Const.FactionType.RF_Draugr, "Barrowkin", "Barrowkin", "ui/orientation/rf_draugr_thrall_orientation.png"],
		[::Const.FactionType.Beasts, "Beasts", "Beast", "ui/orientation/direwolf_01_orientation.png"]
	];

	foreach (row in expected)
	{
		local f = ::World.FactionManager.getFactionOfType(row[0]);
		::BBTest.assert(f != null, "faction missing for type " + row[0]);
		::BBTest.assertEq(row[1], f.RF_getScoutingName(), "scouting name mismatch for type " + row[0]);
		::BBTest.assertEq(row[2], f.RF_getScoutingNameSingular(), "scouting singular name mismatch for type " + row[0]);
		::BBTest.assertEq(row[3], f.RF_getScoutingIcon(), "scouting icon mismatch for type " + row[0]);
		::BBTest.assertEq(row[3].slice("ui/orientation/".len(), row[3].len() - 4), f.RF_getScoutingIconName(), "scouting icon name mismatch for type " + row[0]);
	}
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: faction linear gain, spillover, logarithmic curve, and scouting tooltip entry", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);
	local oldCamping = ::World.Assets.isCamping();
	::World.Assets.setCamping(false);

	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	local cfg = ::Reforged.Config.Scouting;

	local err = null;
	try
	{
		// Before scouting & not camping: vanilla uncolored Unknown garrison, single hint entry without children
		local tt0 = loc.getTooltip();
		::BBTest.assert(hasTooltipText(tt0, "Unknown garrison"), "initial tooltip should show vanilla Unknown garrison");
		local scout0 = findTooltipEntryByID(tt0, 22);
		::BBTest.assert(scout0 != null, "scouting hint entry should exist");
		::BBTest.assertEq("Camp nearby to scout the garrison", scout0.text);
		::BBTest.assert(!("children" in scout0), "unscouted non-camping entry should have no children");

		// While camping nearby: replaced with "Scouting" and 2 children (Faction & Garrison)
		::World.Assets.setCamping(true);
		local ttCamp0 = loc.getTooltip();
		local scoutCamp0 = findTooltipEntryByID(ttCamp0, 22);
		::BBTest.assert(scoutCamp0 != null, "scouting entry should exist while camping");
		::BBTest.assertEq("Scouting", scoutCamp0.text);
		::BBTest.assert("children" in scoutCamp0 && scoutCamp0.children.len() == 2, "Scouting entry should have 2 children");
		::BBTest.assertEq("Faction: 0%", scoutCamp0.children[0].text);
		::BBTest.assertEq("Garrison: 0%", scoutCamp0.children[1].text);

		// Half of faction duration -> 50% faction, still hidden
		loc.RF_updateScouting(cfg.FactionDurationSeconds * 0.5, true, 1.0);
		::BBTest.assertNear(50.0, loc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assertNear(0.0, loc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assert(!loc.RF_isScoutingFactionRevealed(), "faction should not be revealed at 50%");

		local ttCamp50 = loc.getTooltip();
		local scoutCamp50 = findTooltipEntryByID(ttCamp50, 22);
		::BBTest.assertEq("Scouting", scoutCamp50.text);
		::BBTest.assertEq("Faction: 50%", scoutCamp50.children[0].text);
		::BBTest.assertEq("Garrison: 0%", scoutCamp50.children[1].text);

		// Remaining half of faction duration -> 100% faction, 0% garrison, faction revealed
		loc.RF_updateScouting(cfg.FactionDurationSeconds * 0.5, true, 1.0);
		::BBTest.assertNear(100.0, loc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assertNear(0.0, loc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assert(loc.RF_isScoutingFactionRevealed(), "faction should be revealed at 100%");

		local ttFaction = loc.getTooltip();
		local faction = ::World.FactionManager.getFaction(loc.getFaction());
		local expectedFactionText = loc.RF_getUnknownGarrisonText(faction, loc.RF_getScoutedTroops().UnrevealedUnitCount);
		local factionEntry = findTooltipEntry(ttFaction, expectedFactionText);
		::BBTest.assert(factionEntry != null, "tooltip should show negative-colored unknown Orcs count: " + expectedFactionText);
		::BBTest.assertEq("ui/orientation/orc_02_orientation.png", factionEntry.icon);

		// Verify logarithmic garrison curve: 4 quarters of GarrisonDurationSeconds
		local qSeconds = cfg.GarrisonDurationSeconds * 0.25;
		loc.RF_updateScouting(qSeconds, true, 1.0);
		local s25 = loc.RF_getScoutingScoreGarrison();

		loc.RF_updateScouting(qSeconds, true, 1.0);
		local s50 = loc.RF_getScoutingScoreGarrison();

		loc.RF_updateScouting(qSeconds, true, 1.0);
		local s75 = loc.RF_getScoutingScoreGarrison();

		loc.RF_updateScouting(qSeconds, true, 1.0);
		local s100 = loc.RF_getScoutingScoreGarrison();

		local g1 = s25;
		local g2 = s50 - s25;
		local g3 = s75 - s50;
		local g4 = s100 - s75;

		::BBTest.assert(g1 > g2 && g2 > g3 && g3 > g4, format("garrison curve must slow down monotonically (%.2f > %.2f > %.2f > %.2f)", g1, g2, g3, g4));
		::BBTest.assertNear(100.0, s100, 0.01);
		::BBTest.assertNear(::World.getTime().SecondsPerDay.tofloat(), cfg.FactionDurationSeconds + cfg.GarrisonDurationSeconds, 0.01, "total scouting duration should be one in-game day");

		// Verify spillover from faction to garrison in a single step
		loc.RF_resetScouting();
		loc.RF_updateScouting(cfg.FactionDurationSeconds + 1.0, true, 1.0);
		::BBTest.assertNear(100.0, loc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assert(loc.RF_getScoutingScoreGarrison() > 0.0, "spillover time past faction 100% should advance garrison score");
	}
	catch (_e)
	{
		err = _e;
	}

	::World.Assets.setCamping(oldCamping);
	devSetting.set(oldDev);
	loc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });


::BBTest.add("location scouting: progressive reveal, unknown amount wording, vanilla display order, and fortifications", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);
	local oldCamping = ::World.Assets.isCamping();
	::World.Assets.setCamping(false);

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
			addTestTroop(loc, ::Const.World.Spawn.Troops.OrcWarrior);
		for (local i = 0; i < 4; i++)
			addTestTroop(loc, ::Const.World.Spawn.Troops.OrcBerserker);
		for (local i = 0; i < 2; i++)
			addTestTroop(loc, ::Const.World.Spawn.Troops.OrcYoung);
		local champ = addTestTroop(loc, ::Const.World.Spawn.Troops.OrcWarlord);
		champ.Variant = 1;
		champ.Name = "Grimjaw the Champion";

		loc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		loc.getFlags().set("RF_ScoutingFactionRevealed", true);

		// 24%: 0 of 4 revealed (13 total unrevealed), fortifications already revealed with the faction
		loc.getFlags().set("RF_ScoutingScoreGarrison", 24.0);
		local tt24 = loc.getTooltip();
		::BBTest.assert(hasTooltipText(tt24, ::MSU.Text.colorNegative(::Reforged.Text.getEngageEnemyNumber(13) + " unknown") + " Orcs"), "at 24% no units should be revealed");
		::BBTest.assert(hasTooltipText(tt24, "This location has fortifications"), "fortifications should reveal along with the faction");

		// 25%: 1 of 4 revealed (6 OrcWarriors); 4+2+1 = 7 unrevealed
		loc.getFlags().set("RF_ScoutingScoreGarrison", 25.0);
		local tt25 = loc.getTooltip();
		local g25 = getGarrisonTextEntries(tt25);
		::BBTest.assertEq(2, g25.len(), "25% should show 1 unit entry + remaining unknown");
		::BBTest.assert(g25[0].text.find("Orc Warriors") != null, "1st revealed should be Orc Warriors, got: " + g25[0].text);
		::BBTest.assertEq(::MSU.Text.colorNegative(::Reforged.Text.getEngageEnemyNumber(7) + " unknown") + " Orcs", g25[1].text);

		// 50%: 2 of 4 revealed (OrcBerserkers + OrcWarriors) in VANILLA display order; 2+1 = 3 unrevealed
		loc.getFlags().set("RF_ScoutingScoreGarrison", 50.0);
		local tt50 = loc.getTooltip();
		local g50 = getGarrisonTextEntries(tt50);
		::BBTest.assertEq(3, g50.len(), "50% should show 2 unit entries + remaining unknown");
		::BBTest.assert(g50[0].text.find("Orc Berserkers") != null, "vanilla order puts Orc Berserkers before Orc Warriors, got: " + g50[0].text);
		::BBTest.assert(g50[1].text.find("Orc Warriors") != null, "2nd displayed should be Orc Warriors, got: " + g50[1].text);
		::BBTest.assertEq(::MSU.Text.colorNegative(::Reforged.Text.getEngageEnemyNumber(3) + " unknown") + " Orcs", g50[2].text);

		// 75%: 3 of 4 revealed (OrcYoung, OrcBerserkers, OrcWarriors in vanilla order); 1 unrevealed -> "An unknown" Orc
		loc.getFlags().set("RF_ScoutingScoreGarrison", 75.0);
		local tt75 = loc.getTooltip();
		local g75 = getGarrisonTextEntries(tt75);
		::BBTest.assertEq(4, g75.len());
		::BBTest.assert(g75[0].text.find("Orc Young") != null, "got: " + g75[0].text);
		::BBTest.assert(g75[1].text.find("Orc Berserkers") != null, "got: " + g75[1].text);
		::BBTest.assert(g75[2].text.find("Orc Warriors") != null, "got: " + g75[2].text);
		::BBTest.assertEq(::MSU.Text.colorNegative("An unknown") + " Orc", g75[3].text);

		// 100%: all 4 revealed in vanilla order (Champion first!), no unknown entry, scouting entry says "Scouted" with 100% children
		loc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);
		local tt100 = loc.getTooltip();
		local g100 = getGarrisonTextEntries(tt100);
		::BBTest.assertEq(4, g100.len(), "100% should show all 4 units and no unknown line");
		::BBTest.assertEq("Grimjaw the Champion", g100[0].text);
		::BBTest.assert(g100[1].text.find("Orc Young") != null);
		::BBTest.assert(g100[2].text.find("Orc Berserkers") != null);
		::BBTest.assert(g100[3].text.find("Orc Warriors") != null);
		local scout100 = findTooltipEntryByID(tt100, 22);
		::BBTest.assert(scout100 != null && scout100.text == "Scouted");
		::BBTest.assertEq("Faction: 100%", scout100.children[0].text);
		::BBTest.assertEq("Garrison: 100%", scout100.children[1].text);

		// Verify high-count bucket when >= 14 troops remain unrevealed
		local faction = ::World.FactionManager.getFaction(loc.getFaction());
		::BBTest.assertEq(::MSU.Text.colorNegative(::Reforged.Text.getEngageEnemyNumber(15) + " unknown") + " Orcs", loc.RF_getUnknownGarrisonText(faction, 15));

		// Revealed rows are exactly vanilla's getTroopComposition() rows for the revealed subset
		loc.getFlags().set("RF_ScoutingScoreGarrison", 50.0);
		local revealed = loc.RF_getScoutedTroops();
		::BBTest.assertEq(10, revealed.Troops.len(), "50% should reveal the 6 Orc Warriors and 4 Orc Berserkers");
		local allTroops = loc.m.Troops;
		loc.m.Troops = revealed.Troops;
		local vanillaRows = loc.getTroopComposition();
		loc.m.Troops = allTroops;
		local g50Again = getGarrisonTextEntries(loc.getTooltip());
		::BBTest.assertEq(vanillaRows.len() + 1, g50Again.len());
		foreach (i, row in vanillaRows)
			::BBTest.assertEq(row.text, g50Again[i].text);
		::BBTest.assertEq(13, loc.m.Troops.len(), "m.Troops must be restored after building the tooltip");
	}
	catch (_e)
	{
		err = _e;
	}

	::World.Assets.setCamping(oldCamping);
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

	local err = null;
	try
	{
		// Nearby & not camping -> hold steady
		nearLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		nearLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		nearLoc.getFlags().set("RF_ScoutingScoreGarrison", 60.0);
		nearLoc.RF_updateScouting(::World.getTime().SecondsPerDay * 0.5, false, 1.0);
		::BBTest.assertNear(100.0, nearLoc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assertNear(60.0, nearLoc.RF_getScoutingScoreGarrison(), 0.01);

		// Away -> decay garrison first, keeping faction at 100
		farLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		farLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		farLoc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);

		farLoc.RF_updateScouting(cfg.GarrisonDecayDurationSeconds * 0.5, false, 1.0);
		::BBTest.assertNear(50.0, farLoc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assertNear(100.0, farLoc.RF_getScoutingScoreFaction(), 0.01);

		// Finish garrison decay + half of faction decay -> garrison 0, faction 50, faction STILL revealed (hysteresis)
		farLoc.RF_updateScouting(cfg.GarrisonDecayDurationSeconds * 0.5 + cfg.FactionDecayDurationSeconds * 0.5, false, 1.0);
		::BBTest.assertNear(0.0, farLoc.RF_getScoutingScoreGarrison(), 0.01);
		::BBTest.assert(!farLoc.getFlags().has("RF_ScoutingScoreGarrison"), "zeroed garrison flag should be removed");
		::BBTest.assertNear(50.0, farLoc.RF_getScoutingScoreFaction(), 0.01);
		::BBTest.assert(farLoc.RF_isScoutingFactionRevealed(), "faction should stay revealed while decaying above 0%");
		local farTooltip = farLoc.getTooltip();
		local farFaction = ::World.FactionManager.getFaction(farLoc.getFaction());
		local expectedFarText = farLoc.RF_getUnknownGarrisonText(farFaction, farLoc.RF_getScoutedTroops().UnrevealedUnitCount);
		::BBTest.assert(hasTooltipText(farTooltip, expectedFarText), "tooltip should keep faction revealed during decay: " + expectedFarText);

		// Finish faction decay -> faction 0, all flags cleared, reverts to Unknown garrison
		farLoc.RF_updateScouting(cfg.FactionDecayDurationSeconds * 0.5, false, 1.0);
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

		// Nearby -> preserve garrison scouting
		nearLoc.createDefenders();
		::BBTest.assertNear(80.0, nearLoc.RF_getScoutingScoreGarrison(), 0.01, "createDefenders nearby should preserve garrison scouting");

		// Away -> clear garrison scouting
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

		// Half of FactionDurationSeconds should reach 100% with Lookout
		loc.RF_updateScouting(::Reforged.Config.Scouting.FactionDurationSeconds * 0.5, true, ::World.Assets.m.RF_ScoutingSpeedMult);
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

::BBTest.add("location scouting: combat dialog reflects scouting progress and caps rows safely", function() {
	local player = ::World.State.getPlayer();
	local oldPlayerPos = player.getPos();
	local nearTile = findTileAtDistance(player.getTile(), 1, 2);
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	loc.setBanner("banner_orcs_01");

	local dialog = ::World.State.m.CombatDialog;
	local origShow = dialog.show;
	local captured = null;

	// Helper to invoke showCombatDialog while capturing the arguments sent to CombatDialog.show without opening UI
	local function captureCombatDialog( _isPlayerInitiated = true, _isCombatantsVisible = true, _target = null )
	{
		captured = null;
		// Unique locations only join a combat when they are the target
		(_target == null ? loc : _target).onEnteringCombatWithPlayer();
		dialog.show = function( _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText = "Cancel" )
		{
			captured = {
				Entities = _entities,
				AllyBanners = _allyBanners,
				EnemyBanners = _enemyBanners,
				Text = _text,
				Location = ::World.State.m.RF_CombatDialogScouting.Location,
				IsScouted = ::World.State.m.RF_CombatDialogScouting.IsScouted,
				Engage13 = ::Reforged.Text.getEngageEnemyNumber(13),
				Engage7 = ::Reforged.Text.getEngageEnemyNumber(7),
				Engage3 = ::Reforged.Text.getEngageEnemyNumber(3)
			};
		};
		local callErr = null;
		try
		{
			::World.State.showCombatDialog(_isPlayerInitiated, _isCombatantsVisible, true, null, loc.getPos());
		}
		catch (_e)
		{
			callErr = _e;
		}
		dialog.show = origShow;
		// Clean up the MenuStack / pause state pushed by showCombatDialog
		if (::World.State.m.MenuStack.hasBacksteps())
		{
			::World.State.m.MenuStack.pop(true);
		}
		if (callErr != null)
			throw callErr;
	}

	local err = null;
	try
	{
		player.setPos(loc.getPos());

		// 4-group garrison (6 Warriors, 4 Berserkers, 2 Young, 1 Champion)
		loc.m.IsSpawningDefenders = false;
		loc.m.Troops = [];
		for (local i = 0; i < 6; i++)
			addTestTroop(loc, ::Const.World.Spawn.Troops.OrcWarrior);
		for (local i = 0; i < 4; i++)
			addTestTroop(loc, ::Const.World.Spawn.Troops.OrcBerserker);
		for (local i = 0; i < 2; i++)
			addTestTroop(loc, ::Const.World.Spawn.Troops.OrcYoung);
		local champ = addTestTroop(loc, ::Const.World.Spawn.Troops.OrcWarlord);
		champ.Variant = 1;
		champ.Name = "Grimjaw the Champion";

		local negColor = ::Const.UI.Color.NegativeValue;

		// 1. Unscouted: vanilla empty entities + warning text
		captureCombatDialog(true, true);
		::BBTest.assert(captured != null, "dialog.show should have been called");
		::BBTest.assertEq(0, captured.Entities.len(), "unscouted hidden location should show 0 entities");
		::BBTest.assert(captured.Text.len() > 0, "unscouted hidden location should show vanilla unknown text");

		// 2. Faction revealed (100% faction, 0% garrison): Fortifications + red unknown Orcs (13 total) + banner
		loc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		loc.getFlags().set("RF_ScoutingFactionRevealed", true);
		loc.getFlags().set("RF_ScoutingScoreGarrison", 0.0);
		captureCombatDialog(true, true);
		::BBTest.assertEq(2, captured.Entities.len());
		::BBTest.assertEq("Fortifications", captured.Entities[0].Name);
		::BBTest.assertEq(format("<span style=\"color:%s\">%s unknown</span> Orcs", negColor, captured.Engage13), captured.Entities[1].Name);
		::BBTest.assertEq("orc_02_orientation", captured.Entities[1].Icon);
		::BBTest.assertEq("", captured.Text);
		::BBTest.assert(captured.AllyBanners.len() >= 1, "ally banner should be shown");
		::BBTest.assert(captured.EnemyBanners.find("banner_orcs_01") != null, "enemy banner should be shown once faction is revealed");

		// 3. 25% garrison: Fortifications + Orc Warriors + unknown Orcs (7 remaining)
		loc.getFlags().set("RF_ScoutingScoreGarrison", 25.0);
		captureCombatDialog(true, true);
		::BBTest.assertEq(3, captured.Entities.len());
		::BBTest.assertEq("Fortifications", captured.Entities[0].Name);
		::BBTest.assert(captured.Entities[1].Name.find("Orc Warriors") != null);
		::BBTest.assertEq(format("<span style=\"color:%s\">%s unknown</span> Orcs", negColor, captured.Engage7), captured.Entities[2].Name);
		::BBTest.assertEq("orc_02_orientation", captured.Entities[2].Icon);

		// 4. 50% garrison: Fortifications + Berserkers + Warriors (vanilla order) + unknown Orcs (3 remaining)
		loc.getFlags().set("RF_ScoutingScoreGarrison", 50.0);
		captureCombatDialog(true, true);
		::BBTest.assertEq(4, captured.Entities.len());
		::BBTest.assertEq("Fortifications", captured.Entities[0].Name);
		::BBTest.assert(captured.Entities[1].Name.find("Orc Berserkers") != null);
		::BBTest.assert(captured.Entities[2].Name.find("Orc Warriors") != null);
		::BBTest.assertEq(format("<span style=\"color:%s\">%s unknown</span> Orcs", negColor, captured.Engage3), captured.Entities[3].Name);

		// 5. 100% garrison: Fortifications + Champion (with miniboss overlay) + Young + Berserkers + Warriors, no unknown row
		loc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);
		captureCombatDialog(true, true);
		::BBTest.assertEq(5, captured.Entities.len());
		::BBTest.assertEq("Fortifications", captured.Entities[0].Name);
		::BBTest.assertEq("Grimjaw the Champion", captured.Entities[1].Name);
		::BBTest.assertEq("icons/miniboss.png", captured.Entities[1].Overlay); // check-images: ignore
		::BBTest.assert(captured.Entities[2].Name.find("Orc Young") != null);
		::BBTest.assert(captured.Entities[3].Name.find("Orc Berserkers") != null);
		::BBTest.assert(captured.Entities[4].Name.find("Orc Warriors") != null);

		// 6. Combatants not visible (e.g. night/ambush): respects _isCombatantsVisible = false
		captureCombatDialog(false, false);
		::BBTest.assertEq(0, captured.Entities.len(), "should still hide enemies when _isCombatantsVisible is false");

		// 7. 7-row cap safety: 8 distinct types at 88% (7 revealed + 1 unrevealed + fortifications) keeps unknown row at index 6
		loc.m.Troops = [];
		local troopDefs = [
			::Const.World.Spawn.Troops.OrcWarrior,
			::Const.World.Spawn.Troops.OrcBerserker,
			::Const.World.Spawn.Troops.OrcYoung,
			::Const.World.Spawn.Troops.OrcWarlord,
			::Const.World.Spawn.Troops.GoblinSkirmisher,
			::Const.World.Spawn.Troops.GoblinAmbusher,
			::Const.World.Spawn.Troops.GoblinShaman,
			::Const.World.Spawn.Troops.GoblinOverseer
		];
		foreach (idx, def in troopDefs)
		{
			local count = 8 - idx; // 8, 7, 6, 5, 4, 3, 2, 1
			for (local k = 0; k < count; k++)
				addTestTroop(loc, def);
		}
		loc.getFlags().set("RF_ScoutingScoreGarrison", 88.0); // floor(8 * 0.88) = 7 revealed, 1 unrevealed
		captureCombatDialog(true, true);
		::BBTest.assertEq(7, captured.Entities.len(), "should cap to 7 rows when unknown entry is present");
		::BBTest.assertEq(format("<span style=\"color:%s\">An unknown</span> Orc and 2 other enemy types", negColor), captured.Entities[6].Name, "unknown row must remain visible as last row and name the dropped ones");

		// One revealed type less: 6 revealed + fortifications, so only one row is dropped
		loc.getFlags().set("RF_ScoutingScoreGarrison", 76.0);
		captureCombatDialog(true, true);
		::BBTest.assertEq(7, captured.Entities.len());
		::BBTest.assert(captured.Entities[6].Name.find("unknown</span> Orcs and 1 other enemy type") != null, "got: " + captured.Entities[6].Name);

		// Everything revealed: 8 types + fortifications, nothing unknown
		loc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);
		captureCombatDialog(true, true);
		::BBTest.assertEq(7, captured.Entities.len());
		::BBTest.assertEq("3 other enemy types", captured.Entities[6].Name);

		// 8. Unscouted unique location (with an unscouted regular location at the same spot): vanilla unknown screen
		loc.RF_resetScouting();
		local uniqueLoc = spawnTestLocation("scripts/entity/world/locations/legendary/black_monolith_location", nearTile, ::Const.FactionType.Undead);
		local uniqueErr = null;
		try
		{
			captureCombatDialog(true, true, uniqueLoc);
			::BBTest.assertEq(0, captured.Entities.len(), "unscouted unique location should use vanilla unknown screen");
			::BBTest.assert(captured.Text.len() > 0, "unscouted unique location should show vanilla unknown text");
			::BBTest.assertEq(0, captured.EnemyBanners.len(), "unscouted unique location should show no enemy banner");

			// 9. Scouted Black Monolith: it adds reinforcements in onBeforeCombatStarted(). That must happen once per combat,
			// when the dialog opens, so the dialog lists the troops that the player will fight.
			uniqueLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
			uniqueLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
			uniqueLoc.getFlags().set("RF_ScoutingScoreGarrison", 50.0);

			// Remove 6 ordinary SkeletonMedium/SkeletonHeavy troops while keeping all capped elites at max
			local removed = 0;
			for (local i = uniqueLoc.m.Troops.len() - 1; i >= 0 && removed < 6; i--)
			{
				local s = uniqueLoc.m.Troops[i].Script;
				if (s == ::Const.World.Spawn.Troops.SkeletonMedium.Script || s == ::Const.World.Spawn.Troops.SkeletonHeavy.Script)
				{
					uniqueLoc.m.Troops.remove(i);
					++removed;
				}
			}
			::BBTest.assertEq(6, removed, "should remove 6 ordinary monolith troops");
			local countBefore = uniqueLoc.m.Troops.len();

			captureCombatDialog(true, true, uniqueLoc);
			::BBTest.assert(captured.Entities.len() > 0, "scouted Black Monolith should show preview entries");
			::BBTest.assertEq("", captured.Text);
			::BBTest.assert(captured.EnemyBanners.find(uniqueLoc.getBanner()) != null, "scouted Black Monolith should show its banner");
			local prepared = clone uniqueLoc.m.Troops;
			::BBTest.assert(prepared.len() > countBefore, "opening the dialog should add the reinforcements");
			local assertSameTroops = function( _when )
			{
				::BBTest.assertEq(prepared.len(), uniqueLoc.m.Troops.len(), _when + ": number of troops");
				foreach (i, t in prepared)
					::BBTest.assert(uniqueLoc.m.Troops[i] == t, _when + ": different troops");
			}

			// Below the maximum again, so another preparation would be noticed
			prepared.resize(countBefore);
			uniqueLoc.m.Troops.resize(countBefore);
			captureCombatDialog(true, true, uniqueLoc);
			assertSameTroops("reopened dialog");
			devSetting.set(true);
			captureCombatDialog(true, true, uniqueLoc);
			devSetting.set(false);
			assertSameTroops("reopened dialog with Dev_SpawnsInfo");
			uniqueLoc.onBeforeCombatStarted();
			assertSameTroops("combat start");
			uniqueLoc.onBeforeCombatStarted();
			::BBTest.assert(uniqueLoc.m.Troops.len() > countBefore, "the next combat should add reinforcements again");

			// Replacing the garrison also forgets the preparation
			captureCombatDialog(true, true, uniqueLoc);
			::BBTest.assert(uniqueLoc.getFlags().has("RF_IsPreparedForCombat"), "should be prepared");
			local troops = uniqueLoc.m.Troops;
			uniqueLoc.clearTroops();
			::BBTest.assert(!uniqueLoc.getFlags().has("RF_IsPreparedForCombat"), "cleared garrison should not count as prepared");
			uniqueLoc.m.Troops = troops;
		}
		catch (_ue)
		{
			uniqueErr = _ue;
		}
		uniqueLoc.die();
		if (uniqueErr != null)
			throw uniqueErr;

		// 10. Mixed-party regression: an outer scouted camp between 1x and 2x CombatPlayerDistance (with no ongoing battle)
		// must not be shown through scouting or alter the dialog for an inner unscouted hidden camp + patrol.
		local orcFaction = ::World.FactionManager.getFactionOfType(::Const.FactionType.Orcs);
		local innerPos = loc.getPos();
		local outerTile = findTileAtDistance(nearTile, 2, 3);
		local patrol = orcFaction.spawnEntity(nearTile, "Orc Patrol", false, ::Const.World.Spawn.OrcRaiders, 100);
		local outerLoc = null;
		local mixedErr = null;
		try
		{
			loc.RF_resetScouting();
			patrol.setPos(innerPos);

			// Baseline without outer scouted camp
			captureCombatDialog(true, true);
			local baselineLen = captured.Entities.len();
			local baselineText = captured.Text;
			::BBTest.assert(::MSU.isEqual(captured.Location, loc), "the inner camp should be recorded");
			::BBTest.assertEq(false, captured.IsScouted, "the inner camp isn't scouted");
			::BBTest.assertEq("", baselineText);
			::BBTest.assert(baselineLen >= 2, "the patrol should be listed");
			::BBTest.assertEq(format("<span style=\"color:%s\">Unknown garrison</span>", negColor), captured.Entities[baselineLen - 1].Name, "the unscouted camp should be mentioned");
			foreach (e in captured.Entities)
				::BBTest.assert(e.Name != "Fortifications", "the fortifications of an unscouted camp should stay hidden");
			::BBTest.assert(captured.EnemyBanners.find("banner_orcs_01") == null || patrol.getBanner() == "banner_orcs_01", "the banner of an unscouted camp should stay hidden");

			// Add scouted outer camp at 1.5x CombatPlayerDistance (outside normal radius, inside 2x radius)
			outerLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", outerTile, ::Const.FactionType.Orcs);
			outerLoc.setPos(::createVec(innerPos.X + ::Const.World.CombatSettings.CombatPlayerDistance * 1.5, innerPos.Y));
			outerLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
			outerLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
			outerLoc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);

			captureCombatDialog(true, true);
			::BBTest.assert(::MSU.isEqual(captured.Location, loc), "outer scouted camp outside CombatPlayerDistance must not be shown through scouting");
			::BBTest.assertEq(baselineLen, captured.Entities.len(), "outer scouted camp must not alter combat dialog entities for inner encounter");
			::BBTest.assertEq(baselineText, captured.Text, "outer scouted camp must not alter combat dialog text for inner encounter");

			// A second hidden camp within CombatPlayerDistance doesn't join the combat. Vanilla would stop gathering at it and
			// leave out the parties after it.
			local outerPos = outerLoc.getPos();
			outerLoc.setPos(::createVec(innerPos.X + ::Const.World.CombatSettings.CombatPlayerDistance * 0.5, innerPos.Y));
			captureCombatDialog(true, true);
			::BBTest.assert(::MSU.isEqual(captured.Location, loc), "only the attacked one of two hidden camps should be recorded");
			::BBTest.assertEq(baselineText, captured.Text, "a second hidden camp must not hide the combatants");
			::BBTest.assertEq(baselineLen, captured.Entities.len(), "a second hidden camp must not change the listed combatants");
			::BBTest.assertEq(format("<span style=\"color:%s\">Unknown garrison</span>", negColor), captured.Entities[baselineLen - 1].Name, "only the attacked camp should be mentioned");
			outerLoc.setPos(outerPos);

			// A scouted but abandoned camp adds no troop rows next to the patrol
			local patrolRows = baselineLen - 1;
			loc.m.Troops = [];
			loc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
			loc.getFlags().set("RF_ScoutingFactionRevealed", true);
			captureCombatDialog(true, true);
			::BBTest.assertEq(patrolRows + 1, captured.Entities.len(), "patrol and fortifications");
			::BBTest.assertEq("Fortifications", captured.Entities[0].Name);
		}
		catch (_me)
		{
			mixedErr = _me;
		}
		patrol.die();
		if (outerLoc != null)
			outerLoc.die();
		if (mixedErr != null)
			throw mixedErr;
	}
	catch (_e)
	{
		err = _e;
	}

	dialog.show = origShow;
	player.setPos(oldPlayerPos);
	devSetting.set(oldDev);
	loc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });



::BBTest.add("location scouting: world overlay bar", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local nearTile = findTileAtDistance(playerTile, 1, 2);
	local farTile = findTileAtDistance(playerTile, ::Reforged.Config.Scouting.MaxTileDistance + 3, ::Reforged.Config.Scouting.MaxTileDistance + 6);
	::BBTest.assert(nearTile != null && farTile != null, "could not find near and far test tiles");

	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local nearLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", nearTile, ::Const.FactionType.Orcs);
	local farLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", farTile, ::Const.FactionType.Orcs);
	local overlay = ::Reforged.ScoutingOverlay;

	// Reveal fog of war and let the engine update visibility for the newly spawned location
	::World.uncoverFogOfWar(nearTile.Pos, 500.0);
	local wasPaused = ::World.State.isPaused();
	::World.State.setPause(false);
	yield ::BBTest.waitUntil(@(_c) !_c.Loc.isHiddenToPlayer(), 3000, "nearLoc becomes visible", { Loc = nearLoc });
	::World.State.setPause(wasPaused);

	local err = null;
	try
	{
		// Only nearby scoutable locations are included
		local nearby = overlay.getNearbyScoutableLocations();
		::BBTest.assert(nearby.find(nearLoc) != null, format("nearby scoutable location should be included in overlay (hidden=%s, scoutable=%s, nearby=%s, inWorld=%s)",
			"" + nearLoc.isHiddenToPlayer(), "" + nearLoc.RF_isScoutable(), "" + nearLoc.RF_isPlayerNearby(), "" + (::World.EntityManager.getLocations().find(nearLoc) != null)));
		::BBTest.assert(nearby.find(farLoc) == null, "far location should not be included in overlay");

		local camera = overlay.getCameraState();

		// Stage 1: faction scouting
		nearLoc.getFlags().set("RF_ScoutingScoreFaction", 42.5);
		local data = overlay.getBarUIData(nearLoc, camera, true);
		::BBTest.assertEq(nearLoc.getID(), data.id);
		::BBTest.assertEq("faction", data.stage);
		::BBTest.assert(::Math.abs(data.progress - 42.5) < 0.01, "faction progress should match score");
		::BBTest.assertEq(true, data.camping);
		::BBTest.assertEq(false, data.complete);

		// Decayed faction while still revealed (hysteresis): bar should show faction rebuilding, not an empty garrison bar
		nearLoc.getFlags().set("RF_ScoutingScoreFaction", 50.0);
		nearLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		nearLoc.getFlags().remove("RF_ScoutingScoreGarrison");
		local decayedData = overlay.getBarUIData(nearLoc, camera, true);
		::BBTest.assertEq("faction", decayedData.stage, "decayed faction should show faction stage while rebuilding to 100%");
		::BBTest.assert(::Math.abs(decayedData.progress - 50.0) < 0.01, "decayed faction bar should show current faction score");
		::BBTest.assertEq(false, decayedData.complete);

		// Stage 2: garrison scouting (after faction revealed)
		nearLoc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
		nearLoc.getFlags().set("RF_ScoutingFactionRevealed", true);
		nearLoc.getFlags().set("RF_ScoutingScoreGarrison", 60.0);
		local garrisonData = overlay.getBarUIData(nearLoc, camera, false);
		::BBTest.assertEq("garrison", garrisonData.stage);
		::BBTest.assert(::Math.abs(garrisonData.progress - 60.0) < 0.01, "garrison progress should match score");
		::BBTest.assertEq(false, garrisonData.camping);
		::BBTest.assertEq(false, garrisonData.complete);

		// Complete at 100% garrison
		nearLoc.getFlags().set("RF_ScoutingScoreGarrison", 100.0);
		local completeData = overlay.getBarUIData(nearLoc, camera, true);
		::BBTest.assertEq("garrison", completeData.stage);
		::BBTest.assertEq(true, completeData.complete);

		// Visible banner shifts y upward (more negative CSS y) by BannerExtraPx / UIScale
		local bannerSprite = nearLoc.getSprite("location_banner");
		local oldBannerVisible = bannerSprite.Visible;
		bannerSprite.Visible = false;
		local noBannerY = overlay.getBarUIData(nearLoc, camera, true).y;
		bannerSprite.Visible = true;
		local withBannerY = overlay.getBarUIData(nearLoc, camera, true).y;
		bannerSprite.Visible = oldBannerVisible;
		local expectedDelta = overlay.Layout.BannerExtraPx / camera.UIScale;
		::BBTest.assert(::Math.abs((noBannerY - withBannerY) - expectedDelta) < 0.01, "visible banner should lift bar by BannerExtraPx / UIScale");
	}
	catch (_e)
	{
		err = _e;
	}

	devSetting.set(oldDev);
	nearLoc.die();
	farLoc.die();
	overlay.clear();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

// Runs one overlay frame and returns the bars it sends to JS, or null if it sends none.
// A separate function because closures can't read the locals of a generator (a test that yields).
local function captureOverlayBars()
{
	local overlay = ::Reforged.ScoutingOverlay;
	local sent = { Bars = null };
	local original_callJS = overlay.callJS;
	overlay.callJS = function( _function, _data )
	{
		if (_function == "RF_setScoutingBars")
			sent.Bars = _data;
	};

	local err = null;
	try
	{
		overlay.reset();
		overlay.onFrame();
	}
	catch (_e)
	{
		err = _e;
	}

	overlay.callJS = original_callJS;
	overlay.reset();
	if (err != null)
		throw err;
	return sent.Bars;
}

// At night the vision radius can shrink below the scouting distance: scouting continues, so the bar must stay
::BBTest.add("location scouting: overlay bar stays while location is out of vision", function() {
	local player = ::World.State.getPlayer();
	local tile = findTileAtDistance(player.getTile(), 2, ::Reforged.Config.Scouting.MaxTileDistance);
	::BBTest.assert(tile != null, "could not find free nearby tile");

	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", tile, ::Const.FactionType.Orcs);
	local oldVision = player.m.VisionRadius;
	local wasPaused = ::World.State.isPaused();

	player.setVisionRadius(1.0);
	::World.State.setPause(false);
	yield ::BBTest.waitUntil(@(_c) _c.Loc.isHiddenToPlayer(), 10000, "location goes out of vision", { Loc = loc });
	::World.State.setPause(wasPaused);

	local err = null;
	try
	{
		loc.RF_updateScouting(1.0, true, 1.0);
		::BBTest.assert(loc.RF_getScoutingScoreFaction() > 0.0, "scouting should progress without vision");

		local bars = captureOverlayBars();
		::BBTest.assert(loc.isHiddenToPlayer(), "location should still be out of vision");
		::BBTest.assert(bars != null, "overlay should send bars for a location out of vision");
		local hasBar = false;
		foreach (b in bars)
		{
			if (b.id == loc.getID())
				hasBar = true;
		}
		::BBTest.assert(hasBar, "location out of vision should have a bar");

		// Undiscovered locations must not be given away
		loc.setDiscovered(false);
		::BBTest.assert(::Reforged.ScoutingOverlay.getNearbyScoutableLocations().find(loc) == null, "undiscovered location should not have a bar");
	}
	catch (_e)
	{
		err = _e;
	}

	player.setVisionRadius(oldVision);
	devSetting.set(oldDev);
	loc.die();
	if (err != null)
		throw err;
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("location scouting: intel about an expired garrison is lost while away", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);

	local nearLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", findTileAtDistance(playerTile, 1, 2), ::Const.FactionType.Orcs);
	local farLoc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", findTileAtDistance(playerTile, 8, 12), ::Const.FactionType.Orcs);

	local err = null;
	try
	{
		foreach (loc in [nearLoc, farLoc])
		{
			loc.createDefenders();
			loc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
			loc.getFlags().set("RF_ScoutingFactionRevealed", true);
			loc.getFlags().set("RF_ScoutingScoreGarrison", 80.0);
			loc.m.DefenderSpawnDay = ::World.getTime().Days - 9;
			if (loc.m.DefenderSpawnDay == 0)
				loc.m.DefenderSpawnDay = -1; // 0 means never spawned
			loc.RF_updateScouting(0.01, false, 1.0);
			::BBTest.assert(loc.RF_getScoutingScoreGarrison() > 79.0, "garrison that isn't expired should keep its score");

			loc.m.DefenderSpawnDay = ::World.getTime().Days - 10;
			loc.RF_updateScouting(0.01, false, 1.0);
		}
		::BBTest.assertNear(80.0, nearLoc.RF_getScoutingScoreGarrison(), 0.01, "a player nearby watches the replacement");
		::BBTest.assertNear(0.0, farLoc.RF_getScoutingScoreGarrison(), 0.01, "expired garrison should lose its score while away");
		::BBTest.assert(farLoc.RF_isScoutingFactionRevealed(), "the faction stays revealed");

		// A garrison that hasn't spawned yet isn't expired
		farLoc.m.Troops = [];
		farLoc.getFlags().set("RF_ScoutingScoreGarrison", 80.0);
		farLoc.RF_updateScouting(0.01, false, 1.0);
		::BBTest.assert(farLoc.RF_getScoutingScoreGarrison() > 79.0, "garrison that never spawned should keep its score");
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

::BBTest.add("location scouting: abandoned camp isn't given away before its faction is scouted", function() {
	local playerTile = ::World.State.getPlayer().getTile();
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	devSetting.set(false);
	local cfg = ::Reforged.Config.Scouting;
	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", findTileAtDistance(playerTile, 1, 2), ::Const.FactionType.Orcs);

	local err = null;
	try
	{
		loc.clearTroops();
		loc.setResources(0);

		::BBTest.assert(loc.RF_isScoutable(), "abandoned camp should be scoutable");
		local tt = loc.getTooltip();
		::BBTest.assert(hasTooltipText(tt, "Unknown garrison"), "unscouted abandoned camp should look like any other");
		::BBTest.assertEq("Camp nearby to scout the garrison", findTooltipEntryByID(tt, 22).text);

		loc.RF_updateScouting(cfg.FactionDurationSeconds * 0.5, true, 1.0);
		::BBTest.assertNear(0.0, loc.RF_getScoutingScoreGarrison(), 0.01, "must not be given away at 50% faction");

		loc.RF_updateScouting(cfg.FactionDurationSeconds, true, 1.0);
		tt = loc.getTooltip();
		::BBTest.assert(hasTooltipText(tt, "No garrison"), "scouted abandoned camp should say so");
		::BBTest.assert(!hasTooltipText(tt, "Unknown garrison"), "Unknown garrison should be replaced");
		::BBTest.assertEq("Scouted", findTooltipEntryByID(tt, 22).text);
		::BBTest.assertEq(true, ::Reforged.ScoutingOverlay.getBarUIData(loc, ::Reforged.ScoutingOverlay.getCameraState(), true).complete, "bar should be complete");

		// Defenders that move in later aren't known
		loc.setResources(150);
		loc.createDefenders();
		::BBTest.assert(loc.m.Troops.len() != 0, "defenders should have spawned");
		::BBTest.assertNear(0.0, loc.RF_getScoutingScoreGarrison(), 0.01, "new defenders must not be revealed");

		// Legendary locations that only have an event have neither troops nor a spawn list
		loc.m.Troops = [];
		loc.m.DefenderSpawnList = null;
		::BBTest.assert(!loc.RF_isScoutable(), "location without troops and spawn list should not be scoutable");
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

// A separate function because closures can't read the locals of a generator (a test that yields)
local function checkDevSpawnsInfoPause()
{
	local playerTile = ::World.State.getPlayer().getTile();
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local oldDev = devSetting.getValue();
	local assets = ::World.Assets;
	local oldTime = assets.m.RF_LastScoutingUpdateTime;
	local loc = spawnTestLocation("scripts/entity/world/locations/orc_ruins_location", findTileAtDistance(playerTile, 8, 12), ::Const.FactionType.Orcs);

	local err = null;
	try
	{
		local now = ::Time.getVirtualTimeF();
		// Returns how much the garrison score decays in one update after a second
		local update = function( _dev )
		{
			devSetting.set(_dev);
			loc.getFlags().set("RF_ScoutingScoreFaction", 100.0);
			loc.getFlags().set("RF_ScoutingFactionRevealed", true);
			loc.getFlags().set("RF_ScoutingScoreGarrison", 60.0);
			assets.m.RF_LastScoutingUpdateTime = now - 1.0;
			assets.RF_updateLocationScouting();
			::BBTest.assertNear(now, assets.m.RF_LastScoutingUpdateTime, 0.01, "the time should advance either way");
			return 60.0 - loc.RF_getScoutingScoreGarrison();
		}
		::BBTest.assertNear(0.0, update(true), 0.0001, "no decay while the setting is on");
		::BBTest.assert(update(false) > 0.0, "decay while the setting is off");
	}
	catch (_e)
	{
		err = _e;
	}

	assets.m.RF_LastScoutingUpdateTime = oldTime;
	devSetting.set(oldDev);
	loc.die();
	if (err != null)
		throw err;
}

::BBTest.add("location scouting: Dev_SpawnsInfo pauses scouting", function() {
	// The test goes back one second, and virtual time restarts when a campaign is loaded
	local wasPaused = ::World.State.isPaused();
	::World.State.setPause(false);
	yield ::BBTest.waitUntil(@(_c) ::Time.getVirtualTimeF() > 1.5, 10000, "virtual time to advance", {});
	::World.State.setPause(wasPaused);

	checkDevSpawnsInfoPause();
}, { Phase = ::BBTest.Phase.World });
