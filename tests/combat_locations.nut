// Runtime tests for which locations and parties join a world map combat

// A land tile with a land neighbor and no entities anywhere near, so only the test's own entities can join
local function findEmptySpot()
{
	local isLand = @(_t) !_t.IsOccupied && _t.Type != ::Const.World.TerrainType.Ocean && _t.Type != ::Const.World.TerrainType.Impassable;
	local size = ::World.getMapSize();
	for (local x = 5; x < size.X - 5; x++)
	{
		for (local y = 5; y < size.Y - 5; y++)
		{
			local t = ::World.getTileSquare(x, y);
			if (!isLand(t) || !t.hasNextTile(0) || !isLand(t.getNextTile(0)))
				continue;

			if (::World.getAllEntitiesAtPos(t.Pos, 800.0).len() == 0)
				return t;
		}
	}
	::BBTest.fail("no empty spot found");
}

// Runs _func(scene) with the player on an empty spot and removes everything again afterwards
local function runScene( _func )
{
	local state = ::World.State;
	local player = state.getPlayer();
	local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
	local old = {
		Pos = player.getPos(),
		Dev = devSetting.getValue(),
		Parties = state.m.PartiesInCombat,
		LastEntered = state.m.LastEnteredLocation
	};
	local tile = findEmptySpot();
	local scene = {
		Tile = tile,
		Pos = tile.Pos,
		Entities = [],

		// _name is used as banner, so the dialog and the combat properties can be compared by name
		function add( _entity, _name, _dx )
		{
			this.Entities.push(_entity);
			_entity.setPos(::createVec(this.Pos.X + _dx, this.Pos.Y));
			_entity.getBanner = @() _name;
			_entity.onBeforeCombatStarted();
			::BBTest.assert(_entity.getTroops().len() != 0, _name + " has no troops");
			return _entity;
		}

		function addLocation( _name, _dx, _script = "orc_ruins_location", _factionType = null )
		{
			local loc = ::World.spawnLocation("scripts/entity/world/locations/" + _script, this.Tile.Coords);
			loc.setFaction(::World.FactionManager.getFactionOfType(_factionType == null ? ::Const.FactionType.Orcs : _factionType).getID());
			loc.setDiscovered(true);
			loc.onSpawned();
			return this.add(loc, _name, _dx);
		}

		function addUnique( _name, _dx )
		{
			local loc = this.addLocation(_name, _dx, "legendary/black_monolith_location", ::Const.FactionType.Undead);
			loc.setAttackable(true);
			return loc;
		}

		function addParty( _name, _dx )
		{
			local faction = ::World.FactionManager.getFactionOfType(::Const.FactionType.Orcs);
			return this.add(faction.spawnEntity(this.Tile, "Orc Patrol", false, ::Const.World.Spawn.OrcRaiders, 100), _name, _dx);
		}

		// Checks the enemies in the combat dialog and in the combat properties after _engage()
		function check( _expected, _engage, _what )
		{
			local state = ::World.State;
			local dialog = state.m.CombatDialog;
			local origShow = dialog.show;
			local banners = null;
			local err = null;
			_engage();
			dialog.show = function( _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText = "Cancel" )
			{
				banners = _enemyBanners;
			};
			try
			{
				state.showCombatDialog();
			}
			catch (_e)
			{
				err = _e;
			}
			dialog.show = origShow;
			if (state.m.MenuStack.hasBacksteps())
				state.m.MenuStack.pop(true);
			if (err != null)
				throw err;

			::BBTest.assert(banners != null, _what + ": no combat dialog");
			::BBTest.assertEq(_expected, this.join(banners), _what + " (dialog)");
			::BBTest.assertEq(null, state.m.RF_CombatTarget, _what + ": closing the dialog should clear the target");

			_engage();
			local parties = state.getLocalCombatProperties(state.getPlayer().getPos()).Parties;
			::BBTest.assertEq(_expected, this.join(parties.map(@(_p) _p.getBanner())), _what + " (properties)");
		}

		function join( _names )
		{
			_names = clone _names;
			_names.sort();
			local ret = "";
			foreach (n in _names)
				ret += (ret == "" ? "" : " ") + n;
			return ret;
		}
	};

	local err = null;
	try
	{
		devSetting.set(true); // all locations show their defenders, so the dialog lists every banner
		state.m.PartiesInCombat = [];
		state.m.RF_CombatTarget = null;
		player.setPos(scene.Pos);
		_func(scene);
	}
	catch (_e)
	{
		err = _e;
	}

	foreach (e in scene.Entities)
		e.die();
	state.m.CombatProperties = null;
	state.m.PartiesInCombat = old.Parties;
	state.m.LastEnteredLocation = old.LastEntered;
	state.m.RF_CombatTarget = null;
	player.setPos(old.Pos);
	devSetting.set(old.Dev);
	if (err != null)
		throw err;
}

