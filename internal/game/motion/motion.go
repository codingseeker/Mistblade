package motion

import "math"

type Dir struct {
	X int
	Y int
}

func Delta(speed, dt float64, d Dir) (float64, float64) {
	if d.X == 0 && d.Y == 0 {
		return 0, 0
	}
	m := math.Sqrt(float64(d.X*d.X + d.Y*d.Y))
	return float64(d.X) / m * speed * dt, float64(d.Y) / m * speed * dt
}
