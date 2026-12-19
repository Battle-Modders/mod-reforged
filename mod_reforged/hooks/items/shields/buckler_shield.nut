::Reforged.HooksMod.hook("scripts/items/shields/buckler_shield", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.m.ReachIgnore = 1;
		this.m.RangedDefense = 0; // vanilla 5
		this.m.Condition = 30; // vanilla 16
		this.m.ConditionMax = 30; // vanilla 16
	}}.create;

	q.getTooltip = @(__original) { function getTooltip()
	{
		local ret = __original();
		ret.push({
			id = 10, type = "text", icon = "ui/icons/special.png",
			text = ::Reforged.Mod.Tooltips.parseString("Retain the double grip bonus if [engaged in melee|Concept.ZoneOfControl] with a single opponent")
		});
		return ret;
	}}.getTooltip;
});
