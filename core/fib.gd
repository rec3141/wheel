class_name Fib
## Fibonacci, the game's one escalation curve: retry costs, demons per kill,
## asura waves, the rebirth prior toward the lower realms, hungry-ghost
## pickups healing less. F(1)=1, F(2)=1, F(3)=2, F(4)=3, F(5)=5, F(6)=8...

static func n(k: int) -> int:
	var a := 0
	var b := 1
	for _i in range(maxi(0, k)):
		var t := a + b
		a = b
		b = t
	return a
