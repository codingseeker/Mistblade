package asset

import (
	"errors"
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"testing"
)

func writeSyntheticPNG(t *testing.T, dir, name string, w, h int, c color.RGBA) {
	t.Helper()
	img := image.NewRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			img.SetRGBA(x, y, c)
		}
	}
	f, err := os.Create(filepath.Join(dir, name))
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	if err := png.Encode(f, img); err != nil {
		t.Fatal(err)
	}
}

func TestFileLoaderLoadsValidPNG(t *testing.T) {
	dir := t.TempDir()
	writeSyntheticPNG(t, dir, "red.png", 6, 4, color.RGBA{R: 200, G: 0, B: 0, A: 255})
	root := os.DirFS(dir)
	loader := NewFileLoader(root, nil)
	a := Asset{ID: "red", Kind: KindTerrain, Source: "red.png"}
	img, err := loader.Load(a)
	if err != nil {
		t.Fatal(err)
	}
	b := img.Bounds()
	if b.Dx() != 6 || b.Dy() != 4 {
		t.Fatalf("size = %dx%d, want 6x4", b.Dx(), b.Dy())
	}
	r, g, b2, a2 := img.At(0, 0).RGBA()
	if r>>8 != 200 || g != 0 || b2 != 0 || a2>>8 != 255 {
		t.Fatalf("pixel = (%d,%d,%d,%d), want (200,0,0,255)", r>>8, g>>8, b2>>8, a2>>8)
	}
}

func TestFileLoaderMissingFile(t *testing.T) {
	dir := t.TempDir()
	loader := NewFileLoader(os.DirFS(dir), nil)
	a := Asset{ID: "gone", Kind: KindLayer, Source: "missing.png"}
	_, err := loader.Load(a)
	if err == nil {
		t.Fatal("expected error for missing file")
	}
	if !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("err = %v, want ErrNotExist", err)
	}
}

func TestFileLoaderInvalidAsset(t *testing.T) {
	loader := NewFileLoader(os.DirFS(t.TempDir()), nil)
	a := Asset{}
	_, err := loader.Load(a)
	if err == nil {
		t.Fatal("expected error for invalid asset")
	}
}

func TestFileLoaderDecodeError(t *testing.T) {
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "bad.png"), []byte("not-an-image"), 0644); err != nil {
		t.Fatal(err)
	}
	loader := NewFileLoader(os.DirFS(dir), nil)
	a := Asset{ID: "bad", Kind: KindTerrain, Source: "bad.png"}
	_, err := loader.Load(a)
	if err == nil {
		t.Fatal("expected error for corrupt file")
	}
}
