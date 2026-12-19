::Reforged <- {
	Version = "0.9.3",
	ID = "mod_reforged",
	Name = "Reforged Mod",
	ItemTable = {},
	Spawns = {
		Units = {},
		UnitBlocks = {},
		Parties = {}
	},
	DebugFlag = {
		AI = "AI",
		onAnySkillExecutedFully = "onAnySkillExecutedFully",
		AIAgentFixes = "AIAgentFixes",
	},
	QueueBucket = {
		Late = [],
		VeryLate = [], // For experimental modules only
		AfterHooks = [],
		FirstWorldInit = []
	}
};

local requiredMods = [
	"vanilla >= 1.5.2-2",
	"mod_modular_vanilla >= 0.8.3",
	"mod_msu >= 1.9.0",
	"mod_nested_tooltips >= 0.5.5",
	"mod_modern_hooks >= 0.4.10"
	"dlc_lindwurm",
	"dlc_unhold",
	"dlc_wildmen",
	"dlc_desert",
	"dlc_paladins",
	"mod_dynamic_perks >= 0.5.0"
	"mod_dynamic_spawns >= 0.6.0",
	"mod_item_tables >= 0.1.3",
	"mod_upd",
	"mod_stack_based_skills >= 0.5.1",
	"mod_reforged_assets >= 0.1.4"
];

::Reforged.HooksMod <- ::Hooks.register(::Reforged.ID, ::Reforged.Version, ::Reforged.Name);
::Reforged.HooksMod.require(requiredMods);
::include("mod_reforged/mod_conflicts");

local queueLoadOrder = [];
foreach (requirement in requiredMods)
{
	local idx = requirement.find(" ");
	queueLoadOrder.push(">" + (idx == null ? requirement : requirement.slice(0, idx)));
}

// TODO: Establish a cleaner way to organize "Early" bucket hooks on a per-file basis
::Reforged.HooksMod.queue(queueLoadOrder, function() {
	::Reforged.HooksMod.hook("scripts/entity/world/combat_manager", function(q) {
		// Overwrite vanilla function to add the following changes:
		//	- Deal spillover damage from an attack to other opponents. This makes the battles more representative of unit Strength.
		q.tickCombat = @() { function tickCombat( _combat )
		{
			local attackOccured = false;

			for (local i = 0; i < _combat.Combatants.len(); i++)
			{
				local combatant = _combat.Combatants[i];

				if (::MSU.isNull(combatant.Party))
					continue;

				// In vanilla this is an array of indices (_f) but we use an array of the elements instead.
				local potentialOpponentFactions = _combat.Factions.filter(@(_f, _parties) _parties.len() != 0 && combatant.Party.getFaction() != _f && !::World.FactionManager.isAllied(combatant.Party.getFaction(), _f));
				if (potentialOpponentFactions.len() == 0)
					continue;

				// This is the total damage this combatant did in this tick. Same calculation as
				// vanilla to roll damage per attack except these changes:
				// We use `maxf` instead of vanilla `max` to allow dealing fractional damage as well.
				// We use MSU.Math.randf to roll the damage instead of vanilla Math.rand as we allow
				// utilizing fractional Strength for rolling the damage.
				// All of this is ok as vanilla serializes troop strength as F32.
				local damage = ::Math.maxf(1.0, ::MSU.Math.randf(1.0, combatant.Strength.tofloat()) * ::Const.World.CombatSettings.CombatStrengthMult);

				// Deal all of the damage to opponents. If any opponent dies, we choose a new opponent and deal the spillover damage to it.
				while (damage > 0)
				{
					local opponentParties = [];
					foreach (parties in potentialOpponentFactions)
					{
						if (parties.len() != 0)
						{
							opponentParties.extend(parties.filter(@(_, _p) !::MSU.isNull(_p) && _p.getTroops().len() != 0));
						}
					}

					// Stop if no opponent party with troops was found in any opponent factions.
					if (opponentParties.len() == 0)
						break;

					local opponentParty = ::MSU.Array.rand(opponentParties);

					local opponentIndex = ::Math.rand(0, opponentParty.getTroops().len() - 1);
					local opponent = opponentParty.getTroops()[opponentIndex];
					attackOccured = true;

					// Deal up to the Strength of the opponent in damage, and subtract it from our total damage in this attack.
					// We use minf instead of vanilla min to allow dealing fractional damage as well.
					local damageDealt = ::Math.minf(damage, opponent.Strength);
					damage -= damageDealt;
					opponent.Strength -= damageDealt;

					// This block is the same as in vanilla.
					// Except we change to `< 1` instead of `<= 0` to be robust against opponents
					// with float Strength which drops below 1 (e.g. 0.75) and would cause the
					// damageDealt above to be 0, resulting in an infinite loop.
					if (opponent.Strength <= 0)
					{
						++_combat.Stats.Dead;
						opponentParty.getTroops().remove(opponentIndex);
						opponentIndex = _combat.Combatants.find(opponent);
						_combat.Combatants.remove(opponentIndex);

						if (opponentIndex < i)
						{
							i--;
						}

						if (opponentParty.getTroops().len() == 0)
						{
							_combat.Stats.Loot.extend(opponentParty.getInventory());
							local partyIndex = _combat.Factions[opponentParty.getFaction()].find(opponentParty);
							opponentParty.setCombatID(0);
							_combat.Factions[opponentParty.getFaction()].remove(partyIndex);
							opponentParty.onCombatLost();
						}
					}
				}
			}

			if (!attackOccured)
			{
				_combat.IsResolved = true;
			}
		}}.tickCombat;
	});

	::Reforged.HooksMod.hook("scripts/items/shields/shield", function(q) {
		// Hook the vanilla function so that ShieldExpert does not reduce damage to shields.
		// We do this in Early bucket so that subsequent hooks on this function are not affected
		q.applyShieldDamage = @(__original) { function applyShieldDamage( _damage, _playHitSound = true )
		{
			// We double the damage because ShieldExpert reduces it by half
			if (this.getContainer().getActor().getCurrentProperties().IsSpecializedInShields)
				_damage *= 2;

			__original(_damage, _playHitSound);
		}}.applyShieldDamage;
	});
}, ::Hooks.QueueBucket.Early);

