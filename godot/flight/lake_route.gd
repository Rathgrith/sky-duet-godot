extends Node
## A crossing is between two positions of the currently controlled pilot.
## Travel in either direction is valid. Teleports do not sweep the map.
const CENTERS:=[Vector3(0,1960,-1220),Vector3(0,1960,-2630),Vector3(0,1960,-4100)]
const NAMES:=["初樱","花霞","天满"]
const HUD=preload("res://hud/lake.gd")
const CHIMES=[preload("res://flight/lake_bell0.res"),preload("res://flight/lake_bell1.res"),preload("res://flight/lake_bell2.res"),preload("res://flight/lake_bell3.res")]
var pending:Dictionary={}
var players:=[]
var sound
var last:Vector3
var lit:=0
var times:=[-INF,-INF,-INF]
var crossing:Dictionary={}
var count:=0
var bloom
var album
var history_mode:=false

func setup(g):
	last=g.pos
	sound=g.sound
	album=g.host.album
	bloom=preload("res://flight/lake_bloom.gd").new()
	add_child(bloom)
	for clip in CHIMES:
		var player:=AudioStreamPlayer.new()
		add_child(player)
		player.stream=clip
		player.max_polyphony=2
		players.append(player)

func _process(_dt):
	if not sound:return
	if album.mode=="trace":
		history_mode=true
		var hit:Dictionary={}
		if album.follow:
			for k in range(album.events.size()-1,-1,-1):
				var event=album.events[k]
				if event[0]>album.cursor:continue
				if album.cursor-event[0]>=bloom.LIFE:break
				if event.size()>3:
					hit=event[3]
					break
		bloom.expose(hit,album.cursor,get_parent().host.quality)
	elif history_mode:
		history_mode=false
		bloom.expose(crossing,get_parent().time,get_parent().host.quality)
	for p in players:
		if p.stream_paused!=sound.paused:p.stream_paused=sound.paused

func sweep(pos:Vector3,velocity:Vector3,at:float)->Dictionary:
	var start:=last
	last=pos
	var dz:=pos.z-start.z
	if dz==0. or start.distance_squared_to(pos)>=10000.:return {}
	for i in CENTERS.size():
		var u:float=(CENTERS[i].z-start.z)/dz
		if u<=.0 or u>1. or at-times[i]<2.:continue
		var p:=start.lerp(pos,u)
		var d:Vector3=p-CENTERS[i]
		if absf(d.x)>165. or d.y>110. or d.y<(-190. if i==2 else -220.):continue
		var previous:=lit
		lit|=1<<i
		times[i]=at
		count+=int(previous!=lit)
		crossing={"at":at,"index":i,"pos":p,"dir":velocity.normalized(),"speed":velocity.length(),
			"complete":previous!=lit and lit==7,"name":NAMES[i]}
		return crossing
	return {}

func advance(g,_dt):
	if g.down:return
	var hit:=sweep(g.pos,g.velocity,g.time)
	if hit:
		pending=hit
		players[hit.index].play()
		if hit.complete:players[3].play()
	bloom.expose(crossing,g.time,g.host.quality)

func paint(ui,g):HUD.show(ui,g)

func advice():
	if count==3:return "三座鸟居都亮了，折返还能再次敲响钟声。"
	var dark:=[]
	for i in 3:
		if not lit&(1<<i):dark.append(NAMES[i])
	return "穿过湖上鸟居，点亮「"+"」「".join(dark)+"」。"
