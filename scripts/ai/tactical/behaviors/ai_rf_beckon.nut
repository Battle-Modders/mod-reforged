// Separate from ai_charm, because selectSkill ignores range and charm only works in melee
this.ai_rf_beckon <- ::inherit("scripts/ai/tactical/behaviors/ai_charm", {
	m = {},
	function create()
	{
		this.ai_charm.create();
		this.m.ID = ::Const.AI.Behavior.ID.RF_Beckon;
		this.m.Order = ::Const.AI.Behavior.Order.RF_Beckon;
		this.m.PossibleSkills = ["actives.rf_beckon_skill"];
	}
});
