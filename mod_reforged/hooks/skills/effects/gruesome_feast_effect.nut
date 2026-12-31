::Reforged.HooksMod.hook("scripts/skills/effects/gruesome_feast_effect", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		// Vanilla is missing a description for this skill
		this.m.Description = "Having feasted on a corpse, this monster has grown larger and more powerful.";
	}}.create;

	// Vanilla doesn't have a getTooltip function defined for this skill
	q.getTooltip = @() { function getTooltip()
	{
		local ret = this.skill.getTooltip();

		// The dummy player used for nested tooltips has no getSize function, so we list the values of both sizes
		if (::MSU.isEqual(this.getContainer().getActor(), ::MSU.getDummyPlayer()))
		{
			ret.push({
				id = 9,
				type = "text",
				icon = "ui/icons/special.png",
				text = "After growing once / twice:"
			});

			foreach (i, entry in [
				["ui/icons/health.png", 120, 300, "[Hitpoints|Concept.Hitpoints]"],
				["ui/icons/melee_skill.png", 10, 20, "[Melee Skill|Concept.MeleeSkill]"],
				["ui/icons/melee_defense.png", 5, 10, "[Melee Defense|Concept.MeleeDefense]"],
				["ui/icons/ranged_defense.png", -5, -10, "[Ranged Defense|Concept.RangeDefense]"],
				["ui/icons/bravery.png", 30, 60, "[Resolve|Concept.Bravery]"],
				["ui/icons/regular_damage.png", 15, 30, "Minimum Damage"],
				["ui/icons/regular_damage.png", 20, 40, "Maximum Damage"],
				["ui/icons/initiative.png", -15, -30, "[Initiative|Concept.Initiative]"]
			])
			{
				ret.push({
					id = 10 + i,
					type = "text",
					icon = entry[0],
					text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorizeValue(entry[1], {AddSign = true}) + " / " + ::MSU.Text.colorizeValue(entry[2], {AddSign = true}) + " " + entry[3])
				});
			}

			return ret;
		}

		local size = this.getContainer().getActor().getSize();
		if (size == 2)
		{
			ret.push({
				id = 10,
				type = "text",
				icon = "ui/icons/health.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+120") + " [Hitpoints|Concept.Hitpoints]")
			});
			ret.push({
				id = 11,
				type = "text",
				icon = "ui/icons/melee_skill.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+10") + " [Melee Skill|Concept.MeleeSkill]")
			});
			ret.push({
				id = 12,
				type = "text",
				icon = "ui/icons/melee_defense.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+5") + " [Melee Defense|Concept.MeleeDefense]")
			});
			ret.push({
				id = 13,
				type = "text",
				icon = "ui/icons/ranged_defense.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorNegative("-5") + " [Ranged Defense|Concept.RangeDefense]")
			});
			ret.push({
				id = 14,
				type = "text",
				icon = "ui/icons/bravery.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+30") + " [Resolve|Concept.Bravery]")
			});
			ret.push({
				id = 15,
				type = "text",
				icon = "ui/icons/regular_damage.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+15") + " Minimum Damage")
			});
			ret.push({
				id = 16,
				type = "text",
				icon = "ui/icons/regular_damage.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+20") + " Maximum Damage")
			});
			ret.push({
				id = 17,
				type = "text",
				icon = "ui/icons/initiative.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorNegative("-15") + " [Initiative|Concept.Initiative]")
			});
		}
		else if (size == 3)
		{
			ret.push({
				id = 10,
				type = "text",
				icon = "ui/icons/health.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+300") + " [Hitpoints|Concept.Hitpoints]")
			});
			ret.push({
				id = 11,
				type = "text",
				icon = "ui/icons/melee_skill.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+20") + " [Melee Skill|Concept.MeleeSkill]")
			});
			ret.push({
				id = 12,
				type = "text",
				icon = "ui/icons/melee_defense.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+10") + " [Melee Defense|Concept.MeleeDefense]")
			});
			ret.push({
				id = 13,
				type = "text",
				icon = "ui/icons/ranged_defense.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorNegative("-10") + " [Ranged Defense|Concept.RangeDefense]")
			});
			ret.push({
				id = 14,
				type = "text",
				icon = "ui/icons/bravery.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+60") + " [Resolve|Concept.Bravery]")
			});
			ret.push({
				id = 15,
				type = "text",
				icon = "ui/icons/regular_damage.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+30") + " Minimum Damage")
			});
			ret.push({
				id = 16,
				type = "text",
				icon = "ui/icons/regular_damage.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorPositive("+40") + " Maximum Damage")
			});
			ret.push({
				id = 17,
				type = "text",
				icon = "ui/icons/initiative.png",
				text = ::Reforged.Mod.Tooltips.parseString(::MSU.Text.colorNegative("-30") + " [Initiative|Concept.Initiative]")
			});
		}

		return ret;
	}}.getTooltip;
});
