::Reforged.HooksMod.hook("scripts/factions/faction", function (q) {
	// Overwrite, because we only want to hide certain settlements at 50 relation, if they didn't have a recent relationship change with the player
	q.isHidden = @() { function isHidden()
	{
		return this.m.IsHidden || (this.m.IsHiddenIfNeutral && this.m.PlayerRelation == 50 && this.m.PlayerRelationChanges.len() == 0);
	}}.isHidden;

	q.RF_getTooltip <- { function RF_getTooltip()
	{
		local settlements = this.getSettlements();

		if (this.getType() == ::Const.FactionType.Settlement && settlements.len() == 1)
		{
			return settlements[0].getTooltip();
		}

		local ret = [
			{
				id = 1,	type = "title",	text = this.getName()
			},
			{
				id = 2, type = "description", text = (this.getMotto() == "" ? "" : this.getMotto() + "\n\n") + this.getDescription()
			},
			{
				id = 10, type = "hint", icon = this.getUIBanner(), text = "Relations: " + this.getPlayerRelationAsText()
			}
		];

		// List only discovered settlements.
		settlements = settlements.filter(@(_, _s) _s.isDiscovered());
		if (settlements.len() != 0)
		{
			// Sort military settlements before civilian ones.
			// Sort larger settlements before smaller ones.
			settlements.sort(function( _a, _b ) {
				if (_a.isMilitary() && !_b.isMilitary())
					return -1;
				if (!_a.isMilitary() && _b.isMilitary())
					return 1;
				if (_a.getSize() > _b.getSize())
					return -1;
				if (_a.getSize() < _b.getSize())
					return 1;
				return 0;
			});

			ret.push({
				id = 3, type = "hint",	 icon = "ui/icons/special.png",
				text = "Known settlements:",
				children = settlements.map(@(_s) {
							id = 3,	type = "text",	icon = _s.getImagePath(),
							text = ::Reforged.Mod.Tooltips.parseString(format("[%s|Obj+%s]", _s.getName(), ::Reforged.Mod.Tooltips.parseObject(_s)))
						})
			});
		}

		return ret;
	}}.RF_getTooltip;

	q.RF_getScoutingName <- { function RF_getScoutingName()
	{
		local type = this.getType();
		if (type in ::Reforged.Config.Scouting.FactionInfo && "Name" in ::Reforged.Config.Scouting.FactionInfo[type])
			return ::Reforged.Config.Scouting.FactionInfo[type].Name;

		return this.getName();
	}}.RF_getScoutingName;

	q.RF_getScoutingNameSingular <- { function RF_getScoutingNameSingular()
	{
		local type = this.getType();
		if (type in ::Reforged.Config.Scouting.FactionInfo && "NameSingular" in ::Reforged.Config.Scouting.FactionInfo[type])
			return ::Reforged.Config.Scouting.FactionInfo[type].NameSingular;

		return null;
	}}.RF_getScoutingNameSingular;

	q.RF_getScoutingIcon <- { function RF_getScoutingIcon()
	{
		local type = this.getType();
		if (type in ::Reforged.Config.Scouting.FactionInfo && "Icon" in ::Reforged.Config.Scouting.FactionInfo[type])
			return ::Reforged.Config.Scouting.FactionInfo[type].Icon;

		return "ui/orientation/player_01_orientation.png";
	}}.RF_getScoutingIcon;

	// Bare icon filename without "ui/orientation/" prefix or ".png" suffix (used by WorldCombatDialog)
	q.RF_getScoutingIconName <- { function RF_getScoutingIconName()
	{
		local icon = this.RF_getScoutingIcon();
		if (icon.find("ui/orientation/") == 0)
			icon = icon.slice("ui/orientation/".len());
		if (icon.len() > 4 && icon.slice(icon.len() - 4) == ".png")
			icon = icon.slice(0, icon.len() - 4);
		return icon;
	}}.RF_getScoutingIconName;
});
