::Reforged.HooksMod.hook("scripts/skills/backgrounds/executioner_background", function(q) {
	q.createPerkTreeBlueprint = @() { function createPerkTreeBlueprint()
	{
		return ::new(::DynamicPerks.Class.PerkTree).init({
			DynamicMap = {
				"pgc.rf_exclusive_1": [],
				"pgc.rf_shared_1": [],
				"pgc.rf_weapon": [
                    "pg.rf_axe",
                    "pg.rf_cleaver",
                    "pg.rf_sword"
                ],
				"pgc.rf_armor": [],
				"pgc.rf_fighting_style": []
			}
		});
	}}.createPerkTreeBlueprint;

	q.getPerkGroupCollectionMin = @() { function getPerkGroupCollectionMin( _collection )
	{
		switch (_collection.getID())
		{
            case "pgc.rf_weapon":
				return _collection.getMin() + 2;

			case "pgc.rf_armor":
				return _collection.getMin() - 1;
		}
	}}.getPerkGroupCollectionMin;

	q.getPerkGroupMultiplier = @() { function getPerkGroupMultiplier( _groupID, _perkTree )
	{
        if (::Reforged.Skills.getPerkGroupMultiplier_MeleeOnly(_groupID, _perkTree) == 0)
			return 0;

		switch (_groupID)
		{
			case "pg.rf_agile":
			case "pg.rf_fast":
				return 0.5;

            case "pg.rf_tough":
            case "pg.rf_vigorous":
				return 2.0;

            case "pg.rf_unstoppable":
            case "pg.rf_vicious":
				return 3.0;

			case "pg.rf_shield":
                return 0;
		}
	}}.getPerkGroupMultiplier;

	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret = __original();
		
		// Remove the headshot entry from vanilla
		foreach (i, entry in ret)
		{
			if (entry.id == 11 && entry.icon == "ui/icons/chance_to_hit_head.png")
			{
				ret.remove(i);
				break;
			}
		}
		
		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/special.png",
			text = ::Reforged.Mod.Tooltips.parseString("Has the [$ $|Perk+perk_coup_de_grace] perk permanently for free")
		});
		
		return ret;
	}}.getTooltip;

	// Add non-refundable Executioner perk
    q.onAdded = @(__original) { function onAdded()
	{
		if (this.m.IsNew)
		{
			this.getContainer().add(::Reforged.new("scripts/skills/perks/perk_coup_de_grace", function(o) {
				o.m.IsRefundable = false;
			}));
		}
		return __original();
	}}.onAdded;

	// The perk can't be added to the perk tree in onAdded, because Dynamic Perks builds the tree of a new character after that.
	q.onBuildPerkTree = @() { function onBuildPerkTree()
	{
		local perkTree = this.getContainer().getActor().getPerkTree();
		if (!perkTree.hasPerk("perk.coup_de_grace"))
		{
			perkTree.addPerk("perk.coup_de_grace", 2);
		}
	}}.onBuildPerkTree;

	// Remove chance to hit the head from vanilla.
	q.onUpdate = @(__original) { function onUpdate( _properties )
	{
		local original_HitChanceHead = _properties.HitChance[::Const.BodyPart.Head];
		__original(_properties);
		_properties.HitChance[::Const.BodyPart.Head] = original_HitChanceHead;
	}}.onUpdate;
});