::Reforged.HooksMod.queue(queueLoadOrder, function() {
	::Reforged.Mod <- ::MSU.Class.Mod(::Reforged.ID, ::Reforged.Version, ::Reforged.Name);

	::Reforged.Mod.Registry.addModSource(::MSU.System.Registry.ModSourceDomain.GitHub, "https://github.com/Battle-Modders/mod-reforged");
	::Reforged.Mod.Registry.setUpdateSource(::MSU.System.Registry.ModSourceDomain.GitHub);
	::Reforged.Mod.Registry.addModSource(::MSU.System.Registry.ModSourceDomain.NexusMods, "https://www.nexusmods.com/battlebrothers/mods/765");

	::Reforged.checkConflictWithFilename();
	delete ::Reforged.checkConflictWithFilename;

	::Reforged.Mod.Debug.setFlag(::Reforged.DebugFlag.AI, false);
	::Reforged.Mod.Debug.setFlag(::Reforged.DebugFlag.onAnySkillExecutedFully, true);
	::Reforged.Mod.Debug.setFlag(::Reforged.DebugFlag.AIAgentFixes, false);

	::include("mod_reforged/hooks/misc.nut");
	::include("mod_reforged/ui/load.nut");

	local function requireSettingValue( _setting, _value )
	{
		if (_setting.set(true)) _setting.lock(format("Required by %s (%s)", ::Reforged.Name, ::Reforged.ID));
		else ::MSU.QueueErrors.add(format("%s (%s) requires the MSU setting \'%s\' to be \'%s\'", ::Reforged.Name, ::Reforged.ID, _setting.getID(), _value + ""));
	}

	requireSettingValue(::getModSetting("mod_msu", "ExpandedSkillTooltips"), true);
	requireSettingValue(::getModSetting("mod_msu", "ExpandedItemTooltips"), true);

	foreach (file in ::IO.enumerateFiles("mod_reforged/msu_systems"))
	{
		::include(file);
	}

	::include("mod_reforged/hooks/config/strings.nut");

	foreach (file in ::IO.enumerateFiles("mod_reforged/hooks/config"))
	{
		::include(file);
	}

	foreach (file in ::IO.enumerateFiles("mod_reforged"))
	{
		::include(file);
	}
});

::Reforged.HooksMod.queue(queueLoadOrder, function() {
	foreach (func in ::Reforged.QueueBucket.Late)
	{
		func();
	}

	// TODO: Remove during next save incompatible build.
	local original_scriptFilenameByHash = ::IO.scriptFilenameByHash;
	::IO.scriptFilenameByHash = function( _hash )
	{
		switch (_hash)
		{
			// Map named_rf_poleaxe to vanilla named poleaxe
			case -1961333439: return "scripts/items/weapons/named/named_poleaxe";
			// Map rf_poleaxe to vanilla poleaxe
			case 1863999665: return "scripts/items/weapons/poleaxe";
		}
		return original_scriptFilenameByHash(_hash);
	};
}, ::Hooks.QueueBucket.Late);

::Reforged.HooksMod.queue(queueLoadOrder, function() {
	foreach (func in ::Reforged.QueueBucket.VeryLate)
	{
		func();
	}
}, ::Hooks.QueueBucket.VeryLate);

::Reforged.HooksMod.queue(queueLoadOrder, function() {
	foreach (file in ::IO.enumerateFiles("mod_reforged_AfterHooks"))
	{
		::include(file);
	}
	foreach (func in ::Reforged.QueueBucket.AfterHooks)
	{
		func();
	}
	// Dev Console sets AI.ParallelizationMode to false in older versions.
	// We enable it so that users who have older Dev Console in their data folder don't suffer.
	if (::Hooks.hasMod("mod_dev_console"))
	{
		::Const.AI.ParallelizationMode = true;
	}

}, ::Hooks.QueueBucket.AfterHooks);

::Reforged.HooksMod.queue(queueLoadOrder, function() {
	foreach (func in ::Reforged.QueueBucket.FirstWorldInit)
	{
		func();
	}
	delete ::Reforged.QueueBucket;
	delete ::Reforged.InheritHelper;
}, ::Hooks.QueueBucket.FirstWorldInit);
