package asset

import (
	"encoding/json"
	"testing"
	"testing/fstest"
)

func TestReadManifestValid(t *testing.T) {
	data := []byte(`{"version":1,"assets":[{"id":"sky","kind":"layer","source":"sky.png"},{"id":"mountain","kind":"terrain","source":"mountain.png"}]}`)
	fsys := fstest.MapFS{
		"manifest.json": {Data: data},
	}
	m, err := ReadManifest(fsys, "manifest.json")
	if err != nil {
		t.Fatal(err)
	}
	if m.Version != 1 {
		t.Fatalf("version = %d, want 1", m.Version)
	}
	if len(m.Assets) != 2 {
		t.Fatalf("asset count = %d, want 2", len(m.Assets))
	}
	if m.Assets[0].ID != "sky" || m.Assets[1].ID != "mountain" {
		t.Fatalf("IDs = [%s %s], want [sky mountain]", m.Assets[0].ID, m.Assets[1].ID)
	}
}

func TestReadManifestMissingFile(t *testing.T) {
	fsys := fstest.MapFS{}
	_, err := ReadManifest(fsys, "nope.json")
	if err == nil {
		t.Fatal("expected error for missing manifest")
	}
}

func TestReadManifestInvalidJSON(t *testing.T) {
	fsys := fstest.MapFS{
		"bad.json": {Data: []byte(`not json`)},
	}
	_, err := ReadManifest(fsys, "bad.json")
	if err == nil {
		t.Fatal("expected error for invalid JSON")
	}
}

func TestManifestBuildRegistry(t *testing.T) {
	m := Manifest{
		Version: 1,
		Assets: []Asset{
			{ID: "a", Kind: KindTerrain, Source: "a.png"},
			{ID: "b", Kind: KindRegion, Source: "b.png"},
		},
	}
	r, err := m.BuildRegistry()
	if err != nil {
		t.Fatal(err)
	}
	if r.Count() != 2 {
		t.Fatalf("count = %d, want 2", r.Count())
	}
	if _, ok := r.Get("a"); !ok {
		t.Fatal("expected asset a")
	}
	if _, ok := r.Get("b"); !ok {
		t.Fatal("expected asset b")
	}
}

func TestManifestBuildRegistryDuplicateRejects(t *testing.T) {
	m := Manifest{
		Version: 1,
		Assets: []Asset{
			{ID: "dup", Kind: KindProp, Source: "x.png"},
			{ID: "dup", Kind: KindProp, Source: "y.png"},
		},
	}
	_, err := m.BuildRegistry()
	if err == nil {
		t.Fatal("expected error from duplicate IDs in manifest")
	}
}

func TestManifestEmptyAssets(t *testing.T) {
	m := Manifest{Version: 1}
	r, err := m.BuildRegistry()
	if err != nil {
		t.Fatal(err)
	}
	if r.Count() != 0 {
		t.Fatal("empty manifest should produce empty registry")
	}
}

func TestReadManifestRoundTrip(t *testing.T) {
	m := Manifest{
		Version: 2,
		Assets: []Asset{
			{ID: "round", Kind: KindCharacter, Source: "hero.png", AnchorX: 0.5, AnchorY: 0.5, Frames: 8, Tags: []string{"walk", "idle"}},
		},
	}
	data, err := json.Marshal(m)
	if err != nil {
		t.Fatal(err)
	}
	fsys := fstest.MapFS{"m.json": {Data: data}}
	got, err := ReadManifest(fsys, "m.json")
	if err != nil {
		t.Fatal(err)
	}
	if got.Version != 2 {
		t.Fatalf("version = %d, want 2", got.Version)
	}
	a := got.Assets[0]
	if a.ID != "round" || a.Kind != KindCharacter || a.Frames != 8 {
		t.Fatalf("asset = %+v, want full round-trip", a)
	}
	if len(a.Tags) != 2 || a.Tags[0] != "walk" || a.Tags[1] != "idle" {
		t.Fatalf("tags = %v, want [walk idle]", a.Tags)
	}
	if a.AnchorX != 0.5 || a.AnchorY != 0.5 {
		t.Fatalf("anchors = (%v,%v), want (0.5,0.5)", a.AnchorX, a.AnchorY)
	}
}
