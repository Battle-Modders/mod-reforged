// Runtime tests of the Hexe's Beckon and Charm: scripts/skills/actives/rf_beckon_skill, scripts/skills/effects/rf_beckoned_effect

local function getBeckonedFaction()
{
	return ::World.FactionManager.getFactionOfType(::Const.FactionType.RF_Beckoned);
}

// Player characters as a new array: the array of the entity manager changes when a character is beckoned
local function getBros()
{
	return clone ::BBTest.getPlayerBros();
}

// Kills all enemies and spawns a Hexe who does nothing on her turns, _distance tiles away from _target
local function spawnPassiveHexe( _target, _distance )
{
	foreach (e in clone ::BBTest.getEnemies())
	{
		e.kill();
	}

	local tile = null;
	local size = ::Tactical.getMapSize();
	for (local x = 3; x < size.X - 3 && tile == null; x++)
	{
		for (local y = 3; y < size.Y - 3 && tile == null; y++)
		{
			local t = ::Tactical.getTileSquare(x, y);
			if (t.IsEmpty && t.getDistanceTo(_target.getTile()) == _distance && ::Math.abs(t.Level - _target.getTile().Level) <= 1)
				tile = t;
		}
	}
	::BBTest.assert(tile != null, "no tile for the Hexe");

	local hexe = ::BBTest.spawnEntity("scripts/entity/tactical/enemies/hexe", tile);
	local agent = hexe.getAIAgent();
	agent.m.Behaviors = agent.m.Behaviors.filter(@(_, b) b.getID() == ::Const.AI.Behavior.ID.Idle);
	return hexe;
}

local function getCharm( _hexe )
{
	return _hexe.getSkills().getSkillByID("actives.charm");
}

local function getBeckon( _hexe )
{
	return _hexe.getSkills().getSkillByID("actives.rf_beckon_skill");
}

// Same as a successful use of the skill
local function beckon( _hexe, _target )
{
	local skill = getBeckon(_hexe);
	skill.m.Slaves.push(_target.getID());
	local effect = ::new("scripts/skills/effects/rf_beckoned_effect");
	effect.setMaster(skill);
	_target.getSkills().add(effect);
	_hexe.setCharming(true);
}

local function charm( _hexe, _target )
{
	local skill = getCharm(_hexe);
	skill.m.Slaves.push(_target.getID());
	local effect = ::new("scripts/skills/effects/charmed_effect");
	effect.setMasterFaction(_hexe.getFaction());
	effect.setMaster(skill);
	_target.getSkills().add(effect);
	_hexe.setCharming(true);
}

local function assertFree( _bro, _agent )
{
	::BBTest.assert(!_bro.getSkills().hasSkill("effects.rf_beckoned"), "still beckoned");
	::BBTest.assert(!_bro.getSkills().hasSkill("effects.charmed"), "still charmed");
	::BBTest.assertEq(::Const.Faction.Player, _bro.getFaction(), "faction");
	::BBTest.assert(_bro.getAIAgent() == _agent, "the original agent was not restored");
	::BBTest.assertEq(false, _bro.getFlags().get("Charmed"), "Charmed flag");
}

local function endPlayerTurn()
{
	local active = ::BBTest.getActiveEntity();
	if (active != null && active.isPlayerControlled())
		::Tactical.TurnSequenceBar.initNextTurn();
}

// Wait before killing a character between turns or after a teleport: the game crashes if a character dies while teleporting
local function waitUntilSettled()
{
	return ::BBTest.waitUntil(@() ::BBTest.getActiveEntity() != null && !::Tactical.getNavigator().IsTravelling, 20000, "an active character and no movement");
}

::BBTest.add("beckon: everyone is allied with beckoned characters in scenario mode", function() {
	local id = ::Const.Faction.RF_Beckoned;
	foreach (i, alliance in ::Const.FactionAlliance)
	{
		::BBTest.assert(alliance.find(id) != null, "faction " + i + " is not allied with beckoned characters");
		::BBTest.assert(::Const.FactionAlliance[id].find(i) != null, "beckoned characters are not allied with faction " + i);
	}
});

