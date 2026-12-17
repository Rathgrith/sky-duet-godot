extends RefCounted
## Music library used only on the BGM settings row. The sortie player,
## its pending change and beat position stay intact during the audition.
const THEME=["テーマ・オブ・イースタンストーリー","春の湊に","神々が恋した幻想郷","凍り付いた永遠の都","ヴォヤージュ1969","旧地獄街道を行く"]
const TITLES=["标题与返航","云上截击","群山总攻","极夜渡航","日蚀追猎","自由试飞"]
const SUITES=["home","cloud","fault","frost","sun","gate"]
const BPM=[142,168,144,120,160,172]
const SCENES=[
	["标题"],
	["穿云信号","风的归航线","沉空巨影","黑冠追光","曙光在翼"],
	["震前静压","断层脉冲","逆震波","谷底红线","地平线重启"],
	["首航","灯塔之间","裂冰航迹","守住北辰","归港","冰下暗流","破冰急行"],
	["暮色追猎","一线鎏金","双影分飞","日冕决斗","长空余晖","逆光沙暴","逐日疾驰"],
	["自由试飞"]]
# Keep stable resource numbers. Audition sections in mission order,
# skipping repeated quotations and always ending on the victory coda.
const ORDER=[
	[0],[0,1,2,3,4],[0,1,2,3,4],
	[0,5,1,2,6,3,4],[0,5,1,6,2,3,4],[0]]
var album:=1
var part:=0
var audition:AudioStreamPlayer
var origin:AudioStreamPlayer
var was_paused:=false

func open(a):
	var d=a.audio.score
	album={0:1,1:2,3:3,4:4}.get(d.suite,5 if a.audio.track=="gate" else 1)
	part=maxi(0,d.part) if d.suite>=0 else 0

func path()->String:
	if album==0 or album==5:return "res://assets/music/"+SUITES[album]+".ogg"
	return "res://soundtrack/%s_%d.res"%[SUITES[album],part]

func _play(a):
	if not audition:
		origin=a.audio.music
		was_paused=origin.stream_paused
		origin.stream_paused=true
		audition=a.audio.player()
	audition.stream=load(path())
	audition.volume_db=-8.6+linear_to_db(a.bgm/8.) if a.bgm else -80.
	audition.play(.25 if album==0 or album==5 else .0)

func close():
	if is_instance_valid(audition):
		audition.stop()
		audition.queue_free()
	if is_instance_valid(origin):origin.stream_paused=was_paused
	audition=null
	origin=null

func toggle(a):
	if audition:close()
	else:_play(a)

func turn(a,dir:int):
	album=posmod(album+dir,THEME.size())
	part=0
	if audition:_play(a)

func section(a,dir:int):
	var sequence:Array=ORDER[album]
	part=sequence[posmod(sequence.find(part)+dir,sequence.size())]
	if audition:_play(a)

func tick(a):
	if not audition:return
	if a.page!="settings" or a.choice!=8 or not audition.playing:
		close()
		return
	audition.volume_db=-8.6+linear_to_db(a.bgm/8.) if a.bgm else -80.

func handle(a)->bool:
	var direction:=int(Input.is_action_just_pressed("yaw_right"))-int(Input.is_action_just_pressed("yaw_left"))
	if direction:
		turn(a,direction)
		return true
	if Input.is_action_just_pressed("select_enemy"):
		section(a,1)
		return true
	return false

func draw(ui,a):
	const X:=699.
	const W:=739.
	ui.box(X,232,W,494,Color("061227e8"))
	ui.box(X,232,3,494,ui.GOLD)
	ui.accent(X+40,287,"ORIGINAL THEME　/　ZUN",ui.GOLD)
	ui.txt(X+W-40,287,"%03d  BPM"%BPM[album],17,ui.MINT,true,2)
	ui.txt(X+40,362,THEME[album],32,ui.WHITE,true)
	ui.txt(X+40,406,TITLES[album]+"     /     "+SCENES[album][part],21,ui.MIST)
	var n:int=SCENES[album].size()
	var time_now:float=audition.get_playback_position() if audition else .0
	var duration:float=audition.stream.get_length() if audition else .0
	var bar:float=240./BPM[album]
	var beat:=fposmod(time_now,bar)/bar*4.
	for i in 4:
		var tone:Color=ui.GOLD if audition and int(beat)==i else Color("32475b")
		ui.box(X+43.+i*24.,452,17.,7.,tone)
	var p:=clampf(time_now/maxf(.01,duration),.0,1.)
	ui.box(X+161.,454.,405.,3.,Color("32475b"))
	ui.box(X+161.,454.,p*405.,3.,ui.MINT)
	var text:="%02d:%02d   /   %02d:%02d"%[int(time_now)/60,int(time_now)%60,int(duration)/60,int(duration)%60] if audition else "试听待命"
	ui.txt(X+W-40,462,text,15,ui.MINT,true,2)
	ui.button_(X+38,507,143,"LB  上一曲" if a.pad else "Q  上一曲",turn.bind(a,-1))
	ui.button_(X+194,507,143,"RB  下一曲" if a.pad else "E  下一曲",turn.bind(a,1))
	if n>1:ui.button_(X+350,507,161,("Y" if a.pad else "T")+"  乐段  %d/%d"%[ORDER[album].find(part)+1,n],section.bind(a,1))
	ui.button_(X+524,507,175,("A" if a.pad else "Enter")+("   停止" if audition else "   试听"),toggle.bind(a),audition!=null)
	ui.bar(Vector2(X+39,588),Vector2(X+W-39,588),Color("30435b"))
	ui.txt(X+40,638,"十字键左右调整配乐音量" if a.pad else "←  →   调整配乐音量",18,ui.WHITE,true)
	ui.txt(X+40,682,"离开此项即停止试听，原曲播放进度会保留。",17,ui.MIST)
