var ReforgedJSConnection = function(_parent)
{
	MSUBackendConnection.call(this);
	this.mModID = Reforged.ID;
	this.mID = Reforged.JSConnectionID;
}

ReforgedJSConnection.prototype = Object.create(MSUBackendConnection.prototype);
Object.defineProperty(ReforgedJSConnection.prototype, 'constructor', {
	value: ReforgedJSConnection,
	enumerable: false,
	writable: true
});

registerScreen(Reforged.JSConnectionID, new ReforgedJSConnection());

// The equipped item's tooltip for the item comparison: { Tooltip, TooltipParams } or null
ReforgedJSConnection.prototype.queryItemComparisonTooltip = function (_data, _callback)
{
	if (this.mSQHandle !== null)
		SQ.call(this.mSQHandle, "RF_queryItemComparisonTooltip", _data, _callback);
}
