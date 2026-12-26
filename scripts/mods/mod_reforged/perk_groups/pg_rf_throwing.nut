this.pg_rf_throwing <- ::inherit(::DynamicPerks.Class.PerkGroup, {
	m = {},
	function create()
	{
		this.m.ID = "pg.rf_throwing";
		this.m.Name = "Throwing";
		this.m.Icon = "ui/perk_groups/rf_throwing.png";
		this.m.Tree = [
			[],
			[],
			["perk.rf_hybridization"],
			["perk.mastery.throwing"],
			["perk.rf_opportunist"],
			[],
			[]
		];
	}

	function getSelfMultiplier( _perkTree )
	{
		local rSkill = _perkTree.getProjectedAttributesAvg()[::Const.Attributes.RangedSkill];

		// Dynamic Perks doesn't ask the background anymore after a -1, so we respect its 0 here (e.g. melee-only backgrounds)
		if (rSkill >= 70 && rSkill < 80 && _perkTree.getActor().getBackground().getPerkGroupMultiplier(this.getID(), _perkTree) != 0)
		{
			return -1;
		}

		local ret = 1.5;
		return rSkill < 70 ? ret * 0.5 : ret - 0.03 * ::Math.max(0, rSkill - 70);
	}
});
