local getThresholdForInjury = function( _script )
{
	foreach (entry in ::Const.Injury.All)
	{
		if (entry.Script == _script)
			return entry.Threshold * 100;
	}
}

// Apply nesting in events
{
	// World entities get assigned their labels during `updateStrength` when they spawn
	// during events or contracts. The label assigns their name by using getName(). We need
	// to return a name during this time that isn't nested with tooltip tags.
	::Reforged.HooksMod.hookTree("scripts/entity/world/world_entity", function(q) {
		q.updateStrength = @(__original) { function updateStrength()
		{
			local original_IsApplyingNestingForEvents = ::Reforged.NestedTooltips.__IsApplyingNestingForEvents;
			::Reforged.NestedTooltips.__IsApplyingNestingForEvents = 0;
			__original();
			::Reforged.NestedTooltips.__IsApplyingNestingForEvents = original_IsApplyingNestingForEvents;
		}}.updateStrength;
	});

	::Reforged.HooksMod.hookTree("scripts/entity/tactical/actor", function(q) {
		q.getName = @(__original) { function getName()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|EventActor+%i]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.getID())) : __original();
		}}.getName;

		q.getNameOnly = @(__original) { function getNameOnly()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|EventActor+%i]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.getID())) : __original();
		}}.getNameOnly;
	});

	::Reforged.HooksMod.hookTree("scripts/items/item", function(q) {
		q.getName = @(__original) { function getName()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|Obj+%s,contentType:ui-item]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), ::Reforged.Mod.Tooltips.parseObject(this))) : __original();
		}}.getName;

		q.getIcon = @(__original) { function getIcon()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[Img/gfx/ui/items/%s|Obj+%s,contentType:ui-item]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), ::Reforged.Mod.Tooltips.parseObject(this))) : __original();
		}}.getIcon;
	});

	::Reforged.HooksMod.hookTree("scripts/skills/skill", function(q) {
		q.getName = @(__original) { function getName()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|Skill+%s%s]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.ClassName, ::MSU.isNull(this.getContainer()) ? "" : ",entityId:" + this.getContainer().getActor().getID())) : __original();
		}}.getName;

		if (q.contains("getNameOnly"))
		{
			q.getNameOnly = @(__original) { function getNameOnly()
			{
				return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|Skill+%s%s]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.ClassName, ::MSU.isNull(this.getContainer()) ? "" : ",entityId:" + this.getContainer().getActor().getID())) : __original();
			}}.getNameOnly;
		}

		q.getIcon = @(__original) { function getIcon()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[Img/gfx/%s|Skill+%s%s]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.ClassName, ::MSU.isNull(this.getContainer()) ? "" : ",entityId:" + this.getContainer().getActor().getID())) : __original();
		}}.getIcon;

		q.getIconColored = @(__original) { function getIconColored()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[Img/gfx/%s|Skill+%s%s]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.ClassName, ::MSU.isNull(this.getContainer()) ? "" : ",entityId:" + this.getContainer().getActor().getID())) : __original();
		}}.getIconColored;

		q.getIconDisabled = @(__original) { function getIconDisabled()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[Img/gfx/%s|Skill+%s%s]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.ClassName, ::MSU.isNull(this.getContainer()) ? "" : ",entityId:" + this.getContainer().getActor().getID())) : __original();
		}}.getIconDisabled;
	});

	::Reforged.HooksMod.hookTree("scripts/factions/faction", function(q) {
		q.getName = @(__original) { function getName()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|Faction+%i]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.getID())) : __original();
		}}.getName;

		// Some entities are spawned during event/contract `setScreen` while isApplyingNestingForEvents is true.
		// This causes the `_name` passed here to sometimes contain nested tooltip tags. So we have to clean up
		// the name otherwise the world map label for the entity ends up with the tooltip tags.
		// Note: An alternative would be to allow nested tooltips in name (so they appear in the tooltip of the entity)
		// but hook `updateStrength` to retroactively remove the tooltips from the name label.
		q.spawnEntity = @(__original) { function spawnEntity( _tile, _name, _uniqueName, _template, _resources, _minibossify = 0 )
		{
			if (::Reforged.NestedTooltips.isApplyingNestingForEvents())
			{
				_name = ::Reforged.Mod.Tooltips.removeAllFromString(_name);
			}
			return __original(_tile, _name, _uniqueName, _template, _resources, _minibossify);
		}}.spawnEntity;

		if (q.contains("getNameOnly"))
		{
			q.getNameOnly = @(__original) { function getNameOnly()
			{
				return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|Faction+%i]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.getID())) : __original();
			}}.getNameOnly;
		}
	});

	::Reforged.HooksMod.hookTree("scripts/entity/world/world_entity", function(q) {
		q.getName = @(__original) { function getName()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|WorldEntity+%i]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.getID())) : __original();
		}}.getName;
	});

	::Reforged.HooksMod.hookTree("scripts/entity/world/attached_location", function(q) {
		q.getRealName = @(__original) { function getRealName()
		{
			return ::Reforged.NestedTooltips.isApplyingNestingForEvents() ? ::Reforged.Mod.Tooltips.parseString(format("[%s|WorldEntity+%i]", ::Reforged.Mod.Tooltips.removeAllFromString(__original()), this.getID())) : __original();
		}}.getRealName;
	});

	::Reforged.QueueBucket.Late.push(function() {
		::Reforged.HooksMod.hook("scripts/statistics/statistics_manager", function(q) {
			q.addFallen = @(__original) { function addFallen( _fallen )
			{
				// Remove nested tooltip tags from the fallen data in case addFallen is called during events
				// e.g. from "hedgeknight_vs_hedgeknight_event" and "cultist_origin_sacrifice_event" so that
				// the name stored in the Obituary is without these tags.
				if (::Reforged.NestedTooltips.isApplyingNestingForEvents())
				{
					foreach (k, v in _fallen)
					{
						if (typeof v == "string")
						{
							_fallen[k] = ::Reforged.Mod.Tooltips.removeAllFromString(v);
						}
					}
				}

				__original(_fallen);
			}}.addFallen;
		});
	});
}

