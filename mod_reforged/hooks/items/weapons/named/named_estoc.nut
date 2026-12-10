::Reforged.HooksMod.hook("scripts/items/weapons/named/named_estoc", function(q) {
	q.m.BaseItemScript = "scripts/items/weapons/estoc";

	q.onEquip = @() { function onEquip()
	{
		// Vanilla calls this.weapon.onEquip in this weapon so we fix it.
		this.named_weapon.onEquip();
	}}.onEquip;
});
