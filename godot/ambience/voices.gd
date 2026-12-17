extends Resource
## Small bank rendered from the original flight sound equations, before
## packaging. No buffer synthesis or disk reads on the hot flight path.
# body, edge, grain, stereo spread, stagger, attack, release
const VOCALS=[
	[148.,485.,.43,.41,.074,.54,.43],
	[191.,815.,.73,.31,.037,.34,.31],
	[113.,339.,.67,.56,.121,.66,.62],
	[238.,973.,.24,.23,.021,.29,.24]
]
@export var jet:Array[AudioStreamWAV]=[]
@export var attack:Array[AudioStreamWAV]=[]
@export var release:Array[AudioStreamWAV]=[]
@export var drops:Array[AudioStreamWAV]=[]
@export var slip:Array[AudioStreamWAV]=[]
@export var air:AudioStreamWAV
@export var motor:AudioStreamWAV
@export var turbine:AudioStreamWAV
@export var sonic:AudioStreamWAV
