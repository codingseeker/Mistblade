package collision

type AABB struct {
	X, Y, W, H float64
}

func (a AABB) Overlaps(b AABB) bool {
	return a.X < b.X+b.W && a.X+a.W > b.X && a.Y < b.Y+b.H && a.Y+a.H > b.Y
}

func (a AABB) Contains(px, py float64) bool {
	return px >= a.X && px < a.X+a.W && py >= a.Y && py < a.Y+a.H
}
