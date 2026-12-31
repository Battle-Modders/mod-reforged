// Skills whose effect on the hit-chances depends on the selected path (actor.getPreviewMovement of Modular Vanilla)

local tactical = { Phase = ::BBTest.Phase.Tactical, FreshBattle = true };
local overlay = ::Reforged.HitchanceOverlay;

local function setting( _id )
{
	return ::Reforged.Mod.ModSettings.getSetting(_id);
}

local function addSkill( _actor, _script )
{
	local skill = ::new(_script);
	_actor.getSkills().removeByID(skill.getID());
	_actor.getSkills().add(skill);
	return _actor.getSkills().getSkillByID(skill.getID());
}

local function equip( _actor, _script )
{
	local items = _actor.getItems();
	foreach (slot in [::Const.ItemSlot.Mainhand, ::Const.ItemSlot.Offhand])
	{
		local old = items.getItemAtSlot(slot);
		if (old != null && old != -1)
			items.unequip(old);
	}
	items.equip(::new(_script));
}

// A mouse event whose position is on _tile, or null if the tile isn't on the screen
local function getMouseEvent( _tile )
{
	local mode = ::Settings.getVideoMode();
	for (local x = 10; x < mode.Width; x += 25)
	{
		for (local y = 10; y < mode.Height; y += 25)
		{
			local coords = ::Tactical.screenToTile(x, y);
			if (coords.X >= 0 && coords.Y >= 0 && ::Tactical.isValidTile(coords.X, coords.Y) && ::Tactical.getTile(coords).ID == _tile.ID)
				return { function getX() { return x; }, function getY() { return y; } };
		}
	}
	return null;
}

// Clicks _tile like the player does while no action or a path is selected
local function click( _bro, _tile )
{
	local event = getMouseEvent(_tile);
	::BBTest.assert(event != null, "the tile isn't on the screen");
	if (::Tactical.State.m.CurrentActionState == null)
		::Tactical.State.computeEntityPath(_bro, event);
	else
		::Tactical.State.executeEntityTravel(_bro, event);
}

// An empty tile at _toEnemy tiles from _enemy and _toTile tiles from _tile, away from the other enemies
local function findTile( _enemy, _toEnemy, _tile = null, _toTile = 0 )
{
	local size = ::Tactical.getMapSize();
	for (local x = 1; x < size.X - 1; x++)
	{
		for (local y = 1; y < size.Y - 1; y++)
		{
			local t = ::Tactical.getTileSquare(x, y);
			if (!t.IsEmpty || t.getDistanceTo(_enemy.getTile()) != _toEnemy || (_tile != null && t.getDistanceTo(_tile) != _toTile) || ::Math.abs(t.Level - _enemy.getTile().Level) > 1)
				continue;

			local isFree = true;
			foreach (e in ::BBTest.getEnemies())
			{
				if (e.getID() != _enemy.getID() && e.getTile().getDistanceTo(t) <= 1)
					isFree = false;
			}
			if (isFree)
				return t;
		}
	}
	return null;
}

local function isTravelOver()
{
	return !::Tactical.getNavigator().IsTravelling;
}

// Waits for a brother's turn and places him on a tile returned by findTile(enemy, _distance). Fills _ctx with Bro and Enemy.
local function prepare( _ctx, _distance, _weapon )
{
	yield ::BBTest.waitUntil(@() ::BBTest.getActiveEntity() != null && ::BBTest.getActiveEntity().isPlayerControlled() && !::Tactical.State.isInputLocked(), 60000, "a brother's turn");
	setting("HitchanceDisplay_Mode").set("Overlay");
	setting("HitchanceDisplay_Shown").set("All");
	setting("HitchanceDisplay_ZOCAttacks").set("Always");
	_ctx.Bro <- ::BBTest.getActiveEntity();
	_ctx.Enemy <- ::BBTest.getEnemies()[0];
	equip(_ctx.Bro, _weapon);
	::BBTest.setUnlimited(_ctx.Bro);

	// Move the other enemies out of the way
	foreach (e in ::BBTest.getEnemies())
	{
		if (e.getID() != _ctx.Enemy.getID() && e.getTile().getDistanceTo(_ctx.Enemy.getTile()) < 7)
			yield ::BBTest.placeAt(e, findTile(_ctx.Enemy, 7));
	}
	yield ::BBTest.waitUntil(isTravelOver, 5000, "the enemies to be moved");

	local tile = findTile(_ctx.Enemy, _distance);
	::BBTest.assert(tile != null, "no tile at a distance of " + _distance);
	if (_ctx.Bro.getTile().ID != tile.ID)
		yield ::BBTest.placeAt(_ctx.Bro, tile);
	yield ::BBTest.waitUntil(isTravelOver, 5000, "the movement to end");
	::Tactical.getCamera().moveTo(_ctx.Enemy);
	yield ::BBTest.waitMs(1500);
}

// Computes the snapshot for _tile and records the results of hasEnemy of _perk in the meantime.
// Returns { Snapshot, Now = [results for the current tile], Then = [results for the destination] }.
local function computeAndRecord( _bro, _perk, _tile )
{
	local ret = { Snapshot = null, Now = [], Then = [] };
	local original = _perk.hasEnemy.bindenv(_perk);
	_perk.hasEnemy = function( _actor ) {
		local result = original(_actor);
		(_bro.getPreviewMovement() == null ? ret.Now : ret.Then).push(result);
		return result;
	};
	ret.Snapshot = overlay.compute({ Entity = _bro, Mode = "Move", IsPreview = true, Tile = _tile, Skill = null });
	_perk.hasEnemy = original;
	return ret;
}

