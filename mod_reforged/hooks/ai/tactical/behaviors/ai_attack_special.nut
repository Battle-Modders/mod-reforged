::Reforged.HooksMod.hook("scripts/ai/tactical/behaviors/ai_attack_special", function(q) {
	::MSU.Array.removeValues(q.m.PossibleSkills, ["actives.perforate", "actives.skewer"]);	
});
