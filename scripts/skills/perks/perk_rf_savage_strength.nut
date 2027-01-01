this.perk_rf_savage_strength <- ::inherit("scripts/skills/skill", {
	m = {
		Mult = 0.75
	},
	function create()
	{
		this.m.ID = "perk.rf_savage_strength";
		this.m.Name = ::Const.Strings.PerkName.RF_SavageStrength;
		this.m.Description = ::Const.Strings.PerkDescription.RF_SavageStrength;
		this.m.Icon = "ui/perks/perk_rf_savage_strength.png";
		this.m.Type = ::Const.SkillType.Perk;
		this.m.Order = ::Const.SkillOrder.Any;
	}

	function onAfterUpdate( _properties )
	{
		foreach (item in this.getContainer().getActor().getItems().getAllItems())
		{
			if (!item.isItemType(::Const.Items.ItemType.Weapon))
				continue;

			foreach (s in item.getSkills())
			{
				s.m.FatigueCostMult *= this.m.Mult;
			}
		}
	}
});