::Reforged.NestedTooltips <- {
	__IsApplyingNestingForEvents = 0,

	Tooltips = {
		Concept = {}
	},
	AutoConcepts = [
		"character-stats.ActionPoints",
		"character-stats.Hitpoints",
		"character-stats.Morale",
		"character-stats.Fatigue",
		"character-stats.MaximumFatigue",
		"character-stats.ArmorHead",
		"character-stats.ArmorBody",
		"character-stats.MeleeSkill",
		"character-stats.RangeSkill",
		"character-stats.MeleeDefense",
		"character-stats.RangeDefense",
		"character-stats.SightDistance",
		"character-stats.RegularDamage",
		"character-stats.CrushingDamage",
		"character-stats.ChanceToHitHead",
		"character-stats.Initiative",
		"character-stats.Bravery",
		"character-stats.Talent",
		"character-stats.SightDistance"

		"character-screen.left-panel-header-module.Experience",
		"character-screen.left-panel-header-module.Level",

		"assets.BusinessReputation",
		"assets.MoralReputation"
	],

	function setApplyNestingForEvents( _apply )
	{
		// Have to do it as a "stack" because functions which set this on/off
		// can be called from within themselves and we don't want to set it to
		// false in the middle of such a call stack.
		if (_apply)
			this.__IsApplyingNestingForEvents += 1;
		else if (this.__IsApplyingNestingForEvents > 0)
			this.__IsApplyingNestingForEvents -= 1;
	}

	function isApplyingNestingForEvents()
	{
		return this.__IsApplyingNestingForEvents != 0;
	}

	function getNestedPerkName( _obj, _extraData = null )
	{
		local perkDef = ::Const.Perks.findById(_obj.getID());
		return format("[%s|Perk+%s%s]", perkDef != null ? perkDef.Name : _obj.m.Name, _obj.ClassName, _extraData == null ? "" : "," + _extraData);
	}

	function getNestedPerkImage( _obj, _extraData = null )
	{
		local perkDef = ::Const.Perks.findById(_obj.getID());
		return format("[Img/gfx/%s|Perk+%s%s,cssClass:rf-nested-skill-image]", perkDef != null ? perkDef.Icon : _obj.getIcon(), _obj.ClassName, _extraData == null ? "" : "," + _extraData);
	}

	function getNestedSkillName( _obj, _extraData = null, _getName = false )
	{
		// We use `.m.Name` instead of `getName()` because some skills (e.g. status effects)
		// modify the name during getName() e.g. to add info about the number of stacks
		return format("[%s|Skill+%s%s]", _getName ? _obj.getName() : _obj.m.Name, _obj.ClassName, _extraData == null ? "" : "," + _extraData);
	}

	function getNestedSkillImage( _obj, _extraData = null, _checkUsability = false )
	{
		local icon = !_checkUsability || _obj.isUsable() && _obj.isAffordable() ? _obj.getIconColored() : _obj.getIconDisabled();
		return format("[Img/gfx/%s|Skill+%s%s,cssClass:rf-nested-skill-image]", icon, _obj.ClassName, _extraData == null ? "" : "," + _extraData);
	}

	function getNestedItemName( _obj, _extraData = null )
	{
		return format("[%s|Item+%s%s]", _obj.getName(), _obj.ClassName, _extraData == null ? "" : "," + _extraData);
	}

	function getNestedItemImage( _obj, _extraData = null )
	{
		return format("[Img/gfx/ui/items/%s|Item+%s%s]", _obj.getIcon(), _obj.ClassName, _extraData == null ? "" : "," + _extraData);
	}

	function getNestedEntityImage( _obj, _extraData = null )
	{
		return format("[Img/gfx/ui/orientation/%s.png|Entity+%i%s,cssClass:rf-nested-skill-image]", _obj.getOverlayImage(), _obj.getID(), _extraData == null ? "" : "," + _extraData);
	}

	function getNestedEntityName( _obj, _extraData = null )
	{
		return format("[%s|Entity+%i%s]", _obj.getName(), _obj.getID(), _extraData == null ? "" : "," + _extraData);
	}

	function getNestedWorldEntityName( _obj, _extraData = null )
	{
		return format("[%s|WorldEntity+%i%s]", _obj.getName(), _obj.getID(), _extraData == null ? "" : "," + _extraData);
	}

	function getNestedFactionName( _obj, _extraData = null )
	{
		return format("[%s|Faction+%i%s]", _obj.getName(), _obj.getID(), _extraData == null ? "" : "," + _extraData);
	}

	function getNestedObjectName( _obj, _extraData = null )
	{
		return format("[%s|Obj+%s%s]", _obj.getName(), ::Reforged.Mod.Tooltips.parseObject(_obj), _extraData == null ? "" : "," + _extraData);
	}
}

