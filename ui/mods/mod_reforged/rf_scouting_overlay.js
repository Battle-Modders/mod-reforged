"use strict";

// World-map scouting progress bar overlay of Reforged.
// Data and screen positions come from Squirrel (::Reforged.ScoutingOverlay.onFrame).
// Positions are in CSS px relative to the screen center; the anchor is the bar's bottom center.
var RF_ScoutingOverlay = function()
{
	this.mContainer = null;
	this.mBars = {};	// location id -> bar element
};

RF_ScoutingOverlay.prototype.create = function( _parentDiv )
{
	this.mContainer = $('<div class="rf-scouting-overlay"/>');
	// Prepend so all world screen HUD elements (topbar, active contract panel, dialogs) draw above it
	_parentDiv.prepend(this.mContainer);
};

RF_ScoutingOverlay.prototype.destroy = function()
{
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

RF_ScoutingOverlay.Icon = 'ui/icons/vision.png';

RF_ScoutingOverlay.prototype.createBar = function( _id )
{
	var bar = $('<div class="rf-scouting-bar"/>');
	var icon = $('<img class="rf-scouting-icon"/>').attr('src', Path.GFX + RF_ScoutingOverlay.Icon);
	var track = $('<div class="rf-scouting-bar-track"/>');
	var fill = $('<div class="rf-scouting-bar-fill"/>');
	track.append(fill);
	bar.append(icon);
	bar.append(track);
	this.mContainer.append(bar);
	this.mBars[_id] = bar;
	return bar;
};

RF_ScoutingOverlay.prototype.removeBar = function( _id )
{
	var bar = this.mBars[_id];
	if (bar === undefined)
		return;

	bar.remove();
	delete this.mBars[_id];
};

// Cache bar dimensions per font-size because CSS sizes are in em and only change when zoom-driven font-size changes
RF_ScoutingOverlay.measureBar = function( _bar )
{
	var size = _bar.data('rf-size');
	if (size !== undefined)
		return size;

	size = {
		width: _bar.outerWidth(),
		height: _bar.outerHeight()
	};
	_bar.data('rf-size', size);
	return size;
};

// _bars: array of { id, x, y, scale, stage, progress, camping, complete }
RF_ScoutingOverlay.prototype.setBars = function( _bars )
{
	if (this.mContainer === null)
		return;

	var keep = {};
	var items = [];
	var i, data, bar;

	// Three-pass layout (DOM writes -> layout reads -> position writes) avoids forced synchronous reflows per bar.
	// First pass: create/update DOM and scale before measuring
	for (i = 0; i < _bars.length; i++)
	{
		data = _bars[i];
		keep[data.id] = true;
		bar = this.mBars[data.id];
		if (bar === undefined)
			bar = this.createBar(data.id);

		bar.toggleClass('rf-scouting-stage-faction', data.stage === 'faction');
		bar.toggleClass('rf-scouting-stage-garrison', data.stage === 'garrison');
		bar.toggleClass('rf-scouting-camping', data.camping === true);
		bar.toggleClass('rf-scouting-idle', data.camping !== true);
		bar.toggleClass('rf-scouting-complete', data.complete === true);

		var pct = Math.max(0, Math.min(100, data.progress));
		bar.find('.rf-scouting-bar-fill').css('width', pct + '%');

		var fontSize = data.scale;
		if (bar.data('rf-font-size') !== fontSize)
		{
			bar.data('rf-font-size', fontSize);
			bar.css('font-size', fontSize + 'rem');
			bar.removeData('rf-size');
		}

		items.push({ bar: bar, data: data });
	}

	var self = this;
	Object.keys(this.mBars).forEach(function( _id )
	{
		if (!(_id in keep))
			self.removeBar(_id);
	});

	if (items.length === 0)
		return;

	// Second pass: read container center and bar sizes
	var centerX = this.mContainer.width() / 2;
	var centerY = this.mContainer.height() / 2;
	var layouts = [];
	for (i = 0; i < items.length; i++)
	{
		layouts.push({
			bar: items[i].bar,
			data: items[i].data,
			size: RF_ScoutingOverlay.measureBar(items[i].bar)
		});
	}

	// Third pass: write positions (anchor is bottom-center of the bar)
	for (i = 0; i < layouts.length; i++)
	{
		var layout = layouts[i];
		var left = centerX + layout.data.x - layout.size.width / 2;
		var top = centerY + layout.data.y - layout.size.height;
		layout.bar.css({ left: left + 'px', top: top + 'px' });
	}
};

RF_ScoutingOverlay.prototype.clear = function()
{
	var self = this;
	Object.keys(this.mBars).forEach(function( _id )
	{
		self.removeBar(_id);
	});
};
