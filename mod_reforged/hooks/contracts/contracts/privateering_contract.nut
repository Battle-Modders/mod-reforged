::Reforged.HooksMod.hook("scripts/contracts/contracts/privateering_contract", function(q) {
	q.RF_getOriginText = @(__original) { function RF_getOriginText()
	{
		// The home and some of the targets are only set when the contract starts
		if (!this.isStarted())
			return __original();

		return ::Reforged.Mod.Tooltips.parseString(format("Against %s", ::Reforged.NestedTooltips.getNestedFactionName(::World.FactionManager.getFaction(this.m.Flags.get("FeudingHouseID")))));
	}}.RF_getOriginText;
});
