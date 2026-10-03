package render

import (
	"image"
	"image/color"
	"testing"
)

func TestNewFramebufferStartsTransparent(t *testing.T) {
	f := NewFramebuffer(4, 3)
	for x := 0; x < f.Width(); x++ {
		for y := 0; y < f.Height(); y++ {
			if got := f.PixelAt(x, y); got != (Color{}) {
				t.Fatalf("(%d,%d) = %v, want transparent", x, y, got)
			}
		}
	}
}

func TestFillPaintsEveryPixel(t *testing.T) {
	f := NewFramebuffer(8, 8)
	c := Color{R: 16, G: 24, B: 32, A: 255}
	f.Fill(c)
	for x := 0; x < f.Width(); x++ {
		for y := 0; y < f.Height(); y++ {
			if got := f.PixelAt(x, y); got != c {
				t.Fatalf("(%d,%d) = %v, want %v", x, y, got, c)
			}
		}
	}
}

func TestFillRectPaintsInsideOnly(t *testing.T) {
	f := NewFramebuffer(10, 10)
	f.Fill(Color{R: 1, G: 1, B: 1, A: 255})
	c := Color{R: 200, G: 0, B: 0, A: 255}
	f.FillRect(2, 3, 4, 2, c)
	for x := 2; x < 6; x++ {
		for y := 3; y < 5; y++ {
			if got := f.PixelAt(x, y); got != c {
				t.Fatalf("(%d,%d) = %v, want %v", x, y, got, c)
			}
		}
	}
	for _, p := range [][2]int{{1, 3}, {6, 3}, {2, 2}, {2, 5}, {0, 0}, {9, 9}} {
		if got := f.PixelAt(p[0], p[1]); got != (Color{R: 1, G: 1, B: 1, A: 255}) {
			t.Fatalf("(%d,%d) = %v, want background", p[0], p[1], got)
		}
	}
}

func TestFillRectRoundsFractionalBounds(t *testing.T) {
	f := NewFramebuffer(20, 20)
	f.Fill(Color{R: 1, G: 1, B: 1, A: 255})
	c := Color{R: 9, G: 9, B: 9, A: 255}
	f.FillRect(2.4, 3.6, 4.2, 2.1, c)
	for x := 2; x < 7; x++ {
		for y := 3; y < 6; y++ {
			if got := f.PixelAt(x, y); got != c {
				t.Fatalf("(%d,%d) = %v, want %v", x, y, got, c)
			}
		}
	}
}

func TestFillRectClampsToBounds(t *testing.T) {
	f := NewFramebuffer(10, 10)
	f.Fill(Color{R: 2, G: 2, B: 2, A: 255})
	c := Color{R: 7, G: 7, B: 7, A: 255}
	f.FillRect(-5, -5, 20, 20, c)
	for x := 0; x < 10; x++ {
		for y := 0; y < 10; y++ {
			if got := f.PixelAt(x, y); got != c {
				t.Fatalf("(%d,%d) = %v, want %v", x, y, got, c)
			}
		}
	}
}

func TestFillRectFullyOutOfBoundsIsHarmless(t *testing.T) {
	f := NewFramebuffer(10, 10)
	f.Fill(Color{R: 3, G: 3, B: 3, A: 255})
	f.FillRect(20, 20, 5, 5, Color{R: 1, G: 1, B: 1, A: 255})
	f.FillRect(-20, -20, 5, 5, Color{R: 1, G: 1, B: 1, A: 255})
	for x := 0; x < 10; x++ {
		for y := 0; y < 10; y++ {
			if got := f.PixelAt(x, y); got != (Color{R: 3, G: 3, B: 3, A: 255}) {
				t.Fatalf("(%d,%d) = %v, want background", x, y, got)
			}
		}
	}
}

func TestFillRectNegativeSizeIgnored(t *testing.T) {
	f := NewFramebuffer(8, 8)
	f.Fill(Color{R: 4, G: 4, B: 4, A: 255})
	f.FillRect(1, 1, -3, 3, Color{R: 5, G: 5, B: 5, A: 255})
	f.FillRect(1, 1, 3, 0, Color{R: 5, G: 5, B: 5, A: 255})
	for x := 0; x < 8; x++ {
		for y := 0; y < 8; y++ {
			if got := f.PixelAt(x, y); got != (Color{R: 4, G: 4, B: 4, A: 255}) {
				t.Fatalf("(%d,%d) = %v, want background", x, y, got)
			}
		}
	}
}

func TestStrokeRectPaintsBorderOnly(t *testing.T) {
	f := NewFramebuffer(12, 12)
	f.Fill(Color{R: 6, G: 6, B: 6, A: 255})
	c := Color{R: 10, G: 10, B: 10, A: 255}
	f.StrokeRect(2, 2, 6, 5, c)
	for x := 2; x < 8; x++ {
		if f.PixelAt(x, 2) != c {
			t.Fatalf("top edge (%d,2) not painted", x)
		}
		if f.PixelAt(x, 6) != c {
			t.Fatalf("bottom edge (%d,6) not painted", x)
		}
	}
	for y := 2; y < 7; y++ {
		if f.PixelAt(2, y) != c {
			t.Fatalf("left edge (2,%d) not painted", y)
		}
		if f.PixelAt(7, y) != c {
			t.Fatalf("right edge (7,%d) not painted", y)
		}
	}
	if f.PixelAt(4, 4) != (Color{R: 6, G: 6, B: 6, A: 255}) {
		t.Fatal("interior must stay unpainted")
	}
}

