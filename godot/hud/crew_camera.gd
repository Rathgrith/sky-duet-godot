extends RefCounted

static func portrait(g,id:int,still:Texture2D)->Texture2D:
	var h=g.host
	if h.radio_face==2:return null
	if h.radio_face==1 or g.hide_hud:return still
	var a=h.audio
	var key:String=a.current if a.words else a.shout_key if a.shout_time>0. else ""
	if not a.lines.has(key):return still
	var row:Array=a.lines[key]
	var age:float=row[3]-(a.talk_time if a.words else a.shout_time)
	var lens=g.get_node_or_null("CrewLens")
	if not lens:
		lens=preload("res://airwaves/studio.gd").new()
		lens.name="CrewLens"
		g.add_child(lens)
	var ready:bool=lens.ready_for(key)
	lens.pose(h,{"key":key,"info":{"pilot":id}},age,true)
	return lens.view.get_texture() if ready else still
