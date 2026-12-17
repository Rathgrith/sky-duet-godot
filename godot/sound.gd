extends Node
# One timebase for the offline waveform, portraits and caption archive.
# The second reel starts on an exact frame and waveform sample boundary.
const DISPATCH:=387.
const BANK=preload("res://assets/music/comms.ogg")
const SECOND_BANK=preload("res://solstice/voice.res")
func reel(at:float):
	return SECOND_BANK if at>=DISPATCH else BANK
func local_time(at:float)->float:
	return at-DISPATCH if at>=DISPATCH else at
const CALLS = {"suzaku":"SUZAKU","citadel":"CITADEL","osprey":"OSPREY","ibis":"IBIS","owl":"OWL","shrike":"SHRIKE","magpie":"MAGPIE","kestrel":"KESTREL","vesper":"VESPER","petrel":"PETREL","helios":"HELIOS","raiju":"RAIJU 01","aurora":"AURORA 01","corona":"CORONA 01","control":"AWACS  /  SKYLINE","night":"FALCON 02","falcon":"FALCON 01","reimu":"HAKUREI REIMU","marisa":"KIRISAME MARISA","wolf":"BLACK CROWN 01","crane":"TRANSPORT"}
const INTRO = {"home":13.77,"sky":11.68,"escort":11.96,"gate":11.41,"ridge":12.25,"ship":22.84,"core":11.28}
var host
var music
var track = ""
var score=preload("res://soundtrack/director.gd").new()
var radio
var beacon:AudioStreamPlayer
var lines = {}
const LEAD = ["clearOne","silence","quietDone","eyesR","eyesM","photo","sent","cropR","cropM","safeR","size","paintR","paintM","meal","eatR","eatM"]
const SECOND = ["clearTwo","testR","testM","answer","jokeR","jokeM","quietTry","cropR","cropM","deleteShot","cold","hurry","safeR","paintR","paintM","drift3b","curry","eatR","eatM","away"]
var spoken = []
var lost = []
var current = ""
var shout
var shout_time = 0.
var caption_time = 0.
var talk_time = 0.
# Samples from the Japanese reel, every 3 ms, with a 12 ms peak window.
var vowels=FileAccess.get_file_as_bytes("res://assets/music/vowels.bin")
var shout_key:=""
var levels=FileAccess.get_file_as_bytes("res://assets/music/signal.bin")

func mouth(character:int) -> Dictionary:
	if paused or host.volume<=0 or host.radio_level<=0: return {}
	var line=shout_key if shout_time>0. and shout_key else current
	if not line or lines[line][0]!=(("marisa" if character else "reimu")): return {}
	var left:float=shout_time if shout_time>0. else talk_time
	if left<=0.: return {}
	var sample:float=(lines[line][2]+lines[line][3]-left)*60.
	var i:=floori(sample)*6
	if i<0 or i+11>=vowels.size(): return {}
	var data:={}
	var frac:=sample-floorf(sample)
	for k in 6:
		data[["aa","ih","ou","ee","oh","power"][k]]=lerpf(vowels[i+k],vowels[i+k+6],frac)/255.
	return data

func signal_bin(index:int,secondary:=false) -> float:
	var key:String=shout_key if secondary else current
	var remaining:float=shout_time if secondary else talk_time
	if paused or not key or remaining<=0 or (host and (host.radio_level<=0 or host.volume<=0)): return 0.
	var line=lines[key]
	var t:float=line[3]-remaining-(11-index)*.012
	if t<.012: return 0.
	var sample:=roundi((line[2]+t)/.003)
	return levels[sample]/255. if sample>=0 and sample<levels.size() else 0.

var speaker = ""
var words = ""
var duration = 0.0
var sounds = {}
var pool = []
var pointer = 0
# Explosion tails can overlap the next transmission after a chain reaction.
# Keep nominal levels separate so the release restores them exactly.
var blast_levels:Dictionary[AudioStreamPlayer,float]={}
var blast_gain:=0.
var wind
var jet
var paused = false

