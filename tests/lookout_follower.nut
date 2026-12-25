// Runtime tests for Lookout follower auto-pause, slow-motion alert mode, and ambush formation preservation

local spawnedParties = [];
local savedSlots = null;
local savedFormation = null;
local savedAlertMode = null;

local function setAlertMode( _mode )
{
	local setting = ::Reforged.Mod.ModSettings.getSetting("LookoutEnemyAlertMode");
	if (savedAlertMode == null)
		savedAlertMode = setting.getValue();
	setting.set(_mode);
}

local function restoreAlertMode()
{
	if (savedAlertMode != null)
	{
		::Reforged.Mod.ModSettings.getSetting("LookoutEnemyAlertMode").set(savedAlertMode);
		savedAlertMode = null;
	}
}

local function setLookout( _enabled )
{
	if (savedSlots == null)
		savedSlots = clone ::World.Retinue.m.Slots;

	if (_enabled)
	{
		if (!::World.Retinue.hasFollower("follower.lookout"))
			::World.Retinue.m.Slots[0] = ::World.Retinue.getFollower("follower.lookout");
	}
	else
	{
		foreach (i, f in ::World.Retinue.m.Slots)
		{
			if (f != null && f.getID() == "follower.lookout")
				::World.Retinue.m.Slots[i] = null;
		}
	}
	::World.Assets.resetToDefaults();
}

local function restoreLookout()
{
	if (savedSlots != null)
	{
		::World.Retinue.m.Slots = clone savedSlots;
		::World.Assets.resetToDefaults();
		savedSlots = null;
	}
}

local function setTestFormation()
{
	local roster = ::World.getPlayerRoster().getAll();
	if (savedFormation == null)
	{
		savedFormation = [];
		foreach (b in roster)
			savedFormation.push(b.getPlaceInFormation());
	}
	// Slots 0 (y=19), 8 (y=11), and 13 (x=15, y=15) in LineCenter.
	// Vanilla placePlayersAtCenter only places in [14..18] x [14..18] (y is never 11 or 19).
	if (roster.len() >= 3)
	{
		roster[0].setPlaceInFormation(0);
		roster[1].setPlaceInFormation(8);
		roster[2].setPlaceInFormation(13);
	}
}

local function restoreTestFormation()
{
	if (savedFormation != null)
	{
		local roster = ::World.getPlayerRoster().getAll();
		foreach (i, b in roster)
		{
			if (i < savedFormation.len())
				b.setPlaceInFormation(savedFormation[i]);
		}
		savedFormation = null;
	}
}

local function cleanupWorldTest()
{
	if (::World.Events.m.ActiveEvent != null)
		::World.Events.processInput(0);

	while (::World.State.getMenuStack().hasBacksteps())
		::World.State.getMenuStack().pop(true);

	if ("RF_PendingLookoutAlert" in ::World.State.m)
		::World.State.m.RF_PendingLookoutAlert = null;
	::World.State.RF_cancelLookoutSlowMotion(true);

	foreach (p in spawnedParties)
	{
		if (p != null && p.isAlive())
			p.die();
	}
	spawnedParties.clear();

	::World.State.m.AutoAttack = null;
	// Otherwise the company may walk into a spawned party, which opens the combat dialog and auto-pauses the game
	::World.State.getPlayer().setPath(null);
	::World.State.getPlayer().setDestination(null);
	::World.State.m.IsGameAutoPaused = false;

	restoreLookout();
	restoreAlertMode();
	// onCamp() also resets MinWorldSpeedMult, which resetSpeedToNormal() doesn't
	if (::World.Assets.isCamping())
		::World.State.onCamp();
	::World.State.resetSpeedToNormal();
	::World.State.setPause(true);
}

