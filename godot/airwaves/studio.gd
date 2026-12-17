extends Node
## A small, independent portrait viewport for radio and playback.
const ART=[preload("res://airwaves/reimu.res"),preload("res://airwaves/marisa.res")]
var view:SubViewport
var picture:TextureRect
var last:=""
var textures:={}

func ready_for(key):
	return last==key and view!=null

func hide_face():
	last=""

func pose(a,entry,t,playing):
	if not view:
		view=SubViewport.new()
		view.size=Vector2i(384,384)
		view.disable_3d=true
		view.transparent_bg=true
		add_child(view)
		picture=TextureRect.new()
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.size=Vector2(384.,384.)
		picture.pivot_offset=picture.size*.5
		view.add_child(picture)
	var id:int=entry.info.pilot
	if not textures.has(id):textures[id]=ImageTexture.create_from_image(ART[id])
	picture.texture=textures[id]
	var enter:=1.-smoothstep(.0,.62,t) if playing and a.hud_shake else .0
	picture.scale=Vector2.ONE*(1.035+.089*enter)
	picture.position=Vector2(9.*enter*(1. if id else -1.),0.)
	last=entry.key
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