// Runs before the tactical tests, so those use the reloaded campaign
::BBTest.add("beckon: a save without the beckoned faction gets it on load", function() {
	local factions = ::World.FactionManager.m.Factions;
	local id = getBeckonedFaction().getID();
	::BBTest.assertEq(factions.len() - 1, id, "the beckoned faction must be the last one for this test");
	factions.pop();
	foreach (f in factions)
	{
		if (f != null)
			f.removeAlly(id);
	}
	::BBTest.assert(getBeckonedFaction() == null, "faction not removed");

	yield ::BBTest.saveAndReload();

	local beckoned = getBeckonedFaction();
	::BBTest.assert(beckoned != null, "faction not created on load");
	factions = ::World.FactionManager.m.Factions;
	::BBTest.assert(factions[beckoned.getID()].getID() == beckoned.getID(), "the ID is not the index");
	::BBTest.assertEq(1, ::World.FactionManager.getFactionsOfType(::Const.FactionType.RF_Beckoned).len());
	::BBTest.assert(::World.FactionManager.isAlliedWithPlayer(beckoned.getID()), "not allied with the player");
	foreach (f in factions)
	{
		if (f != null)
			::BBTest.assert(::World.FactionManager.isAllied(f.getID(), beckoned.getID()) && ::World.FactionManager.isAllied(beckoned.getID(), f.getID()), f.getName() + " is not allied");
	}

	yield ::BBTest.saveAndReload();
	::BBTest.assertEq(1, ::World.FactionManager.getFactionsOfType(::Const.FactionType.RF_Beckoned).len(), "after the second load:");
}, { Phase = ::BBTest.Phase.World });

// The victim walks to the Hexe on his own turn. With _isHidingTile all tiles around her hide characters, so arriving
// adds a terrain effect, which updates the skills once more before the movement is finished.
local function addArrivalTest( _name, _isHidingTile )
{
	::BBTest.add(_name, function() {
		local bro = getBros()[0];
		local agent = bro.getAIAgent();
		local hexe = spawnPassiveHexe(bro, 3);
		if (_isHidingTile)
		{
			for (local i = 0; i < 6; i++)
			{
				if (hexe.getTile().hasNextTile(i))
					hexe.getTile().getNextTile(i).IsHidingEntity = true;
			}
		}

		// Beckon him while someone else acts, as the Hexe would do
		yield ::BBTest.waitUntil(function(c) {
			local active = ::BBTest.getActiveEntity();
			if (active != null && active.getID() != c.bro.getID())
				return true;
			endPlayerTurn();
			return false;
		}.bindenv(this), 20000, "another character's turn", { bro = bro });
		::BBTest.setUnlimited(bro, 40);
		beckon(hexe, bro);
		::BBTest.assertEq(getBeckonedFaction().getID(), bro.getFaction(), "beckoned faction");
		::BBTest.assertEq(true, bro.getFlags().get("Charmed"), "Charmed flag");
		::BBTest.assert(hexe.m.IsCharming, "not charming after beckon");

		yield ::BBTest.waitUntil(function(c) {
			endPlayerTurn();
			return c.bro.getSkills().hasSkill("effects.charmed");
		}, 60000, "the victim to become charmed", { bro = bro });

		local effect = bro.getSkills().getSkillByID("effects.charmed");
		::BBTest.assert(effect.m.RF_IsEndingTurn, "the switch did not happen during his own turn");
		::BBTest.assertEq(1, bro.getTile().getDistanceTo(hexe.getTile()), "distance to the Hexe");
		::BBTest.assertEq(hexe.getFaction(), bro.getFaction(), "charmed faction");
		::BBTest.assertEq(::Const.Faction.Player, effect.m.OriginalFaction, "original faction");
		::BBTest.assert(!bro.getSkills().hasSkill("effects.rf_beckoned"), "still beckoned");
		::BBTest.assertEq(0, getBeckon(hexe).m.Slaves.len(), "beckon slaves");
		::BBTest.assertEq(1, getCharm(hexe).m.Slaves.len(), "charm slaves");
		::BBTest.assert(hexe.m.IsCharming, "not charming after the switch");

		// His turn must end by itself, and the charm then lasts the usual 2 turns
		yield ::BBTest.waitUntil(@(c) ::BBTest.getActiveEntity() == null || ::BBTest.getActiveEntity().getID() != c.bro.getID(), 20000, "the turn of the victim to end", { bro = bro });
		::BBTest.assertEq(2, effect.m.TurnsLeft, "turns left after arrival");

		yield waitUntilSettled();
		hexe.kill();
		assertFree(bro, agent);
	}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });
}