// Finds a passable world tile whose world-space distance from _originTile is within [_minDist, _maxDist]
local function findTileInRange( _originTile, _minDist, _maxDist, _requireOpenTerrain = false )
{
	local mapSize = ::World.getMapSize();
	local originPos = _originTile.Pos;
	local originSq = _originTile.SquareCoords;
	local maxTileRadius = ::Math.ceil(_maxDist / 100.0).tointeger() + 4;

	for (local r = 1; r <= maxTileRadius; r++)
	{
		for (local dx = -r; dx <= r; dx++)
		{
			for (local dy = -r; dy <= r; dy++)
			{
				if (::Math.abs(dx) != r && ::Math.abs(dy) != r)
					continue;

				local x = originSq.X + dx;
				local y = originSq.Y + dy;
				if (x < 2 || y < 2 || x >= mapSize.X - 2 || y >= mapSize.Y - 2)
					continue;

				local tile = ::World.getTileSquare(x, y);
				if (tile == null || tile.Type == ::Const.World.TerrainType.Ocean || tile.Type == ::Const.World.TerrainType.Mountains)
					continue;

				if (_requireOpenTerrain && ::Const.World.TerrainTypeVisibilityMult[tile.Type] < 1.0)
					continue;

				local dist = ::getVecDistance(originPos, tile.Pos);
				if (dist >= _minDist && dist <= _maxDist)
					return tile;
			}
		}
	}

	::BBTest.fail(format("no passable tile found in distance [%.1f, %.1f]", _minDist, _maxDist));
}

local function findForestTile()
{
	local mapSize = ::World.getMapSize();
	for (local x = 2; x < mapSize.X - 2; x++)
	{
		for (local y = 2; y < mapSize.Y - 2; y++)
		{
			local tile = ::World.getTileSquare(x, y);
			if (tile != null && !::Const.World.TerrainTypeLineBattle[tile.Type] && tile.Type != ::Const.World.TerrainType.Impassable && tile.Type != ::Const.World.TerrainType.Ocean)
				return tile;
		}
	}
	::BBTest.fail("no non-line-battle (forest/swamp) tile found on world map");
}

local function spawnHostilePartyAt( _tile )
{
	local faction = ::World.FactionManager.getFactionOfType(::Const.FactionType.Bandits);
	local party = faction.spawnEntity(_tile, "Test Lookout Bandits", false, ::Const.World.Spawn.BanditRaiders, 150);
	party.setAlwaysAttackPlayer(true);
	party.setAttackable(true);
	party.setAttackableByAI(true);
	party.setVisibilityMult(1.0);
	party.setVisibility(party.getVisibilityMult() * ::Const.World.TerrainTypeVisibilityMult[_tile.Type]);
	// Vanilla ai_world_flee initializes DecidedToFleeTime = 0, which beats Attack during the first FleeMinTime seconds of day 1
	party.getController().getBehavior(::Const.World.AI.Behavior.ID.Flee).m.DecidedToFleeTime = -999.0;
	// A new party starts with an outdated LastUpdateTime, so its first onUpdate() would move it a long way at once
	party.m.LastUpdateTime = ::Time.getVirtualTimeF();
	spawnedParties.push(party);
	return party;
}

local function refreshVisibility( _party )
{
	local player = ::World.State.getPlayer();
	_party.setVisibility(_party.getVisibilityMult() * ::Const.World.TerrainTypeVisibilityMult[_party.getTile().Type]);
	::World.setPlayerPos(player.getPos());
	::World.setPlayerVisionRadius(player.getVisionRadius());
}

::BBTest.add("lookout_effects_description", function() {
	cleanupWorldTest();
	local lookout = ::World.Retinue.getFollower("follower.lookout");
	::BBTest.assert(lookout != null, "follower.lookout exists");
	local effects = lookout.getEffects();
	::BBTest.assert(effects.find("Pauses or Slows down time when a visible enemy party targets your company (depends on mod settings)") != null, "effects list includes auto-pause description");
	::BBTest.assert(effects.find("Prevents your formation from being scattered when ambushed") != null, "effects list includes ambush formation description");
}, { Phase = ::BBTest.Phase.World });

