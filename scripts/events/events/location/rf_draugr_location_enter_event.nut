this.rf_draugr_location_enter_event <- ::inherit("scripts/events/event", {
	m = {
		LocationID = null
	},
	function create()
	{
		this.m.ID = "event.location.rf_draugr_location_enter";
		this.m.Title = "As you approach...";
		this.m.Cooldown = 999999.0 * ::World.getTime().SecondsPerDay;
		this.m.IsSpecial = true;
		this.m.Screens.push({
			ID = "A",
			// Event text set during the `start` function
			Text = "[img]gfx/ui/events/rf_draugr_01.png[/img]",
			Image = "",
			List = [],
			Characters = [],
			Options = [
				{
					Text = "Prepare the attack.",
					function getResult( _event )
					{
						::World.Events.showCombatDialog(true, true, true);
						return 0;
					}
				},
				{
					Text = "Fall back for now.",
					function getResult( _event )
					{
						return 0;
					}
				}
			],
			function start( _event )
			{
				local variant = ::Math.rand(1, 2);
				switch (_event.m.LocationID)
				{
					case "location.rf_draugr_barrows":
						switch (variant)
						{
							case 1:
								// Text generated and edited by LordMidas using ChatGPT
								this.Text += "The land rises into low, rounded mounds of stone and earth, each marked by a crude standing slab. Your men grow quiet without being told.\n\nThen you hear a chant, slow and measured. At the center of the mounds stands a lone figure, unmoving. Barrow after barrow cracks open and pale shapes claw their way free, some in rags, others clad in ancient mail.\n\n%randombrother% draws his weapon.%SPEECH_ON%They bury them with their coin, don\'t they?%SPEECH_OFF%";
								break;

							case 2:
								// Text generated and edited by LordMidas using ChatGPT
								this.Text += "Your men slow their pace between the barrows, glancing from mound to mound.\n\nA low, droning voice comes from among the stones. A solitary figure stands watch over the graves, stiff and rimed with ice, repeating the same few words. The ground trembles, and hands break through the soil, followed by helms, mail, and dead eyes that fix upon the living.\n\nNo man feels the urge to shout or boast here.";
								break;
						}
						break;


					case "location.rf_draugr_crypt":
						switch (variant)
						{
							case 1:
								// Text generated and edited by LordMidas using ChatGPT
								this.Text += "The crypt\'s entrance is cut deep into the earth, its slabs etched with symbols worn nearly smooth. A chant comes from within, echoing through stone corridors. Moments later the ground around the crypt stirs, and the dead rise.\n\n%randombrother% keeps his eyes on the doorway.%SPEECH_ON%Nobody gets a crypt like this for dying in bed. There\'ll be good steel in there.%SPEECH_OFF%";
								break;

							case 2:
								// Text generated and edited by LordMidas using ChatGPT
								this.Text += "Carvings of warriors mark the entrance to the crypt, their names long since worn away. A chant echoes from the dark beyond the doorway.\n\nThe dead rise from the soil in front of it, clad in heavy armor. They do not wander. They hold their ground before the entrance.\n\nSomewhere behind those walls, you hear a heavier tread.";
								break;
						}
						break;


					case "location.rf_draugr_fane":
						switch (variant)
						{
							case 1:
								// Text generated and edited by LordMidas using ChatGPT
								this.Text += "The fane is carved into the mountain itself, its stone face worked into pillars and lintels. Wind howls through the entrance. A lone chanter stands at the threshold, and at his call the dead step out from the halls behind him. Their armor is decorated, their weapons wrought with care.\n\n%randombrother% speaks low.%SPEECH_ON%It\'s a hall of ancestors. Kings, champions, and all their kin in there with them.%SPEECH_OFF%";
								break;

							case 2:
								// Text generated and edited by LordMidas using ChatGPT
								this.Text += "Stone pillars flank the entrance to the fane, their carvings dulled by centuries of wind and ice. A chant echoes from deep within.\n\nWith every verse more of the dead take their places between the pillars, until they stand in ranks. Kings were buried here, with their families, their guards, and the relics of their rule.\n\nYou see more of them moving in the dark behind.";
								break;
						}
						break;
				}
			}
		});
	}

	function onUpdateScore()
	{
	}

	function onPrepare()
	{
		if (::World.State.getLastLocation() != null)
		{
			this.m.LocationID = ::World.State.getLastLocation().getTypeID();
		}
	}

	function onPrepareVariables( _vars )
	{
	}

	function onClear()
	{
		this.m.LocationID = null;
	}
});