addArrivalTest("beckon: arriving ends the turn and charms", false);
addArrivalTest("beckon: arriving on a hiding tile ends the turn and charms", true);

::BBTest.add("beckon: a victim next to the Hexe at turn start is charmed for 2 turns", function() {
	local bro = getBros()[0];
	local agent = bro.getAIAgent();
	local hexe = spawnPassiveHexe(bro, 3);
	beckon(hexe, bro);
	yield ::BBTest.placeAt(hexe, ::BBTest.findEmptyTileNear(bro.getTile(), 1));
	yield waitUntilSettled();
	::BBTest.assert(bro.getSkills().hasSkill("effects.rf_beckoned"), "must stay beckoned until his turn");

	// The container is locked while it calls the skills. The switch must be complete when the event returns.
	bro.getSkills().onTurnStart();
	::BBTest.assert(!bro.getSkills().hasSkill("effects.rf_beckoned"), "still beckoned");
	local effect = bro.getSkills().getSkillByID("effects.charmed");
	::BBTest.assert(effect != null, "not charmed");
	::BBTest.assertEq(0, bro.getSkills().m.SkillsToAdd.len(), "queued skills");
	::BBTest.assertEq(2, effect.m.TurnsLeft, "turns left");
	::BBTest.assertEq(hexe.getFaction(), bro.getFaction(), "faction");

	hexe.kill();
	assertFree(bro, agent);
}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });

::BBTest.add("beckon: the Hexe's death frees all beckoned victims", function() {
	local bros = getBros();
	::BBTest.assert(bros.len() >= 3, "needs 3 characters");
	local agents = bros.map(@(b) b.getAIAgent());
	local hexe = spawnPassiveHexe(bros[0], 4);
	foreach (bro in bros)
	{
		beckon(hexe, bro);
	}
	hexe.kill();
	foreach (i, bro in bros)
	{
		assertFree(bro, agents[i]);
	}
}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });

::BBTest.add("beckon: the Hexe looks charming until she controls nobody", function() {
	local bros = getBros();
	local hexe = spawnPassiveHexe(bros[0], 4);
	charm(hexe, bros[0]);
	beckon(hexe, bros[1]);
	bros[1].getSkills().removeByID("effects.rf_beckoned");
	hexe.getSkills().update();
	::BBTest.assert(hexe.m.IsCharming, "lost her look while someone is charmed");
	beckon(hexe, bros[1]);
	bros[0].getSkills().removeByID("effects.charmed");
	hexe.getSkills().update();
	::BBTest.assert(hexe.m.IsCharming, "lost her look while someone is beckoned");
	bros[1].getSkills().removeByID("effects.rf_beckoned");
	::BBTest.assert(!hexe.m.IsCharming, "kept her look without slaves");
	hexe.kill();
}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });

