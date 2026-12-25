::Reforged.HooksMod.hook("scripts/entity/world/world_entity", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.getFlags().set("RF_SpawnDay", ::World.getTime().Days);
	}}.create;

	q.onCombatStarted = @(__original) { function onCombatStarted()
	{
		__original();
		this.getFlags().increment("RF_NumCombats");
	}}.onCombatStarted;

	// Vanilla calls this on the entity that the player attacks or that attacks the player, before gathering the combatants.
	// Set the target first because contract callbacks gather the combatants inside __original.
	q.onEnteringCombatWithPlayer = @(__original) { function onEnteringCombatWithPlayer( _isPlayerAttacking = true )
	{
		::World.State.m.RF_CombatTarget = ::MSU.asWeakTableRef(this);
		return __original(_isPlayerAttacking);
	}}.onEnteringCombatWithPlayer;

	q.clearTroops = @(__original) { function clearTroops()
	{
		__original();
		this.getFlags().remove("RF_Spawnlist");
	}}.clearTroops;

	// Show actual numbers instead of text when dev spawns info is enabled.
	q.getTroopComposition = @(__original) { function getTroopComposition()
	{
		if (!::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo").getValue())
		{
			return __original();
		}

		// The following is similar to how vanilla sets it up, except we show the actual numbers.
		local ret = [];
		local champions = [];
		local entityTypes = array(::Const.EntityType.len(), 0);

		foreach (t in this.m.Troops)
		{
			if (t.Script.len() == "")
				continue;

			if (t.Variant != 0)
			{
				champions.push(t);
			}
			else
			{
				++entityTypes[t.ID];
			}
		}

		foreach (c in champions)
		{
			ret.push({id = 20,	type = "text",	icon = "ui/orientation/" + ::Const.EntityIcon[c.ID] + ".png", text = c.Name});
		}

		foreach (i, num in entityTypes)
		{
			if (num != 0)
			{
				ret.push({
					id = 20,
					type = "text",
					icon = "ui/orientation/" + ::Const.EntityIcon[i] + ".png",
					text = num + " " + (num == 1 ? ::Const.Strings.EntityName[i] : ::Const.Strings.EntityNamePlural[i])
				});
			}
		}

		return ret;
	}}.getTroopComposition;

	// The conditions that vanilla uses for entities that can join a combat with the player.
	// Holy sites, for example, aren't attackable, so they never join. Neither are towns, unless a contract changes that.
	q.RF_canJoinCombat <- { function RF_canJoinCombat()
	{
		return this.isAlive() && this.isAttackable() && this.getFaction() != 0 && this.getVisibilityMult() != 0.0;
	}}.RF_canJoinCombat;

	// Contracts that target this entity and are known to the player.
	q.RF_getKnownContractsTooltip <- { function RF_getKnownContractsTooltip()
	{
		local knownContractsEntries = [];
		foreach (c in ::World.Contracts.RF_getKnownContracts())
		{
			if (::MSU.isEqual(c.getHome(), this))
				continue;

			foreach (d in c.RF_getDestinations())
			{
				if (::MSU.isEqual(this, d))
				{
					knownContractsEntries.push({
						id = 200, type = "hint", icon = c.RF_getTooltipIcon(),
						text = ::Reforged.Mod.Tooltips.parseString(::Reforged.NestedTooltips.getNestedObjectName(c, "func:RF_getTooltip,contentType:settlement-status-effect"))
					});
					break;
				}
			}
		}

		if (knownContractsEntries.len() != 0)
		{
			return [{
				id = 200, type = "hint", icon = "ui/icons/contract_scroll.png",
				text = ::World.Retinue.hasFollower("follower.agent") ? "Relevant contracts" : "Known relevant contracts",
				children = knownContractsEntries
			}];
		}

		return [];
	}}.RF_getKnownContractsTooltip;

	q.RF_addDevSpawnInfo <- { function RF_addDevSpawnInfo( _tooltip )
	{
		// Add Cost/Strength to the tooltip if the associated mod setting is enabled.
		if (!this.isHiddenToPlayer() && this.m.Troops.len() != 0)
		{
			local cost = 0;
			local strength = 0;
			foreach (t in this.m.Troops)
			{
				cost += ::Const.World.Spawn.RF_ScriptToTroopMap[t.Script].Cost;
				strength += t.Strength;
			}
			_tooltip.push({
				id = 100,
				type = "hint",
				icon = "ui/icons/icon_contract_swords.png",
				text = format("Cost / Strength / Combats: %i / %i / %i", cost.tointeger(), strength.tointeger(), this.getFlags().has("RF_NumCombats") ? this.getFlags().get("RF_NumCombats") : 0)
			});
			_tooltip.push({
				id = 101,
				type = "hint",
				icon = "ui/icons/action_points.png",
				text = format("Spawned on Day: %i", this.getFlags().has("RF_SpawnDay") ? this.getFlags().get("RF_SpawnDay") : 0)
			});

			local spawnListID;
			if (this.getFlags().has("RF_Spawnlist"))
			{
				spawnListID = this.getFlags().get("RF_Spawnlist");
			}
			else if (this.isLocation() && this.m.DefenderSpawnList != null)
			{
				foreach (id, s in ::Const.World.Spawn)
				{
					if (s == this.m.DefenderSpawnList)
					{
						spawnListID = id;
						break;
					}
				}
			}
			if (spawnListID != null)
			{
				_tooltip.push({
					id = 102,	type = "hint",	icon = "ui/icons/special.png",
					text = "Spawnlist: " + spawnListID
				});
			}
		}
	}}.RF_addDevSpawnInfo;

	q.onDeserialize = @(__original) { function onDeserialize( _in )
	{
		__original(_in);

		// Update troop EntityType. Necessary to preserve entity names in parties
		// from older versions as we changed how entity types are added.
		// TODO: Should be removed in the next save breaking release.
		if (!::Reforged.Mod.Serialization.isSavedVersionAtLeast("0.8.18", _in.getMetaData()))
		{
			local troopScriptToEntityTypeMap = {};
			foreach (t in ::Const.World.Spawn.Troops)
			{
				troopScriptToEntityTypeMap[t.Script] <- t.ID;
			}

			foreach (t in this.m.Troops)
			{
				t.ID = troopScriptToEntityTypeMap[t.Script];
			}
		}
	}}.onDeserialize;
});

::Reforged.HooksMod.hookTree("scripts/entity/world/world_entity", function(q) {
	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret = __original();
		if (this.getFaction() == 0)
			return ret;

		// Add any known contracts related to this world entity to its tooltip.
		ret.extend(this.RF_getKnownContractsTooltip())

		if (::Reforged.Mod.ModSettings.getSetting("Dev_SpawnsInfo").getValue())
		{
			this.RF_addDevSpawnInfo(ret);
		}

		return ret;
	}}.getTooltip;
});
