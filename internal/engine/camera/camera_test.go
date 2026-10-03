package camera

import (
	"math"
	"testing"
)

const eps = 1e-9

func TestWorldToScreenCentersCamera(t *testing.T) {
	c := New(100, 200, 1)
	v := Viewport{Width: 1280, Height: 720}
	sx, sy := c.WorldToScreen(100, 200, v)
	if sx != 640 || sy != 360 {
		t.Fatalf("camera position maps to (%v,%v), want (640,360)", sx, sy)
	}
}

func TestWorldToScreenUnlessCentered(t *testing.T) {
	c := New(0, 0, 1)
	v := Viewport{Width: 800, Height: 600}
	sx, sy := c.WorldToScreen(10, 5, v)
	if sx != 410 || sy != 305 {
		t.Fatalf("got (%v,%v), want (410,305)", sx, sy)
	}
}

func TestWorldToScreenAppliesPositionOffset(t *testing.T) {
	c := New(32, 48, 1)
	v := Viewport{Width: 800, Height: 600}
	sx, sy := c.WorldToScreen(32, 48, v)
	if sx != 400 || sy != 300 {
		t.Fatalf("camera base = (%v,%v), want (400,300)", sx, sy)
	}
	sx, sy = c.WorldToScreen(0, 0, v)
	if sx != 368 || sy != 252 {
		t.Fatalf("world origin = (%v,%v), want (368,252)", sx, sy)
	}
}

func TestWorldToScreenZoomMagnifies(t *testing.T) {
	c := New(0, 0, 2)
	v := Viewport{Width: 800, Height: 600}
	sx, sy := c.WorldToScreen(10, 10, v)
	if sx != 420 || sy != 320 {
		t.Fatalf("zoom 2: (%v,%v), want (420,320)", sx, sy)
	}
}

func TestWorldToScreenZoomReduces(t *testing.T) {
	c := New(0, 0, 0.5)
	v := Viewport{Width: 800, Height: 600}
	sx, sy := c.WorldToScreen(100, 100, v)
	if sx != 450 || sy != 350 {
		t.Fatalf("zoom 0.5: (%v,%v), want (450,350)", sx, sy)
	}
}

func TestZoomScalesDistance(t *testing.T) {
	v := Viewport{Width: 800, Height: 600}
	at1 := New(0, 0, 1)
	ax1, ay1 := at1.WorldToScreen(10, 0, v)
	bx1, by1 := at1.WorldToScreen(20, 0, v)
	d1 := math.Hypot(bx1-ax1, by1-ay1)

	at2 := New(0, 0, 4)
	ax2, ay2 := at2.WorldToScreen(10, 0, v)
	bx2, by2 := at2.WorldToScreen(20, 0, v)
	d2 := math.Hypot(bx2-ax2, by2-ay2)

	if math.Abs(d1*4-d2) > eps {
		t.Fatalf("zoom 4 should quadruple world distance: d1=%v d2=%v", d1, d2)
	}
}

func TestScreenToWorldCenterIsCameraPosition(t *testing.T) {
	c := New(100, 200, 1)
	v := Viewport{Width: 1280, Height: 720}
	wx, wy := c.ScreenToWorld(640, 360, v)
	if wx != 100 || wy != 200 {
		t.Fatalf("screen center -> (%v,%v), want (100,200)", wx, wy)
	}
}

func TestScreenToWorldZoomed(t *testing.T) {
	c := New(0, 0, 2)
	v := Viewport{Width: 800, Height: 600}
	wx, wy := c.ScreenToWorld(420, 310, v)
	if wx != 10 || wy != 5 {
		t.Fatalf("zoom 2: (%v,%v), want (10,5)", wx, wy)
	}
}

func TestRoundTripWorldScreenWorld(t *testing.T) {
	c := New(-50, 30, 2.5)
	v := Viewport{Width: 1024, Height: 768}
	points := [][2]float64{{0, 0}, {-50, 30}, {100, -100}, {3.7, -9.2}}
	for _, p := range points {
		sx, sy := c.WorldToScreen(p[0], p[1], v)
		wx, wy := c.ScreenToWorld(sx, sy, v)
		if math.Abs(wx-p[0]) > eps || math.Abs(wy-p[1]) > eps {
			t.Fatalf("round trip (%v,%v) -> (%v,%v)", p[0], p[1], wx, wy)
		}
	}
}

func TestScreenDimChangesShiftMappings(t *testing.T) {
	c := New(0, 0, 1)
	wide := Viewport{Width: 1280, Height: 720}
	small := Viewport{Width: 640, Height: 360}
	sx, sy := c.WorldToScreen(10, 10, wide)
	if sx != 650 || sy != 370 {
		t.Fatalf("wide viewport: (%v,%v), want (650,370)", sx, sy)
	}
	sx, sy = c.WorldToScreen(10, 10, small)
	if sx != 330 || sy != 190 {
		t.Fatalf("small viewport: (%v,%v), want (330,190)", sx, sy)
	}
}

func TestMoveShiftsView(t *testing.T) {
	c := New(0, 0, 1)
	c.Move(10, -20)
	if x, y := c.Position(); x != 10 || y != -20 {
		t.Fatalf("position after Move = (%v,%v)", x, y)
	}
	v := Viewport{Width: 800, Height: 600}
	sx, sy := c.WorldToScreen(10, -20, v)
	if sx != 400 || sy != 300 {
		t.Fatalf("moved camera base = (%v,%v), want (400,300)", sx, sy)
	}
}

func TestSetPositionAndGet(t *testing.T) {
	c := New(0, 0, 1)
	c.SetPosition(-7, 13)
	if x, y := c.Position(); x != -7 || y != 13 {
		t.Fatalf("SetPosition -> (%v,%v)", x, y)
	}
}

func TestSetZoom(t *testing.T) {
	c := New(0, 0, 1)
	c.SetZoom(3)
	if got := c.Zoom(); got != 3 {
		t.Fatalf("zoom = %v, want 3", got)
	}
}

func TestSetZoomIgnoresNonPositive(t *testing.T) {
	c := New(0, 0, 1)
	c.SetZoom(4)
	c.SetZoom(0)
	c.SetZoom(-2)
	if got := c.Zoom(); got != 4 {
		t.Fatalf("zoom changed to %v, want 4", got)
	}
}

func TestNewClampsNonPositiveZoom(t *testing.T) {
	if c := New(0, 0, 0); c.Zoom() != 1 {
		t.Fatalf("New zoom 0 -> %v, want 1", c.Zoom())
	}
	if c := New(0, 0, -1); c.Zoom() != 1 {
		t.Fatalf("New zoom -1 -> %v, want 1", c.Zoom())
	}
}

func TestScreenToWorldNegativeCoordinates(t *testing.T) {
	c := New(0, 0, 1)
	v := Viewport{Width: 800, Height: 600}
	wx, wy := c.ScreenToWorld(-10, -20, v)
	if wx != -410 || wy != -320 {
		t.Fatalf("negative screen -> (%v,%v), want (-410,-320)", wx, wy)
	}
}