func player(stream = null):
	var p = AudioStreamPlayer.new()
	add_child(p)
	p.stream = stream
	return p

func _ready():
	wing.prepare(self)
	beacon=player()
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://assets/music/comms.json"))
	lines.merge(JSON.parse_string(FileAccess.get_file_as_string("res://solstice/dispatch.json")))
	vowels.resize(roundi(DISPATCH*360.))
	vowels.append_array(FileAccess.get_file_as_bytes("res://solstice/speech.bin"))
	levels.resize(roundi(DISPATCH/.003))
	levels.append_array(FileAccess.get_file_as_bytes("res://solstice/meter.bin"))
	radio = player(BANK)
	radio.volume_db = 1.0
	shout=player(radio.stream)
	for k in "move ok lock danger jet wind missile gun explosion impact magic pulse switch beam radio".split(" "):
		var path = "res://assets/sounds/%s.wav"%k
		if ResourceLoader.exists(path):
			sounds[k] = load(path)
	for i in 18:
		pool.append(player())
	jet = looped("jet")
	wind = looped("wind")
	song("home")

func looped(k):
	var p = player(sounds.get(k))
	p.volume_db = -60.0
	if p.stream:
		p.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		p.stream.loop_end = int(p.stream.get_length()*p.stream.mix_rate)
		# The observer borrows the original loop; the flight mix starts on demand.
	return p

func open_sortie(mission:int,name_:String):
	score.stop()
	if score.start(self,mission):
		track=name_
		return
	track=""
	song(name_)

func song(name_):
	if score.suite>=0:
		if name_!="home":
			track=name_
			score.route(self,name_)
			return
		score.stop()
		track=""
	if name_ == track:
		return
	track = name_
	if music:
		music.stream_paused=false
		var fade = create_tween()
		fade.tween_property(music,"volume_db",-80.,.48)
		fade.tween_callback(music.queue_free)
	var stream = load("res://assets/music/%s.ogg"%track)
	stream.loop = true
	stream.loop_offset = INTRO[track]
	music = player(stream)
	music.volume_db = -40 if host and host.bgm else -80.
	music.play(0.25)

func play(k,db = -8.0,pitch = 1.0):
	if not sounds.has(k):
		return
	var p = pool[pointer]
	pointer = (pointer+1)%pool.size()
	p.stream = sounds[k]
	p.pitch_scale = pitch
	blast_levels.erase(p)
	if k=="explosion":
		blast_levels[p]=db
		p.volume_db=db+minf(blast_gain,_blast_target())
	else:
		p.volume_db=db
	p.play()

func _blast_target()->float:
	var speech:bool=(talk_time>0. or shout_time>0.) and host and host.radio_level>0.
	var stack:=minf(10.,10.*log(maxi(1,blast_levels.size()))/log(10.))
	return (-11. if speech else .0)-stack

func _mix_blasts(dt:float):
	if not blast_levels:return
	for p in blast_levels.keys():
		if not p.playing:blast_levels.erase(p)
	if not blast_levels:
		blast_gain=.0
		return
	var target:=_blast_target()
	# Catch the first syllable even when a blast started one tick earlier.
	blast_gain=minf(target,blast_gain+dt*49.)
	for p in blast_levels:p.volume_db=blast_levels[p]+blast_gain

func available(key):
	if not lines.has(key): return false
	var actor=lines[key][0]
	if 0 in lost and (actor=="falcon" or key in LEAD): return false
	if 1 in lost and (actor=="night" or key in SECOND): return false
	return true

func remove_wing(index):
	if index>1 or index<0 or index in lost: return
	lost.append(index)
	spoken=spoken.filter(func(k):return available(k))
	if current and lines[current][0]==["falcon","night"][index]:
		radio.stop()
		duration=0.
		words=""
		current=""

