package asset

import (
	"image"
	"image/color"
	"os"
	"testing"
)

type countingLoader struct {
	inner Loader
	calls int
}

func (l *countingLoader) Load(a Asset) (image.Image, error) {
	l.calls++
	return l.inner.Load(a)
}

func TestPipelineAcquireCaches(t *testing.T) {
	dir := t.TempDir()
	writeSyntheticPNG(t, dir, "a.png", 2, 2, color.RGBA{R: 10, G: 20, B: 30, A: 255})
	root := os.DirFS(dir)
	reg := NewRegistry()
	_ = reg.Register(Asset{ID: "item_a", Kind: KindProp, Source: "a.png"})
	inner := NewFileLoader(root, nil)
	cl := &countingLoader{inner: inner}
	cache := NewCache(10, 0)
	p := NewPipeline(reg, cl, cache, nil)

	v1, err := p.Acquire("item_a")
	if err != nil {
		t.Fatal(err)
	}
	if v1 == nil {
		t.Fatal("expected non-nil image")
	}
	v2, err := p.Acquire("item_a")
	if err != nil {
		t.Fatal(err)
	}
	if v1 != v2 {
		t.Fatal("second acquire should return cached value")
	}
	if cl.calls != 1 {
		t.Fatalf("loader calls = %d, want 1", cl.calls)
	}
}

func TestPipelineAcquireUnknownID(t *testing.T) {
	p := NewPipeline(NewRegistry(), &countingLoader{}, NewCache(10, 0), nil)
	_, err := p.Acquire("does_not_exist")
	if err == nil {
		t.Fatal("expected error for unknown ID")
	}
}

func TestPipelineInvalidate(t *testing.T) {
	dir := t.TempDir()
	writeSyntheticPNG(t, dir, "b.png", 3, 3, color.RGBA{R: 1, G: 1, B: 1, A: 255})
	reg := NewRegistry()
	_ = reg.Register(Asset{ID: "b", Kind: KindBeast, Source: "b.png"})
	cl := &countingLoader{inner: NewFileLoader(os.DirFS(dir), nil)}
	cache := NewCache(10, 0)
	p := NewPipeline(reg, cl, cache, nil)

	_, _ = p.Acquire("b")
	p.Invalidate("b")
	if cache.Size() != 0 {
		t.Fatal("invalidate should remove entry from cache")
	}
	_, _ = p.Acquire("b")
	if cl.calls != 2 {
		t.Fatalf("loader calls = %d, want 2 after invalidate", cl.calls)
	}
}

func TestPipelineFlush(t *testing.T) {
	dir := t.TempDir()
	writeSyntheticPNG(t, dir, "c.png", 2, 2, color.RGBA{R: 0, G: 0, B: 0, A: 255})
	reg := NewRegistry()
	_ = reg.Register(Asset{ID: "c", Kind: KindNPC, Source: "c.png"})
	cl := &countingLoader{inner: NewFileLoader(os.DirFS(dir), nil)}
	cache := NewCache(10, 0)
	p := NewPipeline(reg, cl, cache, nil)

	_, _ = p.Acquire("c")
	_, _ = p.Acquire("c")
	p.Flush()
	if cache.Size() != 0 {
		t.Fatal("flush should empty cache")
	}
}

func TestPipelineStatsReflectCache(t *testing.T) {
	dir := t.TempDir()
	writeSyntheticPNG(t, dir, "d.png", 2, 2, color.RGBA{R: 0, G: 0, B: 0, A: 255})
	reg := NewRegistry()
	_ = reg.Register(Asset{ID: "d", Kind: KindEffect, Source: "d.png"})
	inner := NewFileLoader(os.DirFS(dir), nil)
	cl := &countingLoader{inner: inner}
	cache := NewCache(10, 0)
	p := NewPipeline(reg, cl, cache, nil)

	_, _ = p.Acquire("d")
	_, _ = p.Acquire("d")
	s := p.Stats()
	if s.Hits != 1 {
		t.Fatalf("hits = %d, want 1", s.Hits)
	}
	if s.Misses != 1 {
		t.Fatalf("misses = %d, want 1", s.Misses)
	}
	if s.Inserts != 1 {
		t.Fatalf("inserts = %d, want 1", s.Inserts)
	}
}

func TestPipelineRegistryExposed(t *testing.T) {
	reg := NewRegistry()
	p := NewPipeline(reg, &countingLoader{}, NewCache(10, 0), nil)
	_ = reg.Register(Asset{ID: "r", Kind: KindLayer, Source: "r.png"})
	if p.Registry().Count() != 1 {
		t.Fatal("Registry() should expose the inner registry")
	}
}