local function assertAll( _expected, _results, _what )
{
	::BBTest.assert(_results.len() != 0, "not evaluated: " + _what);
	foreach (r in _results)
	{
		::BBTest.assertEq(_expected, r);
	}
}

local approach = "scripts/skills/perks/perk_rf_formidable_approach";

::BBTest.add("movement preview: Formidable Approach, same as after the movement", function() {
	local c = {};
	foreach (w in prepare(c, 2, "scripts/items/weapons/greatsword"))
		yield w;
	local perk = addSkill(c.Bro, approach), enemyPerk = addSkill(c.Enemy, approach);
	local dest = findTile(c.Enemy, 1, c.Bro.getTile(), 1);
	::BBTest.assert(dest != null, "no destination");

	click(c.Bro, dest);
	local mine = computeAndRecord(c.Bro, perk, dest), theirs = computeAndRecord(c.Bro, enemyPerk, dest);
	assertAll(true, mine.Then, "perk at the destination");
	assertAll(true, theirs.Then, "perk of the enemy at the destination");
	::BBTest.assertEq(0, perk.m.Enemies.len());
	::BBTest.assertEq(0, enemyPerk.m.Enemies.len());
	local entry = mine.Snapshot.EntriesByID[c.Enemy.getID()];
	local toHit = entry.ToHit, skill = entry.ToHitSkill.get();

	click(c.Bro, dest);
	yield ::BBTest.waitUntil(@(_c) _c.Bro.getTile().ID == _c.Tile.ID && !::Tactical.getNavigator().IsTravelling, 10000, "the movement to end", { Bro = c.Bro, Tile = dest });
	yield ::BBTest.waitMs(500);
	::BBTest.assert(perk.hasEnemy(c.Enemy) && enemyPerk.hasEnemy(c.Bro), "not registered by the movement");
	::BBTest.assertEq(skill.getHitchance(c.Enemy), toHit);
}, tactical);

::BBTest.add("movement preview: Formidable Approach, destination out of reach", function() {
	local c = {};
	foreach (w in prepare(c, 4, "scripts/items/weapons/greatsword"))
		yield w;
	local perk = addSkill(c.Bro, approach);
	local dest = findTile(c.Enemy, 1, c.Bro.getTile(), 3);
	::BBTest.assert(dest != null, "no destination");

	foreach (ap in [4, 0])
	{
		c.Bro.setActionPoints(ap);
		click(c.Bro, dest);
		::BBTest.assertNotEq(dest.ID, c.Bro.getPreviewMovement().End.ID);
		assertAll(true, computeAndRecord(c.Bro, perk, dest).Then, "perk at the destination with " + ap + " AP");
		::Tactical.State.cancelEntityPath(c.Bro);
	}
}, tactical);

::BBTest.add("movement preview: Formidable Approach, stepping back", function() {
	local c = {};
	foreach (w in prepare(c, 1, "scripts/items/weapons/billhook"))
		yield w;
	local perk = addSkill(c.Bro, approach);
	perk.registerEnemy(c.Enemy);
	::BBTest.assert(perk.hasEnemy(c.Enemy), "not registered");
	local dest = findTile(c.Enemy, 2, c.Bro.getTile(), 1);
	::BBTest.assert(dest != null, "no destination");

	click(c.Bro, dest);
	local result = computeAndRecord(c.Bro, perk, dest);
	assertAll(true, result.Now, "perk at the current tile");
	assertAll(false, result.Then, "perk at the destination");
	::BBTest.assert(c.Bro.getPreviewMovement() != null, "preview movement lost");
	::Tactical.State.cancelEntityPath(c.Bro);
	::BBTest.assert(perk.hasEnemy(c.Enemy), "registration lost by the preview");
}, tactical);

::BBTest.add("movement preview: Formidable Approach, around an enemy", function() {
	local c = {};
	foreach (w in prepare(c, 1, "scripts/items/weapons/greatsword"))
		yield w;
	local perk = addSkill(c.Bro, approach);
	local dest = findTile(c.Enemy, 1, c.Bro.getTile(), 1);
	::BBTest.assert(dest != null, "no destination");

	foreach (isRegistered in [true, false])
	{
		perk.m.Enemies.clear();
		if (isRegistered)
			perk.registerEnemy(c.Enemy);
		click(c.Bro, dest);
		assertAll(isRegistered, computeAndRecord(c.Bro, perk, dest).Then, "perk at the destination");
		::Tactical.State.cancelEntityPath(c.Bro);
	}
}, tactical);

::BBTest.add("movement preview: Steady Brace while hovering with a path selected", function() {
	local c = {};
	foreach (w in prepare(c, 3, "scripts/items/weapons/oriental/handgonne"))
		yield w;
	local perk = addSkill(c.Bro, "scripts/skills/perks/perk_rf_steady_brace");
	local hover = { Entity = c.Bro, Mode = "Hover", IsPreview = false, Tile = c.Bro.getTile(), Skill = null };
	c.Enemy.getBaseProperties().RangedDefense = 20;
	c.Enemy.getSkills().update();

	perk.m.IsInEffect = false;
	local without = overlay.compute(hover).EntriesByID[c.Enemy.getID()].ToHit;
	perk.m.IsInEffect = true;
	local with = overlay.compute(hover).EntriesByID[c.Enemy.getID()].ToHit;
	::BBTest.assert(without != null && with > without, "the perk makes no difference here: " + without + ", " + with);

	local dest = findTile(c.Enemy, 3, c.Bro.getTile(), 1);
	::BBTest.assert(dest != null, "no destination");
	click(c.Bro, dest);
	::BBTest.assertEq(with, overlay.compute(hover).EntriesByID[c.Enemy.getID()].ToHit);
	::Tactical.State.cancelEntityPath(c.Bro);
}, tactical);