// Enters the location the way a click does, without opening a screen
local function enterOnly( _location )
{
	_location.m.IsVisited = true;
	_location.setOnEnterCallback(@(_l) null);
	::BBTest.assertEq(true, ::World.State.enterLocation(_location));
}

::BBTest.add("combat locations: only the nearest regular location joins", function() {
	runScene(function( _s ) {
		local near = _s.addLocation("Near", 10);
		local far = _s.addLocation("Far", -40);
		local party = _s.addParty("Party", 20);

		_s.check("Near Party", @() near.onEnteringCombatWithPlayer(), "attack near camp");
		_s.check("Near Party", @() party.onEnteringCombatWithPlayer(), "attack party");
		_s.check("Near Party", @() party.onEnteringCombatWithPlayer(false), "attacked by party");
		_s.check("Near Party", @() enterOnly(far), "farther camp entered before");
		_s.check("Near Party", @() null, "no target");

		far.setPos(::createVec(_s.Pos.X + 5, _s.Pos.Y));
		_s.check("Far Party", @() near.onEnteringCombatWithPlayer(), "other camp is nearer");
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: the location on the player's tile wins over a nearer one on the next tile", function() {
	runScene(function( _s ) {
		local here = _s.addLocation("Here", 0);
		local next = _s.addLocation("Next", 0);
		local from = _s.Tile.Pos;
		local to = _s.Tile.getNextTile(0).Pos;
		local at = @(_f) ::createVec(from.X + (to.X - from.X) * _f, from.Y + (to.Y - from.Y) * _f);
		local f = 0.0;
		while (f < 1.0 && ::World.getTile(::World.worldToTile(at(f + 0.01))).isSameTileAs(_s.Tile))
			f += 0.01;

		::World.State.getPlayer().setPos(at(f - 0.02));
		next.setPos(at(f + 0.05));
		::BBTest.assert(!next.getTile().isSameTileAs(_s.Tile), "Next should be on the next tile");
		_s.check("Here", @() here.onEnteringCombatWithPlayer(), "attack from the edge of the tile");
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: unique locations only fight alone and when attacked", function() {
	runScene(function( _s ) {
		local unique = _s.addUnique("Unique", 5);
		local party = _s.addParty("Party", 20);
		_s.check("Party", @() party.onEnteringCombatWithPlayer(), "attack party near unique location");

		local camp = _s.addLocation("Camp", 30);
		_s.addUnique("Unique2", 2);
		_s.check("Camp Party", @() party.onEnteringCombatWithPlayer(), "attack party near camp and unique locations");
		_s.check("Camp Party", @() camp.onEnteringCombatWithPlayer(), "attack camp near unique locations");
		_s.check("Unique", @() unique.onEnteringCombatWithPlayer(), "attack unique location");
		_s.check("Unique", @() enterOnly(unique), "unique location with an enter event");

		_s.check("Unique", function() {
			party.setCombatID(999999);
			unique.onEnteringCombatWithPlayer();
		}, "attack unique location next to an ongoing battle");
		party.setCombatID(0);

		_s.check("Camp Party", function() {
			enterOnly(unique);
			party.onEnteringCombatWithPlayer(false);
		}, "attacked by party after entering the unique location");
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: parties can be fought at a holy site", function() {
	runScene(function( _s ) {
		local site = ::World.spawnLocation("scripts/entity/world/locations/legendary/meteorite_location", _s.Tile.Coords);
		_s.Entities.push(site);
		site.setFaction(::World.FactionManager.getFactionOfType(::Const.FactionType.Orcs).getID());
		_s.addParty("Party", 20);
		_s.check("Party", @() enterOnly(site), "enter holy site");
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: ongoing battle with the doubled radius", function() {
	runScene(function( _s ) {
		local party = _s.addParty("Party", 20);
		local unique = _s.addUnique("Unique", 150);
		local engage = function() {
			party.setCombatID(999999);
			unique.onEnteringCombatWithPlayer();
		};
		_s.check("Party", engage, "unique target outside the normal radius");

		_s.addLocation("Outer", -150);
		_s.check("Outer Party", engage, "camp in the doubled radius joins as in vanilla");

		_s.addLocation("Inner", 60);
		_s.check("Inner Party", engage, "only the inner camp joins");
		party.setCombatID(0);
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: target tracking and restoring getAllEntitiesAtPos", function() {
	runScene(function( _s ) {
		local state = ::World.State;
		local a = _s.addLocation("A", 10);
		local b = _s.addLocation("B", 20);
		local original = ::World.getAllEntitiesAtPos;

		a.onEnteringCombatWithPlayer();
		state.m.CombatProperties = {}; // vanilla refuses to enter a location now
		::BBTest.assertEq(false, state.enterLocation(b));
		state.m.CombatProperties = null;
		::BBTest.assert(::MSU.isEqual(state.m.RF_CombatTarget, a), "refused enterLocation should keep the target");

		_s.check("A", @() a.onEnteringCombatWithPlayer(), "two camps");
		::BBTest.assert(::World.getAllEntitiesAtPos == original, "restored after gathering");

		a.onEnteringCombatWithPlayer();
		state.stunPartiesNearPlayer();
		::BBTest.assert(::MSU.isEqual(state.m.RF_CombatTarget, a), "stunning parties should keep the target");

		local count = { Here = 0, Elsewhere = 0 };
		local thrown = false;
		try
		{
			state.RF_callWithCombatFilter(_s.Pos, function() {
				count.Here = ::World.getAllEntitiesAtPos(_s.Pos, 100.0).len();
				count.Elsewhere = ::World.getAllEntitiesAtPos(::createVec(_s.Pos.X + 1, _s.Pos.Y), 100.0).len();
				throw "test";
			});
		}
		catch (_e)
		{
			thrown = _e == "test";
		}
		::BBTest.assert(thrown, "the error should be passed on");
		// The filter is deliberately not removed after an error, so that the game visibly breaks and players report it
		::World.getAllEntitiesAtPos = original;
		::BBTest.assertEq(2, count.Here, "player and one camp");
		::BBTest.assertEq(3, count.Elsewhere, "other positions are not filtered");
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: a location without defenders doesn't keep a camp out", function() {
	runScene(function( _s ) {
		local empty = _s.addLocation("Empty", 5);
		empty.m.Troops = [];
		empty.m.IsSpawningDefenders = false;
		empty.m.IsDestructible = false; // like a town; vanilla destroys other undefended locations when they join a combat
		local party = _s.addParty("Party", 20);
		local engage = @() party.onEnteringCombatWithPlayer();

		_s.check("Party", engage, "only an undefended location");
		::BBTest.assertEq(true, ::World.State.getLocalCombatProperties(_s.Pos).IsAttackingLocation, "a lone undefended location still counts, as in vanilla");

		_s.addLocation("Far", 60);
		_s.addLocation("Near", 30);
		_s.check("Near Party", engage, "undefended location and two camps");

		// Undefended locations have no banner in the dialog and the properties
		_s.check("Party", @() empty.onEnteringCombatWithPlayer(), "attack the undefended location next to two camps");
		_s.check("Party", @() enterOnly(empty), "enter the undefended location next to two camps");
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: no other location replaces one that forfeited in the dialog", function() {
	runScene(function( _s ) {
		local state = ::World.State;
		local dialog = state.m.CombatDialog;
		// Shows the dialog for an attack on _location and gathers the combatants while it is still open, like engaging does
		local engage = function( _location )
		{
			_location.m.Troops = [];
			_location.m.IsSpawningDefenders = false;
			_location.onEnteringCombatWithPlayer();
			local origShow = dialog.show;
			local banners = null;
			local ret = null;
			local err = null;
			dialog.show = function( _entities, _allyBanners, _enemyBanners, _allowDisengage, _allowFormationPicking, _text, _image, _disengageText = "Cancel" )
			{
				banners = _enemyBanners;
			};
			try
			{
				state.showCombatDialog();
				ret = state.getLocalCombatProperties(state.m.EngageCombatPos).Parties.map(@(_p) _p.getBanner());
			}
			catch (_e)
			{
				err = _e;
			}
			dialog.show = origShow;
			if (state.m.MenuStack.hasBacksteps())
				state.m.MenuStack.pop(true);
			if (err != null)
				throw err;

			::BBTest.assertEq(false, _location.isAlive(), "the undefended location should have forfeited");
			::BBTest.assertEq(null, state.m.RF_CombatChoice, "closing the dialog should clear the choice");
			return { Dialog = _s.join(banners), Properties = _s.join(ret) };
		}

		_s.addLocation("Camp", 30);
		local result = engage(_s.addLocation("Empty", 5));
		::BBTest.assertEq("", result.Dialog, "enter an empty camp (dialog)");
		::BBTest.assertEq("", result.Properties, "enter an empty camp (properties)");

		_s.addParty("Party", 20);
		result = engage(_s.addLocation("Empty2", 5));
		::BBTest.assertEq("Party", result.Dialog, "enter an empty camp near a party (dialog)");
		::BBTest.assertEq("Party", result.Properties, "enter an empty camp near a party (properties)");

		local unique = _s.addUnique("Unique", 5);
		unique.m.IsDestructible = true;
		unique.onBeforeCombatStarted = function() { this.location.onBeforeCombatStarted(); }; // Reforged adds troops here
		result = engage(unique);
		::BBTest.assertEq("", result.Dialog, "attack an empty unique location (dialog)");
		::BBTest.assertEq("", result.Properties, "attack an empty unique location (properties)");

		_s.check("Camp Party", @() null, "the camp joins the next combat again");
	});
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("combat locations: leaving through an enter event clears the target", function() {
	runScene(function( _s ) {
		local state = ::World.State;
		local events = ::World.Events;
		local unique = _s.addUnique("Unique", 5);
		local oldEventID = events.m.LastEventID;
		local oldCombatShow = state.m.CombatDialog.show;
		local oldEventShow = state.m.EventScreen.show;
		local kept = {};

		// Chooses an option of a fake enter event; _onOption is what the option does
		local choose = function( _onOption )
		{
			enterOnly(unique);
			state.m.MenuStack.push(function() {}, function() { return true; });
			events.m.ActiveEvent = {
				function getID() { return "event.rf_test"; }
				function clear() {}
				function processInput( _option ) { return _onOption(); }
			};
			events.processInput(0);
			local ret = ::MSU.isEqual(state.m.RF_CombatTarget, unique);
			events.m.ActiveEvent = null;
			while (state.m.MenuStack.hasBacksteps())
				state.m.MenuStack.pop(true);
			return ret;
		}

		local err = null;
		state.m.CombatDialog.show = function( ... ) {};
		state.m.EventScreen.show = function( ... ) {};
		try
		{
			kept.Leave <- choose(@() false);
			kept.NextScreen <- choose(@() true);
			kept.Fight <- choose(function() {
				::World.Events.showCombatDialog(true, true, true);
				return true;
			});
		}
		catch (_e)
		{
			err = _e;
		}
		state.m.CombatDialog.show = oldCombatShow;
		state.m.EventScreen.show = oldEventShow;
		events.m.ActiveEvent = null;
		events.m.LastEventID = oldEventID;
		while (state.m.MenuStack.hasBacksteps())
			state.m.MenuStack.pop(true);
		if (err != null)
			throw err;

		::BBTest.assertEq(false, kept.Leave, "leaving should clear the target");
		::BBTest.assertEq(true, kept.NextScreen, "the next screen of the event should keep the target");
		::BBTest.assertEq(true, kept.Fight, "starting the combat should keep the target");
	});
}, { Phase = ::BBTest.Phase.World });

// Waits for _func without failing the test on a timeout, so the test can clean up first
local function waitOrGiveUp( _func, _seconds, _what )
{
	return ::BBTest.waitUntil(@(_c) _c.Func() || ::Time.getRealTimeF() > _c.Deadline, (_seconds + 10) * 1000, _what, {
		Func = _func,
		Deadline = ::Time.getRealTimeF() + _seconds
	});
}

// Engages an undefended camp next to a defended one through the real dialog
local function addEmptyCampTest( _isShowingDefenders )
{
	::BBTest.add("combat locations: engaging an empty camp that " + (_isShowingDefenders ? "shows" : "hides") + " its defenders returns to the world map", function() {
		local isDialogReady = @() ::World.State.m.CombatDialog.isVisible() && !::World.State.m.CombatDialog.isAnimating();
		local isDialogClosed = @() !::World.State.m.CombatDialog.isVisible() && !::World.State.m.CombatDialog.isAnimating();
		local state = ::World.State;
		local player = state.getPlayer();
		local oldPos = player.getPos();
		local devSetting = ::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo");
		local oldDev = devSetting.getValue();
		local tile = findEmptySpot();
		local orcs = ::World.FactionManager.getFactionOfType(::Const.FactionType.Orcs).getID();
		local camps = [];
		foreach (t in [tile, tile.getNextTile(0)])
		{
			local camp = ::World.spawnLocation("scripts/entity/world/locations/orc_ruins_location", t.Coords);
			camp.setFaction(orcs);
			camp.onSpawned();
			camps.push(camp);
		}
		local empty = camps[0];
		local defended = camps[1];
		defended.setPos(::createVec(tile.Pos.X + 30, tile.Pos.Y));
		defended.onBeforeCombatStarted();
		empty.m.Troops = [];
		empty.setResources(0);
		empty.m.IsShowingDefenders = _isShowingDefenders;
		devSetting.set(false); // it makes all locations show their defenders
		player.setPos(tile.Pos);

		// Only collect the results here and check them after the cleanup
		local result = { Dialog = false, Closed = false, Loading = false, WorldVisible = false, Backsteps = true };
		empty.onEnteringCombatWithPlayer();
		state.showCombatDialog();
		yield waitOrGiveUp(isDialogReady, 10, "the combat dialog");
		result.Dialog = isDialogReady();
		if (result.Dialog)
		{
			state.combat_dialog_module_onEngagePressed();
			result.Loading = ::LoadingScreen.isVisible() || ::LoadingScreen.isAnimating();
			yield waitOrGiveUp(isDialogClosed, 10, "the combat dialog to close");
			yield ::BBTest.waitMs(1000);
			result.Closed = isDialogClosed();
			result.Loading = result.Loading || ::LoadingScreen.isVisible() || ::LoadingScreen.isAnimating();
			result.WorldVisible = state.isVisible() && state.m.WorldScreen.isVisible();
			result.Backsteps = state.m.MenuStack.hasBacksteps();
		}
		local isEmptyAlive = empty.isAlive();
		local isDefendedAlive = defended.isAlive();

		if (state.m.MenuStack.hasBacksteps())
			state.m.MenuStack.pop(true);
		state.m.RF_CombatTarget = null;
		player.setPos(oldPos);
		devSetting.set(oldDev);
		foreach (camp in camps)
		{
			if (camp.isAlive())
				camp.die();
		}

		::BBTest.assert(result.Dialog, "the combat dialog didn't open");
		::BBTest.assertEq(false, result.Loading, "the loading screen shouldn't be shown");
		::BBTest.assert(result.Closed, "the combat dialog should be closed");
		::BBTest.assertEq(false, result.Backsteps, "the menu stack should be empty");
		::BBTest.assert(result.WorldVisible, "the world map and its UI should be visible");
		::BBTest.assertEq(false, isEmptyAlive, "the empty camp should have forfeited");
		::BBTest.assertEq(true, isDefendedAlive, "the defended camp should be left alone");
	}, { Phase = ::BBTest.Phase.World });
}
addEmptyCampTest(true);
addEmptyCampTest(false);

::BBTest.add("combat locations: engaging a unique location through the dialog starts the combat with only that location", function() {
	local isDialogReady = @() ::World.State.m.CombatDialog.isVisible() && !::World.State.m.CombatDialog.isAnimating();
	local isCombatReady = @() ::BBTest.isInCombat() && !::LoadingScreen.isVisible() && ::Tactical.TurnSequenceBar.getActiveEntity() != null;
	local state = ::World.State;
	local player = state.getPlayer();
	local oldPos = player.getPos();
	local tile = findEmptySpot();
	local orcs = ::World.FactionManager.getFactionOfType(::Const.FactionType.Orcs);
	local party = orcs.spawnEntity(tile, "Orc Patrol", false, ::Const.World.Spawn.OrcRaiders, 100);
	local unique = ::World.spawnLocation("scripts/entity/world/locations/legendary/black_monolith_location", tile.Coords);
	unique.setFaction(::World.FactionManager.getFactionOfType(::Const.FactionType.Undead).getID());
	unique.setAttackable(true);
	unique.onSpawned();
	player.setPos(tile.Pos);

	// Only collect the results here and check them after the cleanup
	local result = { Dialog = false, KeptInDialog = false, Combat = false, NumParties = 0, IsUnique = false, ClearedByDialog = false, ClearedByCombat = false };
	unique.onEnteringCombatWithPlayer();
	state.showCombatDialog();
	yield waitOrGiveUp(isDialogReady, 10, "the combat dialog");
	result.Dialog = isDialogReady();
	result.KeptInDialog = ::MSU.isEqual(state.m.RF_CombatTarget, unique);

	if (result.Dialog)
	{
		state.combat_dialog_module_onEngagePressed();
		yield waitOrGiveUp(isCombatReady, 60, "the combat to load");
		result.Combat = isCombatReady();
	}

	if (result.Combat)
	{
		local parties = ::Tactical.State.getStrategicProperties().Parties;
		result.NumParties = parties.len();
		result.IsUnique = parties.len() != 0 && ::MSU.isEqual(parties[0], unique);
		result.ClearedByDialog = state.m.RF_CombatTarget == null;

		// Combats without a dialog leave the target set until they end
		state.m.RF_CombatTarget = ::MSU.asWeakTableRef(unique);
		yield ::BBTest.endCombat();
		result.ClearedByCombat = state.m.RF_CombatTarget == null;
	}
	else if (state.m.MenuStack.hasBacksteps())
	{
		state.m.MenuStack.pop(true);
	}

	state.m.RF_CombatTarget = null;
	player.setPos(oldPos);
	if (party.isAlive())
		party.die();
	if (unique.isAlive())
		unique.die();

	::BBTest.assert(result.Dialog, "the combat dialog didn't open");
	::BBTest.assert(result.KeptInDialog, "the target should be kept while the dialog is open");
	::BBTest.assert(result.Combat, "the combat didn't load");
	::BBTest.assertEq(1, result.NumParties);
	::BBTest.assert(result.IsUnique, "only the unique location should be in the combat");
	::BBTest.assert(result.ClearedByDialog, "closing the dialog should clear the target");
	::BBTest.assert(result.ClearedByCombat, "the end of the combat should clear the target");
}, { Phase = ::BBTest.Phase.World });
