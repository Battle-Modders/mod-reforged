::Reforged.HooksMod.hook("scripts/skills/effects/charmed_effect", function(q) {
	// Set by rf_beckoned_effect when the character arrives at his charmer during his own turn
	q.m.RF_IsEndingTurn <- false;

	q.onAdded = @(__original) { function onAdded()
	{
		__original();
		if (this.m.RF_IsEndingTurn)
		{
			// The current turn ends right away and must not count towards the duration
			this.addTurns(1);
			// The agent was replaced in the middle of the turn, so it never started the turn and would never finish it by itself
			this.getContainer().getActor().getAIAgent().setFinished(true);
		}
	}}.onAdded;
});
