package motion

import (
	"math"
	"testing"
)

func TestDeltaNoInput(t *testing.T) {
	dx, dy := Delta(80, 1.0/60.0, Dir{})
	if dx != 0 || dy != 0 {
		t.Fatalf("delta = (%v,%v), want (0,0)", dx, dy)
	}
}

func TestDeltaStraightDistance(t *testing.T) {
	dx, dy := Delta(80, 1.0/60.0, Dir{X: 1})
	want := 80.0 / 60.0
	if math.Abs(dx-want) > 1e-12 || dy != 0 {
		t.Fatalf("delta = (%v,%v), want (%v,0)", dx, dy, want)
	}
}

func TestDeltaDiagonalNormalized(t *testing.T) {
	dx, dy := Delta(80, 1.0/60.0, Dir{X: 1, Y: -1})
	m := math.Hypot(dx, dy)
	if math.Abs(m-80.0/60.0) > 1e-12 {
		t.Fatalf("diagonal magnitude = %v, want %v", m, 80.0/60.0)
	}
	if math.Abs(dx-(-dy)) > 1e-12 {
		t.Fatalf("diagonal components not symmetric: (%v,%v)", dx, dy)
	}
}

func TestDeltaScalesWithDt(t *testing.T) {
	base := 80 * 1.0 / 60.0
	for _, dt := range []float64{1.0 / 30.0, 1.0 / 120.0, 0.01} {
		dx, _ := Delta(80, dt, Dir{X: 1})
		want := 80 * dt
		if math.Abs(dx-want) > 1e-9 {
			t.Fatalf("dt=%v: dx=%v, want %v", dt, dx, want)
		}
	}
	if math.Abs(base-80.0/60.0) > 1e-12 {
		t.Fatalf("baseline unexpected: %v", base)
	}
}
