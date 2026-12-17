extends RefCounted
## The contact's body is only a navigation anchor. Its visible surfaces
## live under the moving shrine, with their own animated local transforms.
static func subject(g,e)->Array:
	var pieces:Array[MeshInstance3D]=[]
	if not e or not e.alive or e.offline or g.mission!=0:return pieces
	var ship=g.bastion
	if not ship or ship.lost:return pieces
	var root:Node3D
	var wreck:MeshInstance3D
	if e.kind=="SEAL":
		var slot:int=e.socket
		if slot<0 or slot>=ship.seals.size() or ship.seals[slot]!=e:return pieces
		if not is_instance_valid(ship.hull):return pieces
		# Ward 2 belongs to the heart. Short sorties put the two extra
		# seals after it, but keep the same consecutive socket numbers.
		var ward:=slot+int(slot>=2)
		if ward>=ship.hull.wards.size():return pieces
		root=ship.hull.wards[ward]
	elif e.kind in ["AA","CIWS"]:
		var index:int=e.deck_id
		if index<0 or index>=ship.watch.size() or ship.watch[index]!=e:return pieces
		if not is_instance_valid(ship.deck) or index>=ship.deck.lamps.size():return pieces
		var lantern:Dictionary=ship.deck.lamps[index]
		root=lantern.mount
		wreck=lantern.wreck
	else:return pieces
	if not is_instance_valid(root) or not root.visible:return pieces
	# Direct children are the socket frame, dial and opal, or the lamp
	# base and pivoting head. Quads are field effects, not solid surfaces.
	# Keep the dial reference so the caller can mirror its live visibility.
	for node in root.get_children():
		if node is MeshInstance3D and node!=wreck and node.mesh and not node.mesh is QuadMesh:
			pieces.append(node)
	return pieces
