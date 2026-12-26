::Reforged.HooksMod.hook("scripts/skills/actives/footwork", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		this.m.AIBehaviorID = ::Const.AI.Behavior.ID.Disengage;
	}}.create;
});
