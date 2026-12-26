::Reforged.HooksMod.hook("scripts/factions/faction_manager", function (q) {
	q.RF_createDraugr <- { function RF_createDraugr()
	{
		local f = ::new("scripts/factions/rf_draugr_faction");
		f.setID(this.m.Factions.len());
		f.setName("Barrowkin");
		f.setDiscovered(true);
		f.addTrait(::Const.FactionTrait.RF_Draugr);
		this.m.Factions.push(f);
	}}.RF_createDraugr;

	q.RF_createBeckoned <- { function RF_createBeckoned()
	{
		local f = ::new("scripts/factions/rf_beckoned_faction");
		f.setID(this.m.Factions.len());
		f.setName("Beckoned");
		f.setDiscovered(true);
		this.m.Factions.push(f);
	}}.RF_createBeckoned;

	q.RF_createBeckonedAlliances <- { function RF_createBeckonedAlliances()
	{
		for (local i = 0; i < this.m.Factions.len(); i++)
		{
			if (this.m.Factions[i] == null)
				continue;

			if (this.m.Factions[i].getType() == ::Const.FactionType.RF_Beckoned)
			{
				for (local j = 0; j < this.m.Factions.len(); j++)
				{
					if (this.m.Factions[j] != null)
					{
						this.m.Factions[i].addAlly(j);
					}
				}
				this.m.Factions[i].updatePlayerRelation();
			}
			else
			{
				for (local j = 0; j < this.m.Factions.len(); j++)
				{
					if (this.m.Factions[j] != null && this.m.Factions[j].getType() == ::Const.FactionType.RF_Beckoned)
					{
						this.m.Factions[i].addAlly(j);
					}
				}
			}
		}
	}}.RF_createBeckonedAlliances;

	q.createNobleHouses = @(__original) { function createNobleHouses()
	{
		// Switcheroo to allow the castle helmet faction to also appear
		local oldMathRand = ::Math.rand;
		::Math.rand = function( _min, _max )
		{
			if (_min == 2 && _max == 10) _min = 1;	// In vanilla only noble faction layouts 2 - 10 are considered. 1 is skipped. We fix that here.

			return oldMathRand(_min, _max);
		}

		local ret = __original();

		// Revert Switcheroo
		::Math.rand = oldMathRand;

		return ret;
	}}.createNobleHouses;

	q.createAlliances = @(__original) { function createAlliances()
	{
		if (this.getFactionOfType(::Const.FactionType.RF_Draugr) == null)
			this.RF_createDraugr();

		if (this.getFactionOfType(::Const.FactionType.RF_Beckoned) == null)
			this.RF_createBeckoned();

		__original();

		this.RF_createBeckonedAlliances();
	}}.createAlliances;

	// Saves from before the Beckoned faction existed don't contain it. It must be added on load, because
	// tactical_entity_manager sizes its arrays by the number of factions at the start of a battle.
	q.onDeserialize = @(__original) { function onDeserialize( _in )
	{
		__original(_in);

		if (this.getFactionOfType(::Const.FactionType.RF_Beckoned) == null)
		{
			this.RF_createBeckoned();
			this.RF_createBeckonedAlliances();
		}
	}}.onDeserialize;

	q.runSimulation = @(__original) { function runSimulation()
	{
		local draugr = this.getFactionOfType(::Const.FactionType.RF_Draugr);
		local ping = this.__ping;
		this.__ping = function()
		{
			draugr.update(true, true);
			ping();
		}
		__original();
		this.__ping = ping;
	}}.runSimulation;
});
