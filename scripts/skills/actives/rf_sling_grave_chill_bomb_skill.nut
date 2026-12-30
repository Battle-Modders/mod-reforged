local obj = ::Reforged.InheritHelper.slingItemSkill("rf_throw_grave_chill_bomb_skill");

// Use MSU.Table.merge to overwrite functions so that function names are preserved in stackinfos
local create = obj.create;
local getTooltip = obj.getTooltip;
::MSU.Table.merge(obj, {
	function create()
	{
		create();
		this.m.Icon = "skills/rf_sling_grave_chill_bomb_skill.png";
		this.m.IconDisabled = "skills/rf_sling_grave_chill_bomb_skill_sw.png";
		this.m.Overlay = "rf_sling_grave_chill_bomb_skill";
	}

	function getTooltip()
	{
		// Unlike the vanilla throw skills, the parent skill has its own entry about the range (id 7)
		return getTooltip().filter(@(_, _entry) _entry.id != 7);
	}
});

this.rf_sling_grave_chill_bomb_skill <- ::inherit("scripts/skills/actives/rf_throw_grave_chill_bomb_skill", obj);