func airtime(key):
	return maxf(2.45,lines[key][3]+.24)

func voice(key):
	if not available(key) or shout_time>0: return
	var line=lines[key]
	if current and lines[current][0]==line[0]: return
	shout_key=key
	shout_time=line[3]
	shout.volume_db=radio.volume_db-(5. if talk_time>0. else 1.5)
	if shout.stream!=reel(line[2]):shout.stream=reel(line[2])
	shout.play(local_time(line[2]))
	if host and host.game and host.page=="play": host.waves.record(host,key)

func silence():
	beacon.stop()
	observer.stop()
	spoken.clear()
	current=""
	shout.stop()
	shout_time=0.
	shout_key=""
	speaker = ""
	words = ""
	radio.stop()
	talk_time=0.
	caption_time=0.
	duration = 0

func say(keys,clear = false):
	if clear:
		silence()
	for key in keys.split(" "):
		if available(key):
			spoken.push_back(key)

var wing=preload("res://air/wing_sound.gd").new()
var observer=preload("res://flyby/ear.gd").new()
var chant=preload("res://ambience/chant.gd").new()
var motor=preload("res://ambience/flight.gd").new()

func _exit_tree():
	chant.dispose()
	motor.dispose()
	wing.dispose()
	observer.dispose()

func flight(g,real:float):
	motor.update(self,g,real,g.airload if "airload" in g else null)
	chant.update(self,g,real)

func quiet():
	beacon.stop()
	chant.dispose()
	motor.dispose()
	wing.stop()
	observer.stop()
	jet.volume_db = -65
	wind.volume_db = -65

func hold(value):
	score.pause(self,value)
	if value:
		chant.stop()
		motor.stop()
	observer.pause(value)
	if value:wing.stop()
	beacon.stream_paused=value
	paused = value
	radio.stream_paused = value
	shout.stream_paused=value
	jet.stream_paused = value
	wind.stream_paused = value

func shutdown():
	score.stop()
	chant.dispose()
	motor.dispose()
	wing.dispose()
	observer.dispose()
	spoken.clear()
	for channel in get_children():
		if channel is AudioStreamPlayer:
			channel.stop()
			channel.stream = null
	sounds.clear()
	pool.clear()

func _process(delta):
	if host: radio.volume_db = maxf(-80,linear_to_db(host.radio_level/9.0))
	if paused:
		if score.suite<0:music.volume_db=move_toward(music.volume_db,-23. if host.bgm else -80.,delta*20)
		return
	duration -= delta
	shout_time-=delta
	talk_time-=delta
	caption_time-=delta
	if shout.playing and shout_time<.024: shout.stop()
	if shout_time<=0.:shout_key=""
	if radio.playing and talk_time<.024: radio.stop()
	if words and caption_time<=0.:
		play("radio",-22)
		words=""
		current=""
	if duration<=0 and spoken:_transmit(spoken.pop_front())
	_mix_blasts(delta)
	if score.suite>=0:score.advance(self,delta,not words.is_empty() or shout_time>0.)
	else:music.volume_db=move_toward(music.volume_db,(-16 if words else -9)+maxf(-65,linear_to_db(host.bgm/8.0)),delta*23) if host.bgm else -80.

func _transmit(key:String,brief:=false):
	current=key
	var line=lines[current]
	speaker=CALLS.get(line[0],"SKYLINE")
	words=line[1]
	talk_time=line[3]
	caption_time=maxf(1.38,talk_time+.17) if brief else airtime(current)
	duration=caption_time+.11
	play("radio",-17)
	if radio.stream!=reel(line[2]):radio.stream=reel(line[2])
	radio.play(local_time(line[2]))
	if host and host.game and host.page=="play": host.waves.record(host,current)

# Combat calls have no backlog. Tactical messages keep their place in line.
func intercept(key:String)->bool:
	if paused or spoken or talk_time>0. or shout_time>0. or not available(key):return false
	_transmit(key,true)
	return true
