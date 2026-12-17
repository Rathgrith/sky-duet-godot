extends RefCounted
## Analytic damped response driven by the simulation clock.
var x:=0.
var v:=0.

func to(target:float,dt:float,reset:bool,decay:float,frequency:float) -> float:
	if reset:
		v=0.
		x=target
		return x
	var d:=x-target
	var c:=cos(frequency*dt)
	var s:=sin(frequency*dt)
	var u:=(v+decay*d)/frequency
	var e:=exp(-decay*dt)
	v=e*(v*c-(d*frequency+decay*u)*s)
	x=target+e*(d*c+u*s)
	return x
