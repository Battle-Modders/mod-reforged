"use strict";

Reforged.Hooks.WorldScreen_createDIV = WorldScreen.prototype.createDIV;
WorldScreen.prototype.createDIV = function( _parentDiv )
{
	Reforged.Hooks.WorldScreen_createDIV.call(this, _parentDiv);
	this.mRF_ScoutingOverlay = new RF_ScoutingOverlay();
	this.mRF_ScoutingOverlay.create(this.mContainer);
};

Reforged.Hooks.WorldScreen_destroyDIV = WorldScreen.prototype.destroyDIV;
WorldScreen.prototype.destroyDIV = function()
{
	if (this.mRF_ScoutingOverlay !== null && this.mRF_ScoutingOverlay !== undefined)
	{
		this.mRF_ScoutingOverlay.destroy();
		this.mRF_ScoutingOverlay = null;
	}
	Reforged.Hooks.WorldScreen_destroyDIV.call(this);
};

// Invoked from Squirrel (::Reforged.ScoutingOverlay) via JSHandle.asyncCall
WorldScreen.prototype.RF_setScoutingBars = function( _bars )
{
	if (this.mRF_ScoutingOverlay !== null && this.mRF_ScoutingOverlay !== undefined)
		this.mRF_ScoutingOverlay.setBars(_bars);
};

WorldScreen.prototype.RF_clearScoutingBars = function()
{
	if (this.mRF_ScoutingOverlay !== null && this.mRF_ScoutingOverlay !== undefined)
		this.mRF_ScoutingOverlay.clear();
};