func TestPremultipliedAlphaStored(t *testing.T) {
	f := NewFramebuffer(2, 2)
	f.Fill(Color{R: 128, G: 255, B: 64, A: 128})
	got := f.PixelAt(0, 0)
	wantR := uint8(128 * 128 / 255)
	wantB := uint8(64 * 128 / 255)
	if got.R != wantR || got.B != wantB || got.G != 128 || got.A != 128 {
		t.Fatalf("pixel = %v, want R=%d G=128 B=%d A=128", got, wantR, wantB)
	}
}

func makeSolidImage(w, h int, c color.RGBA) *image.RGBA {
	img := image.NewRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			img.SetRGBA(x, y, c)
		}
	}
	return img
}

func TestDrawImagePaintsSource(t *testing.T) {
	f := NewFramebuffer(10, 10)
	src := makeSolidImage(4, 4, color.RGBA{R: 200, G: 0, B: 100, A: 255})
	f.DrawImage(2, 3, src, 0, 0, 4, 4)
	for dx := 0; dx < 10; dx++ {
		for dy := 0; dy < 10; dy++ {
			got := f.PixelAt(dx, dy)
			in := dx >= 2 && dx < 6 && dy >= 3 && dy < 7
			if in && got != (Color{R: 200, G: 0, B: 100, A: 255}) {
				t.Fatalf("inside (%d,%d) = %v, want source", dx, dy, got)
			}
			if !in && got != (Color{}) {
				t.Fatalf("outside (%d,%d) = %v, want transparent", dx, dy, got)
			}
		}
	}
}

func TestDrawImageSubRegion(t *testing.T) {
	f := NewFramebuffer(8, 8)
	src := image.NewRGBA(image.Rect(0, 0, 8, 8))
	for y := 0; y < 8; y++ {
		for x := 0; x < 8; x++ {
			src.SetRGBA(x, y, color.RGBA{R: 10, G: 0, B: 0, A: 255})
		}
	}
	src.SetRGBA(3, 2, color.RGBA{R: 0, G: 220, B: 0, A: 255})
	f.DrawImage(1, 1, src, 2, 1, 3, 2)
	got := f.PixelAt(1, 1)
	if got != (Color{R: 10, G: 0, B: 0, A: 255}) {
		t.Fatalf("pixel (1,1) = %v, want red", got)
	}
	got = f.PixelAt(2, 2)
	if got != (Color{R: 0, G: 220, B: 0, A: 255}) {
		t.Fatalf("pixel (2,2) = %v, want green", got)
	}
	got = f.PixelAt(0, 0)
	if got != (Color{}) {
		t.Fatalf("pixel (0,0) = %v, want transparent", got)
	}
}

func TestDrawImageAlphaBlend(t *testing.T) {
	f := NewFramebuffer(8, 8)
	f.Fill(Color{R: 0, G: 0, B: 255, A: 255})
	src := makeSolidImage(4, 4, color.RGBA{R: 128, G: 0, B: 0, A: 128})
	f.DrawImage(0, 0, src, 0, 0, 4, 4)
	got := f.PixelAt(0, 0)
	if got.R != 128 {
		t.Fatalf("red = %d, want 128", got.R)
	}
	if got.G != 0 {
		t.Fatalf("green = %d, want 0", got.G)
	}
	if got.B != 127 {
		t.Fatalf("blue = %d, want 127", got.B)
	}
	if got.A != 255 {
		t.Fatalf("alpha = %d, want 255", got.A)
	}
}

func TestDrawImageClipsNegativeDst(t *testing.T) {
	f := NewFramebuffer(8, 8)
	src := makeSolidImage(4, 4, color.RGBA{R: 180, G: 0, B: 0, A: 255})
	f.DrawImage(-2, -2, src, 0, 0, 4, 4)
	for x := 0; x < 2; x++ {
		for y := 0; y < 2; y++ {
			got := f.PixelAt(x, y)
			if got != (Color{R: 180, G: 0, B: 0, A: 255}) {
				t.Fatalf("clipped pixel (%d,%d) = %v, want source", x, y, got)
			}
		}
	}
	if f.PixelAt(2, 2) != (Color{}) {
		t.Fatal("src region beyond dst origin must stay transparent")
	}
}

func TestDrawImageOutOfBoundsHarmless(t *testing.T) {
	f := NewFramebuffer(8, 8)
	f.Fill(Color{R: 4, G: 4, B: 4, A: 255})
	src := makeSolidImage(4, 4, color.RGBA{R: 99, G: 0, B: 0, A: 255})
	f.DrawImage(80, 80, src, 0, 0, 4, 4)
	f.DrawImage(-40, -40, src, 0, 0, 4, 4)
	for x := 0; x < 8; x++ {
		for y := 0; y < 8; y++ {
			got := f.PixelAt(x, y)
			if got != (Color{R: 4, G: 4, B: 4, A: 255}) {
				t.Fatalf("(%d,%d) = %v, want background", x, y, got)
			}
		}
	}
}
