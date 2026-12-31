::Reforged.HooksMod.hook("scripts/skills/actives/throw_golem_skill", function(q) {
	q.create = @(__original) { function create()
	{
		__original();
		// Vanilla is missing a description for this skill
		this.m.Description = "Throw a boulder of your sand and stone at a target, splitting yourself into smaller living bits!";
	}}.create;

	// Vanilla doesn't have a getTooltip function defined for this skill
	q.getTooltip = @() { function getTooltip()
	{
		local ret = this.getDefaultTooltip();
		local actor = this.getContainer().getActor();
		local isDummy = ::MSU.isEqual(actor, ::MSU.getDummyPlayer());
		local entityType = isDummy ? ::Const.EntityType.SandGolem : actor.getType();
		local name = ::Const.Strings.EntityName[entityType];
		local namePlural = ::Const.Strings.EntityNamePlural[entityType];

		// The dummy player has no getSize function
		local splitText;
		switch (isDummy ? 0 : actor.getSize())
		{
			case 3:
				splitText = "one medium and two small " + namePlural + " adjacent to you";
				break;

			case 2:
				splitText = "one small " + name + " adjacent to you";
				break;

			default:
				splitText = "smaller " + namePlural + " adjacent to you: one medium and two small if you are large, one small if you are medium";
		}

		ret.extend([
			{
				id = 10,
				type = "text",
				icon = "ui/icons/special.png",
				text = format("Will spawn %s%s adjacent to the target", ::Const.Strings.getArticle(name), name)
			},
			{
				id = 11,
				type = "text",
				icon = "ui/icons/special.png",
				text = "Will reduce your size and spawn " + splitText
			},
			{
				id = 12,
				type = "text",
				icon = "ui/icons/vision.png",
				text = "Has a range of " + ::MSU.Text.colorizeValue(this.getMaxRange()) + " tiles"
			}
		]);
		return ret;
	}}.getTooltip;
});
