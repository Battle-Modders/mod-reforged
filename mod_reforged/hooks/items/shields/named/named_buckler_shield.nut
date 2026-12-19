::Reforged.HooksMod.hook("scripts/items/shields/named/named_buckler_shield", function(q) {
	q.m.BaseItemScript = "scripts/items/shields/buckler_shield";

	q.setValuesBeforeRandomize = @(__original) { function setValuesBeforeRandomize( _baseItem )
	{
		__original(_baseItem);
		this.m.Condition = _baseItem.m.Condition * 2; // Vanilla 48
		this.m.ConditionMax = _baseItem.m.ConditionMax * 2; // Vanilla 48
	}}.setValuesBeforeRandomize;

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