local function readTopbarPauseUIExpr()
{
	return "(function(){"
		+ "var p = $('.world-screen .paused-label');"
		+ "var s = $('.world-screen .paused-spacebar-label');"
		+ "var pauseImg = $('.world-screen .topbar-daytime-module .l-pause-button img').attr('src') || '';"
		+ "var normalImg = $('.world-screen .topbar-daytime-module .l-normal-time-button img').attr('src') || '';"
		+ "var fastImg = $('.world-screen .topbar-daytime-module .l-fast-time-button img').attr('src') || '';"
		+ "var pr = p.length ? p[0].getBoundingClientRect() : null;"
		+ "var sr = s.length ? s[0].getBoundingClientRect() : null;"
		+ "return {"
		+ "  visible: p.hasClass('display-block'),"
		+ "  subVisible: s.hasClass('display-block'),"
		+ "  header: p.text(),"
		+ "  subheader: s.text(),"
		+ "  pauseActive: pauseImg.length > 0 && pauseImg.indexOf('_sw.png') === -1,"
		+ "  normalActive: normalImg.length > 0 && normalImg.indexOf('_sw.png') === -1,"
		+ "  fastActive: fastImg.length > 0 && fastImg.indexOf('_sw.png') === -1,"
		+ "  headerCenterOffset: (pr && pr.right > pr.left) ? Math.abs((pr.left + pr.right) / 2 - window.innerWidth / 2) : -1,"
		+ "  subCenterOffset: (sr && sr.right > sr.left) ? Math.abs((sr.left + sr.right) / 2 - window.innerWidth / 2) : -1"
		+ "};"
		+ "})()";
}

