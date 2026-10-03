package collision

import "testing"

func TestAABBOverlap(t *testing.T) {
	a := AABB{X: 0, Y: 0, W: 4, H: 4}
	b := AABB{X: 3, Y: 3, W: 4, H: 4}
	if !a.Overlaps(b) {
		t.Fatal("overlapping boxes reported as separate")
	}
}

func TestAABBEdgeNoOverlap(t *testing.T) {
	a := AABB{X: 0, Y: 0, W: 4, H: 4}
	b := AABB{X: 4, Y: 0, W: 4, H: 4}
	if a.Overlaps(b) {
		t.Fatal("touching edges must not count as overlap")
	}
}

func TestAABBNoOverlap(t *testing.T) {
	a := AABB{X: 0, Y: 0, W: 2, H: 2}
	b := AABB{X: 5, Y: 5, W: 2, H: 2}
	if a.Overlaps(b) {
		t.Fatal("distant boxes must not overlap")
	}
}

func TestAABBContainment(t *testing.T) {
	a := AABB{X: 1, Y: 1, W: 3, H: 3}
	if !a.Contains(1.5, 1.5) {
		t.Fatal("point inside box not detected")
	}
	if a.Contains(0.5, 1.5) {
		t.Fatal("point left of box detected inside")
	}
	if a.Contains(4, 4) {
		t.Fatal("point at box max boundary detected inside")
	}
}
