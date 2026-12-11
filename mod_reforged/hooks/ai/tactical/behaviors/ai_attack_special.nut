::Reforged.HooksMod.hook("scripts/ai/tactical/behaviors/ai_attack_special", function(q) {
	// We changed Perforate in Reforged so we implemented a custom behavior for it.
	// We have a custom behavior for Lunge in Reforged.
	::MSU.Array.removeValues(q.m.PossibleSkills, ["actives.perforate", "actives.lunge"]);
});