::BBTest.add("lookout_autopause_on_attack", function() {
	cleanupWorldTest();
	setAlertMode("Pause");
	setLookout(true);

	local player = ::World.State.getPlayer();
	local tile = findTileInRange(player.getTile(), 180.0, 260.0, true);
	local party = spawnHostilePartyAt(tile);
	party.setMovementSpeed(10.0);

	party.getController().onOpponentSighted(player);
	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!party.isHiddenToPlayer(), "test party should be visible to player");

	::World.State.getWorldScreen().show();
	party.m.RF_IsLookoutAlerted = false;
	party.m.RF_LookoutPauseCooldownUntil = 0.0;
	::World.State.setFastTime();
	::BBTest.assert(!::World.State.isPaused(), "game starts unpaused at Fast speed");

	// Wait for the real background thread (onProcessInThread -> party.onUpdate -> world_state.onUpdate) to trigger pause
	yield ::BBTest.waitUntil(@() ::World.State.isPaused(), 3000, "Lookout should pause via real world update loop");
	yield ::BBTest.waitFrames(3);

	::BBTest.assert(party.m.RF_IsTargetingPlayer, "party should be marked as targeting player");
	::BBTest.assert(party.m.RF_IsLookoutAlerted, "party should be marked alerted");
	::BBTest.assert(party.m.RF_LookoutPauseCooldownUntil >= ::Time.getVirtualTimeF() + 9.0, "cooldown should be set to ~10s ahead");
	::BBTest.assert(::World.State.isPaused(), "Lookout should pause the game when visible enemy targets player");

	// Verify UI: message shown, centered, and topbar pause button highlighted
	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	local ui = ::BBTest.LastJSResult;
	::BBTest.assert(ui != null, "topbar UI query returned result");
	::BBTest.assert(ui.visible, "pause header message should be visible after Lookout pause");
	::BBTest.assert(ui.subVisible, "pause subheader message should be visible after Lookout pause");
	::BBTest.assertEq("ENEMY APPROACHING", ui.header, "header should say ENEMY APPROACHING");
	::BBTest.assertEq("Paused (Press Spacebar)", ui.subheader, "subheader should indicate Paused (Press Spacebar)");
	::BBTest.assert(ui.pauseActive, "topbar Pause button should be highlighted");
	::BBTest.assert(!ui.fastActive, "topbar Fast button should no longer be highlighted");
	::BBTest.assert(ui.headerCenterOffset >= 0 && ui.headerCenterOffset < 10.0, format("header should be horizontally centered (offset=%.1f)", ui.headerCenterOffset));
	::BBTest.assert(ui.subCenterOffset >= 0 && ui.subCenterOffset < 10.0, format("subheader should be horizontally centered (offset=%.1f)", ui.subCenterOffset));

	// Unpausing while the same party keeps targeting must not re-pause
	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(2);
	::BBTest.assert(!::World.State.isPaused(), "Lookout should not re-pause while party remains alerted");

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("lookout_autopause_intercept_order", function() {
	cleanupWorldTest();
	setAlertMode("Pause");
	setLookout(true);

	local player = ::World.State.getPlayer();
	local farTile = findTileInRange(player.getTile(), 1200.0, 1600.0);
	local nearTile = findTileInRange(player.getTile(), 110.0, 200.0, true);
	local party = spawnHostilePartyAt(farTile);

	local order = ::new("scripts/ai/world/orders/intercept_order");
	order.setTarget(player);
	party.getController().clearOrders();
	party.getController().addOrder(order);

	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(party.isHiddenToPlayer(), "far party should be hidden to player");

	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(!::World.State.isPaused(), "hidden intercepting party must not auto-pause");
	::BBTest.assert(!party.m.RF_IsLookoutAlerted, "hidden party must not be marked alerted");

	// Pause while repositioning so the background world tick doesn't fire before our assertion
	::World.State.setPause(true);
	party.setPos(nearTile.Pos);
	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!party.isHiddenToPlayer(), "near party should be visible to player");

	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(::World.State.isPaused(), "visible intercepting party must auto-pause");
	::BBTest.assert(party.m.RF_IsLookoutAlerted, "visible intercepting party should be marked alerted");

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("lookout_autopause_cooldown_and_reset", function() {
	cleanupWorldTest();
	setAlertMode("Pause");
	setLookout(true);

	local player = ::World.State.getPlayer();
	local nearTile = findTileInRange(player.getTile(), 110.0, 200.0, true);
	local farTile = findTileInRange(player.getTile(), 1200.0, 1600.0);
	local party = spawnHostilePartyAt(nearTile);

	local order = ::new("scripts/ai/world/orders/intercept_order");
	order.setTarget(player);
	party.getController().clearOrders();
	party.getController().addOrder(order);

	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!party.isHiddenToPlayer(), "party visible initially");

	// Initial pause
	::World.State.getWorldScreen().show();
	party.m.RF_IsLookoutAlerted = false;
	party.m.RF_LookoutPauseCooldownUntil = 0.0;
	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(::World.State.isPaused(), "initial visible targeting pauses");

	// Still continuously visible past 10s cooldown -> must NOT re-pause because alerted flag did not reset
	party.m.RF_LookoutPauseCooldownUntil = ::Time.getVirtualTimeF() - 1.0;
	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(!::World.State.isPaused(), "continuously visible party must not re-pause even after cooldown");

	// Party goes out of sight -> alerted flag resets
	::World.State.setPause(true);
	party.setPos(farTile.Pos);
	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(party.isHiddenToPlayer(), "far party is hidden");
	party.onUpdate();
	::BBTest.assert(!party.m.RF_IsLookoutAlerted, "going out of sight resets alerted flag");

	// Party re-enters sight while still inside 10s cooldown -> must NOT pause
	party.setPos(nearTile.Pos);
	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!party.isHiddenToPlayer(), "party visible again");
	party.m.RF_LookoutPauseCooldownUntil = ::Time.getVirtualTimeF() + 5.0;
	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(!::World.State.isPaused(), "must not re-pause while within 10s cooldown");
	::BBTest.assert(!party.m.RF_IsLookoutAlerted, "must not mark alerted while blocked by cooldown");

	// Once cooldown expires -> MUST pause again
	party.m.RF_LookoutPauseCooldownUntil = ::Time.getVirtualTimeF() - 0.1;
	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(::World.State.isPaused(), "must pause again after leaving sight and waiting out 10s cooldown");
	::BBTest.assert(party.m.RF_IsLookoutAlerted, "should be alerted again after re-pausing");

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("lookout_autopause_guards", function() {
	cleanupWorldTest();
	setAlertMode("Pause");
	setLookout(false);

	local player = ::World.State.getPlayer();
	local nearTile = findTileInRange(player.getTile(), 110.0, 200.0, true);
	local party = spawnHostilePartyAt(nearTile);

	local order = ::new("scripts/ai/world/orders/intercept_order");
	order.setTarget(player);
	party.getController().clearOrders();
	party.getController().addOrder(order);

	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!party.isHiddenToPlayer(), "party is visible");

	// Guard 1: Without Lookout hired
	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(!::World.State.isPaused(), "must not pause without Lookout follower");

	// Hire Lookout for remaining guard checks
	setLookout(true);

	// Guard 2: Player clicked to AutoAttack this party
	::World.State.m.AutoAttack = ::WeakTableRef(party);
	::World.State.setPause(false);
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(!::World.State.isPaused(), "must not pause for party player clicked to AutoAttack");
	::World.State.m.AutoAttack = null;

	// Guard 3: Game is auto-paused (must not trigger manual pause or consume alert)
	::World.State.setPause(false);
	::World.State.m.IsGameAutoPaused = true;
	party.onUpdate();
	yield ::BBTest.waitFrames(1);
	::BBTest.assert(!::World.State.m.IsGamePaused, "must not set manual pause while IsGameAutoPaused is true");
	::BBTest.assert(!party.m.RF_IsLookoutAlerted, "must not mark alerted while IsGameAutoPaused is true");
	::World.State.m.IsGameAutoPaused = false;

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("lookout_alert_mode_slow_motion", function() {
	cleanupWorldTest();
	setAlertMode("Slow Motion");
	setLookout(true);

	local player = ::World.State.getPlayer();
	local nearTile = findTileInRange(player.getTile(), 180.0, 260.0, true);
	local party = spawnHostilePartyAt(nearTile);
	// Slow movement speed so the party does not close to combat distance during the 1s slow-mo window
	party.setMovementSpeed(10.0);

	local order = ::new("scripts/ai/world/orders/intercept_order");
	order.setTarget(player);
	party.getController().clearOrders();
	party.getController().addOrder(order);

	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!party.isHiddenToPlayer(), "party is visible");

	// Start running at Fast speed so we verify previous speed is restored after slow motion
	::World.State.getWorldScreen().show();
	::World.State.setFastTime();
	::BBTest.assert(!::World.State.isPaused(), "game running at Fast speed");
	::BBTest.assertNear(::Const.World.SpeedSettings.FastMult, ::World.getSpeedMult(), 0.01, "Fast speed active before alert");

	// Wait for the real background thread (onProcessInThread -> party.onUpdate -> world_state.onUpdate) to trigger slow motion
	yield ::BBTest.waitUntil(@() ::World.State.RF_isLookoutSlowMotionActive(), 3000, "Lookout should trigger slow motion via real world update loop");
	yield ::BBTest.waitFrames(3);

	local expectedSlow = ::Const.World.SpeedSettings.NormalMult * 0.25;
	::BBTest.assert(!::World.State.isPaused(), "Slow Motion mode must not pause the game");
	::BBTest.assert(::World.State.RF_isLookoutSlowMotionActive(), "slow motion should be active");
	::BBTest.assertNear(expectedSlow, ::World.getSpeedMult(), 0.01, "world speed immediately slowed to quarter speed");
	::BBTest.assertNear(::Const.World.SpeedSettings.FastMult, ::World.State.getLastWorldSpeedMult(), 0.01, "LastWorldSpeedMult preserved");

	// Verify UI: slow-motion warning message shown and centered
	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	local ui = ::BBTest.LastJSResult;
	::BBTest.assert(ui != null, "topbar UI query returned result during slow motion");
	::BBTest.assert(ui.visible, "header message should be visible during slow motion");
	::BBTest.assert(ui.subVisible, "subheader message should be visible during slow motion");
	::BBTest.assertEq("ENEMY APPROACHING", ui.header, "slow motion header should say ENEMY APPROACHING");
	::BBTest.assertEq("Slowing Down (Press Spacebar to Pause)", ui.subheader, "slow motion subheader should warn about slowing down and Spacebar to pause");
	::BBTest.assert(ui.headerCenterOffset >= 0 && ui.headerCenterOffset < 10.0, format("slow motion header should be centered (offset=%.1f)", ui.headerCenterOffset));
	::BBTest.assert(ui.subCenterOffset >= 0 && ui.subCenterOffset < 10.0, format("slow motion subheader should be centered (offset=%.1f)", ui.subCenterOffset));

	// Wait partway through the 1s slow-motion window and verify speed stays at quarter speed across frames
	yield ::BBTest.waitMs(200);
	::BBTest.assert(::World.State.RF_isLookoutSlowMotionActive(), "slow motion still active at 200ms");
	::BBTest.assertNear(expectedSlow, ::World.getSpeedMult(), 0.01, "world speed remains quarter speed during slow motion");

	// Wait past 1s and verify slow motion ends, hides message, and restores FastMult
	yield ::BBTest.waitMs(1000);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!::World.State.RF_isLookoutSlowMotionActive(), "slow motion should expire after 1 second");
	::BBTest.assertNear(::Const.World.SpeedSettings.FastMult, ::World.getSpeedMult(), 0.01, "Fast speed restored after slow motion expires");

	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	ui = ::BBTest.LastJSResult;
	::BBTest.assert(!ui.visible, "header message should hide after slow motion expires");
	::BBTest.assert(!ui.subVisible, "subheader message should hide after slow motion expires");

	// Manual pause during slow motion cancels slow motion without corrupting LastWorldSpeedMult
	::World.State.RF_triggerLookoutSlowMotion(1.0);
	::BBTest.assert(::World.State.RF_isLookoutSlowMotionActive(), "slow motion re-triggered");
	::World.State.setPause(true);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!::World.State.RF_isLookoutSlowMotionActive(), "manual pause cancels slow motion");
	::BBTest.assertNear(::Const.World.SpeedSettings.FastMult, ::World.State.getLastWorldSpeedMult(), 0.01, "manual pause during slow motion preserves FastMult");

	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	ui = ::BBTest.LastJSResult;
	::BBTest.assert(ui.visible && ui.header == "PAUSED" && ui.subheader == "(Press Spacebar)", "manual pause during slow motion shows normal PAUSED message");
	::BBTest.assert(ui.pauseActive, "topbar Pause button highlighted after manual pause during slow motion");

	::World.State.setPause(false);
	::BBTest.assertNear(::Const.World.SpeedSettings.FastMult, ::World.getSpeedMult(), 0.01, "unpausing resumes at FastMult");

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("lookout_slow_motion_message_restored_on_auto_pause", function() {
	cleanupWorldTest();
	::World.State.getWorldScreen().show();
	::World.State.setFastTime();
	::BBTest.assert(!::World.State.isPaused(), "game running at Fast speed");

	::World.State.RF_triggerLookoutSlowMotion(1.0);
	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	::BBTest.assertEq("ENEMY APPROACHING", ::BBTest.LastJSResult.header, "slow motion message shown");
	::BBTest.assert(::BBTest.LastJSResult.visible, "slow motion message visible");
	::BBTest.assert(::World.State.RF_isLookoutSlowMotionActive(), "slow motion still active before the auto-pause");

	// Opening any screen auto-pauses the game
	::World.State.setAutoPause(true);
	::BBTest.assert(!::World.State.RF_isLookoutSlowMotionActive(), "auto-pause cancels slow motion");
	::BBTest.assertNear(::Const.World.SpeedSettings.FastMult, ::World.State.getLastWorldSpeedMult(), 0.01, "auto-pause during slow motion preserves FastMult");
	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	::BBTest.assert(!::BBTest.LastJSResult.visible, "auto-pause hides the slow motion header");
	::BBTest.assert(!::BBTest.LastJSResult.subVisible, "auto-pause hides the slow motion subheader");

	::World.State.setAutoPause(false);
	::BBTest.assertNear(::Const.World.SpeedSettings.FastMult, ::World.getSpeedMult(), 0.01, "Fast speed restored after the auto-pause");
	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	::BBTest.assert(!::BBTest.LastJSResult.visible, "message stays hidden after the auto-pause");

	// While camping the vanilla ENCAMPED message must come back
	::World.State.onCamp();
	::BBTest.assert(::World.Assets.isCamping(), "company is camping");
	::World.State.RF_triggerLookoutSlowMotion(1.0);
	::World.State.setAutoPause(true);
	yield ::BBTest.evalJS(readTopbarPauseUIExpr());
	::BBTest.assert(::BBTest.LastJSResult.visible, "message visible while camping");
	::BBTest.assertEq("ENCAMPED", ::BBTest.LastJSResult.header, "auto-pause restores the ENCAMPED message");
	::World.State.setAutoPause(false);

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("lookout_alert_held_during_auto_pause", function() {
	cleanupWorldTest();
	::World.State.getWorldScreen().show();
	::World.State.setFastTime();

	// A screen opens after the alert was queued but before world_state.onUpdate handled it
	::World.State.RF_queueLookoutAlert("Slow Motion");
	::World.State.setAutoPause(true);
	yield ::BBTest.waitFrames(3);
	::BBTest.assertEq("Slow Motion", ::World.State.m.RF_PendingLookoutAlert, "alert stays pending during the auto-pause");
	::BBTest.assert(!::World.State.RF_isLookoutSlowMotionActive(), "alert must not fire during the auto-pause");

	::World.State.setAutoPause(false);
	yield ::BBTest.waitFrames(3);
	::BBTest.assertEq(null, ::World.State.m.RF_PendingLookoutAlert, "alert consumed after the auto-pause");
	::BBTest.assert(::World.State.RF_isLookoutSlowMotionActive(), "alert fires after the auto-pause");

	// An alert is dropped when the player has already paused manually
	::World.State.setPause(true);
	::World.State.RF_queueLookoutAlert("Slow Motion");
	yield ::BBTest.waitFrames(3);
	::BBTest.assertEq(null, ::World.State.m.RF_PendingLookoutAlert, "alert dropped while manually paused");
	::World.State.setPause(false);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!::World.State.RF_isLookoutSlowMotionActive(), "dropped alert must not fire after unpausing");

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

::BBTest.add("lookout_alert_mode_disabled", function() {
	cleanupWorldTest();
	setAlertMode("Disabled");
	setLookout(true);

	local player = ::World.State.getPlayer();
	local nearTile = findTileInRange(player.getTile(), 180.0, 260.0, true);
	local party = spawnHostilePartyAt(nearTile);
	// Slow movement speed so the party does not close to combat distance, which would pause the game
	party.setMovementSpeed(10.0);

	local order = ::new("scripts/ai/world/orders/intercept_order");
	order.setTarget(player);
	party.getController().clearOrders();
	party.getController().addOrder(order);

	refreshVisibility(party);
	yield ::BBTest.waitFrames(3);
	::BBTest.assert(!party.isHiddenToPlayer(), "party is visible");

	::World.State.setNormalTime();
	party.onUpdate();
	yield ::BBTest.waitFrames(1);

	::BBTest.assert(!::World.State.isPaused(), "Disabled mode must not pause");
	::BBTest.assert(!::World.State.RF_isLookoutSlowMotionActive(), "Disabled mode must not trigger slow motion");
	::BBTest.assertNear(::Const.World.SpeedSettings.NormalMult, ::World.getSpeedMult(), 0.01, "Disabled mode keeps normal speed");
	::BBTest.assert(!party.m.RF_IsLookoutAlerted, "Disabled mode must not mark party alerted");

	cleanupWorldTest();
}, { Phase = ::BBTest.Phase.World });

// Tactical phase tests for ambush formation preservation
local AmbushWithLookoutBattle = {
	Terrain = "tactical.plains",
	Enemies = { Units = [{ Troop = "BanditThug", Num = 2 }] }
};

local AmbushWithoutLookoutBattle = {
	Terrain = "tactical.plains",
	Enemies = { Units = [{ Troop = "BanditThug", Num = 2 }] }
};

::BBTest.addCombatSetup(function( _p ) {
	if (::BBTest.CurrentBattle == AmbushWithLookoutBattle)
	{
		setLookout(true);
		setTestFormation();
		_p.Tile = findForestTile();
		_p.PlayerDeploymentType = ::Const.Tactical.DeploymentType.Auto;
		_p.EnemyDeploymentType = ::Const.Tactical.DeploymentType.Auto;
	}
	else if (::BBTest.CurrentBattle == AmbushWithoutLookoutBattle)
	{
		setLookout(false);
		setTestFormation();
		_p.Tile = findForestTile();
		_p.PlayerDeploymentType = ::Const.Tactical.DeploymentType.Center;
		_p.EnemyDeploymentType = ::Const.Tactical.DeploymentType.Circle;
	}
});

::BBTest.add("lookout_ambush_preserves_formation_with_lookout", function() {
	local bros = ::BBTest.getPlayerBros();
	::BBTest.assert(bros.len() >= 3, "need at least 3 player bros on tactical map");

	foreach (bro in bros)
	{
		local p = bro.getPlaceInFormation();
		local expectedX = 13 - p / 9 + 3;
		local expectedY = 30 - (11 + p - p / 9 * 9);
		local sq = bro.getTile().SquareCoords;
		::BBTest.assertEq(expectedX, sq.X, format("bro in slot %i X should match LineCenter formation", p));
		::BBTest.assertEq(expectedY, sq.Y, format("bro in slot %i Y should match LineCenter formation", p));
	}

	restoreTestFormation();
	restoreLookout();
}, { Phase = ::BBTest.Phase.Tactical, Battle = AmbushWithLookoutBattle });

::BBTest.add("lookout_ambush_scatters_without_lookout", function() {
	local bros = ::BBTest.getPlayerBros();
	::BBTest.assert(bros.len() >= 3, "need at least 3 player bros on tactical map");

	local anyScatteredOffFormation = false;
	foreach (bro in bros)
	{
		local p = bro.getPlaceInFormation();
		local expectedX = 13 - p / 9 + 3;
		local expectedY = 30 - (11 + p - p / 9 * 9);
		local sq = bro.getTile().SquareCoords;
		if (sq.X != expectedX || sq.Y != expectedY)
		{
			anyScatteredOffFormation = true;
			break;
		}
	}
	::BBTest.assert(anyScatteredOffFormation, "without Lookout, Center ambush should scatter bros off LineCenter formation");

	restoreTestFormation();
	restoreLookout();
}, { Phase = ::BBTest.Phase.Tactical, Battle = AmbushWithoutLookoutBattle });
