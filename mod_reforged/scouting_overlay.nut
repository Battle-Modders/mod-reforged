// World-map scouting progress bar overlay: shows a thin progress bar above any scoutable location
// that the player is currently close enough to scout (RF_isPlayerNearby()).
// A single bar changes CSS stage class when transitioning from faction scouting to garrison scouting.
// Rendered in JS (ui/mods/mod_reforged/rf_scouting_overlay.js); driven per-frame from world_state.onUpdate().
::Reforged.ScoutingOverlay <- {
	Layout = {
		OffsetY = 65.0,			// world units above location pos when no banner is visible
		BannerExtraPx = 45.0,	// extra screen px above OffsetY when location_banner is visible (banner does not scale with zoom)
		MinScale = 0.65,
		MaxScale = 1.15,
		ReferenceUIScale = 1.7	// UI scale at which bar rem sizes were tuned; scale divides by current UIScale to stay consistent across UI scales
	},

	__State = null,

	function reset()
	{
		this.__State = {
			LastKey = null,
			HasBars = false
		};
	}

	function getCameraState()
	{
		local camera = ::World.getCamera();
		local pos = camera.getPos();
		return {
			X = pos.X,
			Y = pos.Y,
			Zoom = camera.Zoom,
			UIScale = ::Settings.getVideoMode().UIScale
		};
	}

	function getZoomScale( _camera )
	{
		return ::Math.maxf(this.Layout.MinScale, ::Math.minf(this.Layout.MaxScale, 1.0 / _camera.Zoom));
	}

	// Only show bars on the live world map when no modal screen/menu or loading screen is covering it
	function canShow()
	{
		if (::MSU.isNull(::World.State) || ::MSU.isNull(::World.EntityManager) || ::MSU.isNull(::World.Assets))
			return false;

		local screen = ::World.State.getWorldScreen();
		if (screen == null || !screen.isVisible() || screen.m.JSHandle == null)
			return false;

		if (::World.State.getMenuStack().hasBacksteps())
			return false;

		if (("LoadingScreen" in ::getroottable()) && ::LoadingScreen != null && ::LoadingScreen.isVisible())
			return false;

		return true;
	}

	function getNearbyScoutableLocations()
	{
		local ret = [];
		foreach (loc in ::World.EntityManager.getLocations())
		{
			if (!::MSU.isNull(loc) && !loc.isHiddenToPlayer() && loc.RF_isScoutable() && loc.RF_isPlayerNearby())
				ret.push(loc);
		}
		return ret;
	}

	function hasVisibleBanner( _location )
	{
		return _location.hasSprite("location_banner") && _location.getSprite("location_banner").Visible;
	}

	// Returns { id, x, y, scale, stage, progress, camping, complete }
	// x/y are in CSS px relative to screen center; anchor is the bottom-center of the bar.
	function getBarUIData( _location, _camera, _isCamping )
	{
		local l = this.Layout;
		local pos = _location.getPos();
		// Convert world units to CSS px (world Y points up, CSS Y points down)
		local f = 1.0 / (_camera.Zoom * _camera.UIScale);
		local x = (pos.X - _camera.X) * f;
		local y = (_camera.Y - pos.Y - l.OffsetY) * f;
		if (this.hasVisibleBanner(_location))
			y -= l.BannerExtraPx / _camera.UIScale;

		local isFactionRevealed = _location.RF_isScoutingFactionRevealed();
		local stage = isFactionRevealed ? "garrison" : "faction";
		local rawProgress = isFactionRevealed ? _location.RF_getScoutingScoreGarrison() : _location.RF_getScoutingScoreFaction();
		local progress = ::Reforged.Math.clamp(rawProgress, 0.0, 100.0);

		return {
			id = _location.getID(),
			x = x,
			y = y,
			scale = this.getZoomScale(_camera) * l.ReferenceUIScale / _camera.UIScale,
			stage = stage,
			progress = progress,
			camping = _isCamping,
			complete = isFactionRevealed && progress >= 100.0
		};
	}

	// Compact fingerprint of camera + visible bar states used to skip redundant JS asyncCall IPC on unchanged frames
	function buildStateKey( _bars, _camera )
	{
		local key = format("%.2f,%.2f,%.4f,%.3f", _camera.X, _camera.Y, _camera.Zoom, _camera.UIScale);
		foreach (b in _bars)
		{
			key += format("|%i:%s:%.1f:%i:%i", b.id, b.stage, b.progress, b.camping ? 1 : 0, b.complete ? 1 : 0);
		}
		return key;
	}

	function callJS( _function, _data )
	{
		if (::MSU.isNull(::World.State))
			return;

		local screen = ::World.State.getWorldScreen();
		if (screen != null && screen.m.JSHandle != null)
			screen.m.JSHandle.asyncCall(_function, _data);
	}

	function clear()
	{
		local s = this.__State;
		if (!s.HasBars && s.LastKey == null)
			return;

		s.LastKey = null;
		s.HasBars = false;
		this.callJS("RF_clearScoutingBars", null);
	}

	function onFrame()
	{
		if (!this.canShow())
		{
			this.clear();
			return;
		}

		local locations = this.getNearbyScoutableLocations();
		if (locations.len() == 0)
		{
			this.clear();
			return;
		}

		local camera = this.getCameraState();
		local isCamping = ::World.Assets.isCamping();
		local bars = [];
		foreach (loc in locations)
		{
			bars.push(this.getBarUIData(loc, camera, isCamping));
		}

		local key = this.buildStateKey(bars, camera);
		local s = this.__State;
		if (key == s.LastKey)
			return;

		s.LastKey = key;
		s.HasBars = true;
		this.callJS("RF_setScoutingBars", bars);
	}
};

::Reforged.ScoutingOverlay.reset();
