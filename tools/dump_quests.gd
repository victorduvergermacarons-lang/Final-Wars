extends SceneTree
## Prints every quest (giver, zone, prerequisites, objectives, rewards) and every
## zone's enemy spawns, for checking quest chains and levels by hand:
##   godot --headless --path . -s res://tools/dump_quests.gd
func _init() -> void:
	await process_frame
	var db = root.get_node("ContentDB")
	var npc_zone := {}
	for z in db.zones.values():
		for n in z.npcs:
			if n != null and n.npc != null:
				npc_zone[n.npc.id] = "%s@%s" % [z.id, n.tile]
	var ids: Array = db.quests.keys()
	ids.sort()
	for id in ids:
		var q: QuestDef = db.quests[id]
		print("QUEST\t%s\t%s\tlv%d\tgiver=%s(%s)\tturnin=%s(%s)\tpre=%s\tany=%s\texcl=%s\txp=%d\tgold=%d\titems=%s\telem=%s" % [id,
				QuestDef.Category.keys()[q.category], q.min_level, q.giver, npc_zone.get(q.giver, "?"), q.turn_in_npc(),
				npc_zone.get(q.turn_in_npc(), "?"), q.prerequisites, q.prerequisites_any, q.excludes, q.reward_xp,
				q.reward_gold, q.reward_item_ids, q.element_reward_ids.keys()])
		for o in q.objectives:
			print("  OBJ\t%s\tx%d\tenemy=%s\tnpc=%s(%s)\tzone=%s\titem=%s\t%s" % [QuestObjective.Kind.keys()[o.kind], o.count,
					o.enemy, o.npc, npc_zone.get(o.npc, "-") if o.npc != &"" else "-", o.zone,
					o.item.id if o.item != null else "", o.text])
	var zids: Array = db.zones.keys()
	zids.sort()
	for zid in zids:
		var z: ZoneDef = db.zones[zid]
		var counts := {}
		for s in z.enemy_spawns:
			if s == null or s.enemy == null:
				continue
			var k := "%s L%d%s%s" % [s.enemy.id, s.level if s.level > 0 else s.enemy.level,
					" quest=" + String(s.quest) if s.quest != &"" else "", " once" if s.once else ""]
			counts[k] = counts.get(k, 0) + 1
		print("ZONE\t%s\t%s\tregion=%d\tdungeon=%s\treq=%s\tspawns=%d\t%s" % [zid, z.display_name, z.region, z.dungeon,
				z.requires_quest, z.enemy_spawns.size(), counts])
		for e in z.edges:
			print("  EDGE\t%s -> %s" % [e.side if "side" in e else "?", e.to_zone])
		for x in z.exits:
			print("  EXIT\t%s -> %s" % [x.tile, x.to_zone])
	quit()