::BBTest.add("beckon: auto-retreat reaches the original agent of a beckoned character", function() {
	local bros = getBros();
	local hexe = spawnPassiveHexe(bros[0], 4);
	local agent = bros[0].getAIAgent();
	local retreatID = ::Const.AI.Behavior.ID.Retreat;
	local old = { UseHeat = agent.isUsingHeat(), Mult = agent.getProperties().BehaviorMult[retreatID] };
	beckon(hexe, bros[0]);
	::Tactical.State.m.IsAutoRetreat = true;
	bros[0].getSkills().removeByID("effects.rf_beckoned");
	::Tactical.State.m.IsAutoRetreat = false;
	local result = { UseHeat = agent.isUsingHeat(), Mult = agent.getProperties().BehaviorMult[retreatID] };
	agent.setUseHeat(old.UseHeat);
	agent.getProperties().BehaviorMult[retreatID] = old.Mult;
	hexe.kill();
	::BBTest.assertEq(true, result.UseHeat, "heat");
	::BBTest.assertEq(1.0, result.Mult, "retreat multiplier");
}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });

::BBTest.add("beckon: valid targets", function() {
	local bros = getBros();
	local hexe = spawnPassiveHexe(bros[0], 4);
	local skill = getBeckon(hexe);
	local from = hexe.getTile(), to = bros[0].getTile();
	::BBTest.assert(skill.onVerifyTarget(from, to), "a normal target must be valid");
	local morale = bros[0].getMoraleState();
	bros[0].m.MoraleState = ::Const.MoraleState.Ignore;
	local isValid = skill.onVerifyTarget(from, to);
	bros[0].m.MoraleState = morale;
	::BBTest.assert(!isValid, "a target without morale must be invalid");
	charm(hexe, bros[0]);
	::BBTest.assert(!skill.onVerifyTarget(from, to), "a charmed target must be invalid");
	hexe.kill();
}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });

// Returns an array that gets the distance to the target of each use of _skill
local function recordUses( _skill )
{
	local uses = [];
	local onUse = _skill.onUse;
	_skill.onUse = function( _user, _targetTile )
	{
		uses.push(_user.getTile().getDistanceTo(_targetTile));
		return onUse.call(this, _user, _targetTile);
	};
	return uses;
}

::BBTest.add("beckon: the AI uses it at range", function() {
	local bros = getBros();
	foreach (e in clone ::BBTest.getEnemies())
	{
		e.kill();
	}
	local center = bros[0].getTile();
	local tile = null;
	local size = ::Tactical.getMapSize();
	for (local x = 3; x < size.X - 3 && tile == null; x++)
	{
		for (local y = 3; y < size.Y - 3 && tile == null; y++)
		{
			local t = ::Tactical.getTileSquare(x, y);
			if (t.IsEmpty && t.getDistanceTo(center) == 5 && ::Math.abs(t.Level - center.Level) <= 1)
				tile = t;
		}
	}
	local hexe = ::BBTest.spawnEntity("scripts/entity/tactical/enemies/hexe", tile);
	local agent = hexe.getAIAgent();
	::BBTest.assert(agent.getBehavior(::Const.AI.Behavior.ID.RF_Beckon) != null, "the Hexe has no beckon behavior");
	::BBTest.assert(agent.getBehavior(::Const.AI.Behavior.ID.Charm) != null, "the Hexe has no charm behavior");

	local uses = recordUses(getBeckon(hexe));
	for (local i = 0; i < 4 && uses.len() == 0; i++)
	{
		yield ::BBTest.nextRound();
	}
	yield ::BBTest.waitMs(3000);
	::BBTest.assert(uses.len() != 0, "beckon was not used in 4 rounds");
	::BBTest.assert(uses[0] >= 2, "beckon was used on an adjacent target");
}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });

// Last, as the character dies
::BBTest.add("beckon: beckoned characters die when nobody else is left at the end of a battle", function() {
	local bros = getBros();
	local hexe = spawnPassiveHexe(bros[0], 4);
	yield waitUntilSettled();
	foreach (bro in bros)
	{
		beckon(hexe, bro);
	}
	::BBTest.assertEq(0, ::BBTest.getPlayerBros().len(), "characters still in the player faction:");
	bros[0].getSkills().onCombatFinished();
	::BBTest.assert(!bros[0].isAlive(), "the beckoned character survived");
}, { Phase = ::BBTest.Phase.Tactical, FreshBattle = true });
