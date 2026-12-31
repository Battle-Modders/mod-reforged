::Reforged.HooksMod.hook("scripts/ui/screens/world/modules/world_contract_screen/world_active_contract_panel_module", function(q) {
	q.m.SelectionClickedArray <- [];
	q.onActiveContractDetailsClicked <- { function onActiveContractDetailsClicked()
	{
		// A radius this large covers the whole map, whatever its size
		local entities = ::World.getAllEntitiesAtPos(::createVec(0, 0), 1.0e9);
		local markedEntites = entities.filter(function(_idx, _entity){
			return _entity.getSprite("selection").Visible && _entity.isDiscovered();
		})
		if (markedEntites.len() == 0)
			return;

		// Comparing the lengths is not enough to know if we clicked through them all,
		// because the clicked ones may have disappeared since.
		local clicked = this.m.SelectionClickedArray;
		local next = markedEntites.filter(@(_, _entity) clicked.find(_entity.getID()) == null);
		if (next.len() == 0)
		{
			clicked.clear();
			next = markedEntites;
		}

		clicked.push(next[0].getID());
		::World.getCamera().moveTo(::World.getEntityByID(next[0].getID()));
	}}.onActiveContractDetailsClicked;

	q.updateContract = @(__original) { function updateContract( _contract = null )
	{
		this.m.SelectionClickedArray.clear();
		return __original(_contract);
	}}.updateContract;

	q.clearContract = @(__original) { function clearContract()
	{
		this.m.SelectionClickedArray.clear();
		return __original();
	}}.clearContract;

	q.onContractCancelled = @(__original) { function onContractCancelled()
	{
		this.m.SelectionClickedArray.clear();
		return __original();
	}}.onContractCancelled;
})