::Reforged.QueueBucket.FirstWorldInit.push(function() {
	foreach (concept in ::Reforged.NestedTooltips.AutoConcepts)
	{
		local c = concept;
		::Reforged.NestedTooltips.Tooltips.Concept[split(concept, ".").top()] <- ::MSU.Class.CustomTooltip(function ( _data ) {
			// If ExtraData is not null, we expect it to be the entityId as string which we convert to integer.
			// TODO: When mod_nested_tooltips provides a standardized function to parse ExtraData we should switch to that.
			local entityId = _data.ExtraData ? _data.ExtraData.tointeger() : ::MSU.getDummyPlayer().getID();
			return ::TooltipScreen.m.TooltipEvents.general_queryUIElementTooltipData(entityId, c, null);
		});
	}

	::MSU.Table.merge(::Reforged.NestedTooltips.Tooltips.Concept, {
		Disabled = ::MSU.Class.BasicTooltip("Disabled", ::Reforged.Mod.Tooltips.parseString("A disabled character is unable to act and will skip their [turn|Concept.Turn].\n\nExamples of [effects|Concept.StatusEffect] which can cause a character to become disabled include [$ $|Skill+stunned_effect] and [$ $|Skill+sleeping_effect].")),
		Rooted = ::MSU.Class.BasicTooltip("Rooted", ::Reforged.Mod.Tooltips.parseString("A rooted character is stuck in place - unable to move or be moved from their position.\n\nExamples of [effects|Concept.StatusEffect] which can cause a character to become rooted include [$ $|Skill+net_effect] and [$ $|Skill+web_effect].")),
		Wait = ::MSU.Class.BasicTooltip("Wait", ::Reforged.Mod.Tooltips.parseString(format("If you are not the last character in the [turn order|Concept.Turn] in a [round|Concept.Round], you may use the Wait action. This moves you to the end of the current [turn order|Concept.Turn], allowing you to act again before the end of the [round|Concept.Round].\n\nYou can only use Wait once per [turn|Concept.Turn].%s", ::Const.CharacterProperties.InitiativeAfterWaitMult == 1.0 ? "" : "\n\nUsing Wait causes your [turn order|Concept.Turn] in the next [round|Concept.Round] to be calculated with " + ::MSU.Text.colorizeMult(::Const.CharacterProperties.InitiativeAfterWaitMult) + " " + (::Const.CharacterProperties.InitiativeAfterWaitMult > 1.0 ? "more" : "less") + " [Initiative|Concept.Initiative]."))),
		Perk = ::MSU.Class.BasicTooltip("Perk", ::Reforged.Mod.Tooltips.parseString("As characters gain levels, they unlock perk points which can be spent to unlock powerful perks. Perks grant a character permanent bonuses or unlock new skills for use. The character\'s current [perk tier|Concept.PerkTier] increases by 1 each time a perk point is spent.")),
		StatusEffect = ::MSU.Class.BasicTooltip("Status Effect", ::Reforged.Mod.Tooltips.parseString("Status effects are positive or negative effects on a character, which are mostly temporary. A status effect can have various effects ranging from increasing/decreasing [attributes|Concept.CharacterAttribute] to unlocking new abilities.")),
		Injury = ::MSU.Class.BasicTooltip("Injury", ::Reforged.Mod.Tooltips.parseString("If sufficient damage is dealt to [Hitpoints|Concept.Hitpoints] during combat, characters can sustain an injury. Injuries are [status effects|Concept.StatusEffect] that confer various maluses.\n\nInjuries sustained during combat are [temporary|Concept.InjuryTemporary], and will heal over time. Such injuries can be treated at a Temple for faster healing.\n\nIf a character is killed during combat, they have a chance to be struck down instead of being killed and survive the battle with a [permanent injury|Concept.InjuryPermanent]"))
		InjuryTemporary = ::MSU.Class.BasicTooltip("Temporary Injury", ::Reforged.Mod.Tooltips.parseString("Temporary injuries are received during combat when the damage to [Hitpoints|Concept.Hitpoints] received by a character exceeds the injury threshold. These injuries heal over time, but can be treated at a Temple for faster healing."))
		InjuryPermanent = ::MSU.Class.BasicTooltip("Permanent Injury", ::Reforged.Mod.Tooltips.parseString("Permanent injuries are received when a character is \'struck down\' during combat instead of being killed. These injuries, and the maluses they incur, are forever.")),
		InjuryThreshold = ::MSU.Class.BasicTooltip("Injury Threshold", ::Reforged.Mod.Tooltips.parseString("If the damage received to [Hitpoints|Concept.Hitpoints] is at least " + ::MSU.Text.colorNegative(::Const.Combat.InjuryMinDamage) + " and is greater than a certain percentage of the maximum [Hitpoints|Concept.Hitpoints], the character receives an [injury|Concept.InjuryTemporary]. This percentage can be modified by certain [perks|Concept.Perk] or traits of both the attacker and the target.\n\nCertain [injuries|Concept.InjuryTemporary] require this percentage to be at least a certain value before they can be inflicted, with heavier [injuries|Concept.InjuryTemporary] requiring a higher percentage.\n\nFor example the threshold for [$ $|Skill+cut_arm_injury] is " + ::MSU.Text.colorNegative(getThresholdForInjury("injury/cut_arm_injury") + "%") + " and that of [$ $|Skill+split_hand_injury] is " + ::MSU.Text.colorNegative(getThresholdForInjury("injury/split_hand_injury") + "%") + ".")),
		Reach = ::MSU.Class.CustomTooltip(function(_data){
			local ret = [
			{
				id = 1,
				type = "title",
				text = "Reach"
			},
			{
				id = 2,
				type = "description",
				text = ::Reforged.Mod.Tooltips.parseString("Reach is a depiction of how far a character\'s attacks can reach, making melee combat easier against targets with shorter reach.\n\n[Melee skill|Concept.MeleeSkill] is increased when attacking opponents with shorter reach, and reduced against opponents with longer reach. Reach has diminishing returns, starting at " + ::Reforged.Reach.BonusPerReach + " and dropping by 1 to a minimum of 1. It only applies when attacking a target adjacent to you or up to 2 tiles away with nothing between you and the target.\n\nAfter a successful hit, the target\'s [Reach Advantage|Concept.ReachAdvantage] is lost until the attacker misses, swaps an item, waits or ends their turn.\n\nShields can negate some or all of the target\'s [Reach Advantage|Concept.ReachAdvantage]. Characters who are rooted have their Reach halved. Those without a melee attack have no Reach.")
			}]
			if ("entityId" in _data && "TooltipEvents" in this.getroottable())
			{
				ret.extend(::TooltipEvents.getBaseAttributesTooltip( _data.entityId, _data.elementId, null));
			}
			return ret;
		}),
		ReachIgnoreOffensive = ::MSU.Class.BasicTooltip("Offensive Reach Ignore", ::Reforged.Mod.Tooltips.parseString(@"This represents the amount of [Reach Disadvantage|Concept.ReachDisadvantage] that a character can ignore when attacking a target with higher [Reach|Concept.Reach].")),
		ReachIgnoreDefensive = ::MSU.Class.BasicTooltip("Defensive Reach Ignore", ::Reforged.Mod.Tooltips.parseString(@"This represents the amount of [Reach Disadvantage|Concept.ReachDisadvantage] that a character can ignore when defending against an attacker who has higher [Reach|Concept.Reach].")),
		ReachAdvantage = ::MSU.Class.BasicTooltip("Reach Advantage", ::Reforged.Mod.Tooltips.parseString("A character is considered to have Reach Advantage when their [Reach|Concept.Reach] is greater than that of the other character during an attack. The Reach Advantage in this case refers to the difference in the two characters' [Reach|Concept.Reach] values.\n\nIf a character has a shield equipped, the shield can help negate the Reach Advantage of an attacker, and with the [$ $|Perk+perk_duelist] perk, can also help negate that of a target.")),
		ReachDisadvantage = ::MSU.Class.BasicTooltip("Reach Disadvantage", ::Reforged.Mod.Tooltips.parseString("A character is considered to have Reach Disadvantage when their [Reach|Concept.Reach] is lower than that of the other character during an attack. The Reach Disadvantage in this case refers to the difference in the two characters' [Reach|Concept.Reach] values.")),
		PerkTier = ::MSU.Class.BasicTooltip("Perk Tier", ::Reforged.Mod.Tooltips.parseString("[Perks|Concept.Perk] are distributed in a character\'s perk tree across 7 rows which are known as tiers. A character must have spent at least as many perk points as the tier-1 to be able to access the perks on that tier.")),
		StackMultiplicatively = ::MSU.Class.BasicTooltip("Stacking Multiplicatively", ::Reforged.Mod.Tooltips.parseString("Values can stack multiplicatively or [additively|Concept.StackAdditively]. Multiplicative stacking means that the values are multiplied.\n\nFor example, imagine a value of 100. Two skills that both increase this by 40% and stack multiplicatively increase the value by a total of 1.4 x 1.4 = 1.96 times, so it becomes 100 x 1.96 = 196. Two skills that reduce it by 40% and stack multiplicatively reduce it by (1.0 - 0.4) x (1.0 - 0.4) = 0.36 times, so it becomes 100 x 0.36 = 36.\n\nGenerally, [additive stacking|Concept.StackAdditively] is stronger when reducing a value or when the value is small and multiplicative stacking is stronger when increasing a value or when the value is large.")),
		StackAdditively = ::MSU.Class.BasicTooltip("Stacking Additively", ::Reforged.Mod.Tooltips.parseString("Values can stack [multiplicatively|Concept.StackMultiplicatively] or additively. Additive stacking means that the values are added.\n\nFor example, imagine a value of 100. Two skills that both increase this by 40% and stack additively increase the value by a total of 1.0 + 0.4 + 0.4 = 1.8 times, so it becomes 100 x 1.8 = 180. Two skills that reduce it by 40% and stack additively reduce it by 1.0 - 0.4 - 0.4 = 0.2 times, so it becomes 100 x 0.2 = 20.\n\nGenerally, additive stacking is stronger when reducing a value or when the value is small and [multiplicative stacking|Concept.StackMultiplicatively] is stronger when increasing a value or when the value is large.")),
		CharacterAttribute = ::MSU.Class.BasicTooltip("Character Attribute", ::Reforged.Mod.Tooltips.parseString("Characters in Battle Brothers have various attributes that describe the character\'s skill and/or aptitude in certain areas. Attributes include: [Hitpoints|Concept.Hitpoints], [Fatigue|Concept.Fatigue], [Resolve|Concept.Bravery], [Initiative|Concept.Initiative] [Melee Skill|Concept.MeleeSkill], [Melee Defense|Concept.MeleeDefense], [Ranged Skill|Concept.RangeSkill] and [Ranged Defense|Concept.RangeDefense].\n\nAs characters gain [experience|Concept.Experience] and [level up|Concept.Level] they can increase their attributes and unlock [perks|Concept.Perk].")),
		BaseAttribute = ::MSU.Class.BasicTooltip("Base Attribute", ::Reforged.Mod.Tooltips.parseString("A character\'s [attributes|Concept.CharacterAttribute] can be modified by various means e.g. perks, traits, status effects, equipment etc. The Base value of the attribute is the one that is before any such modifications. See also: [Current Attribute|Concept.CurrentAttribute].")),
		CurrentAttribute = ::MSU.Class.BasicTooltip("Current Attribute", ::Reforged.Mod.Tooltips.parseString("A character\'s [attributes|Concept.CharacterAttribute] can be modified by various means e.g. perks, traits, status effects, equipment etc. The Current value of the attribute is the one that is after any such modifications. See also: [Base Attribute|Concept.BaseAttribute].")),
		Surrounding = ::MSU.Class.BasicTooltip("Surrounding", ::Reforged.Mod.Tooltips.parseString("When a character is in the zone of control of multiple hostile characters, he is considered surrounded. Characters attacking a surrounded target in melee gain additional chance to hit. Several perks such as [$ $|Perk+perk_underdog], [$ $|Perk+perk_backstabber] and [$ $|Perk+perk_rf_long_reach] interact with the surrounding mechanic, reducing or increasing its effectiveness.")),
		FatigueRecovery = ::MSU.Class.BasicTooltip("Fatigue Recovery", ::Reforged.Mod.Tooltips.parseString("At the start of every turn the [Fatigue|Concept.Fatigue] of a character is reduced by a certain amount. This is known as Fatigue Recovery.\n\nBy default the Fatigue Recovery of player characters is 15, whereas enemies, depending on the enemy type, may have a much higher Fatigue Recovery.\n\nFatigue Recovery may be affected by [perks|Concept.Perk], [traits|Concept.Trait], [status effects|Concept.StatusEffect] and [injuries|Concept.Injury].")),
		AOE = ::MSU.Class.BasicTooltip("Area of Effect", ::Reforged.Mod.Tooltips.parseString("Area of Effect (AOE) skills target multiple tiles with their effects instead of only a single tile.")),
		Fatality = ::MSU.Class.BasicTooltip("Fatality", ::Reforged.Mod.Tooltips.parseString("Fatalities are special forms of death which depict a certain gruesomeness beyond the ordinary. Fatalities include:\n- Decapitation - removing the target\'s head.\n- Disembowelment - opening up the target\'s belly to spill the guts.\n- Smashing - smashing the target\'s head into bits.")),
		Turn = ::MSU.Class.BasicTooltip("Turn", ::Reforged.Mod.Tooltips.parseString("Combat in battle brothers is turn-based. Each combat consists of a series of [rounds|Concept.Round]. During a round, characters act in turns. A character\'s position in the turn order is determined by the character\'s [Initiative|Concept.Initiative] relative to other characters.\n\n[Effects|Concept.StatusEffect] that last a certain number of turns last until the character has started or ended their turn that many times, depending on whether the [effect|Concept.StatusEffect] expires at the start or end of the turn respectively.")),
		Round = ::MSU.Class.BasicTooltip("Round", ::Reforged.Mod.Tooltips.parseString("Combat in battle brothers is turn-based. Each combat consists of a series of rounds. During a round, characters act in [turns|Concept.Turn]. A round ends when all characters have ended their [turns|Concept.Turn].")),
		ZoneOfControl = ::MSU.Class.BasicTooltip("Zone of Control", ::Reforged.Mod.Tooltips.parseString("Most melee characters exert Zone of Control on their surrounding tiles. Trying to move out of enemy Zone of Control will trigger one free attack from each controlling enemy until the first attack hit or every attack missed. A hit will cancel the movement.")),
		BagSlots = ::MSU.Class.BasicTooltip("Bag Slots", ::Reforged.Mod.Tooltips.parseString("Bag slots can be used to store additional weapons or utility items for use during combat. Every character has " + ::new("scripts/items/item_container").getUnlockedBagSlots() + " bag slots by default and can have a maximum of " + ::Const.ItemSlotSpaces[::Const.ItemSlot.Bag] + ".")),
		HybridWeapon = ::MSU.Class.BasicTooltip("Hybrid Weapon", ::Reforged.Mod.Tooltips.parseString("Hybrid Weapons are weapons with two or more weapon types. Non-Hybrid Weapons have only one weapon type.")),
		Trait = ::MSU.Class.BasicTooltip("Trait", ::Reforged.Mod.Tooltips.parseString("Characters can have several traits that are semi-permanent and represent aspects of their personality. Traits are different from [perks|Concept.Perk] and cannot be learned through [experience|Concept.Experience] or [level-ups|Concept.Level]. Traits can give various bonuses or maluses for example: [$ $|Skill+huge_trait] and [$ $|Skill+tiny_trait]."))
	});

	::Reforged.Mod.Tooltips.setTooltips(::Reforged.NestedTooltips.Tooltips);
});
