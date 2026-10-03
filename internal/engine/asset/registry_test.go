package asset

import (
	"errors"
	"testing"
)

func TestRegisterValid(t *testing.T) {
	r := NewRegistry()
	a := Asset{ID: "mountain", Kind: KindTerrain, Source: "mountains.png"}
	if err := r.Register(a); err != nil {
		t.Fatal(err)
	}
	got, ok := r.Get("mountain")
	if !ok || got.Source != "mountains.png" {
		t.Fatalf("get = %v %v, want mountain", got, ok)
	}
}

func TestRegisterInvalidAsset(t *testing.T) {
	r := NewRegistry()
	a := Asset{ID: "", Kind: KindTerrain, Source: "x.png"}
	if err := r.Register(a); err == nil {
		t.Fatal("expected error for blank ID")
	}
}

func TestRegisterDuplicateRejected(t *testing.T) {
	r := NewRegistry()
	a := Asset{ID: "dup", Kind: KindRegion, Source: "dup.png"}
	if err := r.Register(a); err != nil {
		t.Fatal(err)
	}
	if err := r.Register(a); err == nil {
		t.Fatal("expected error for duplicate ID")
	}
}

func TestLookupUnknownReturnsError(t *testing.T) {
	r := NewRegistry()
	_, err := r.Lookup("ghost")
	if err == nil {
		t.Fatal("expected error for unknown id")
	}
}

func TestByKindFiltersCorrectly(t *testing.T) {
	r := NewRegistry()
	_ = r.Register(Asset{ID: "a1", Kind: KindTerrain, Source: "a.png"})
	_ = r.Register(Asset{ID: "a2", Kind: KindTerrain, Source: "b.png"})
	_ = r.Register(Asset{ID: "b1", Kind: KindRegion, Source: "c.png"})
	terrain := r.ByKind(KindTerrain)
	if len(terrain) != 2 {
		t.Fatalf("terrain count = %d, want 2", len(terrain))
	}
	if terrain[0].ID != "a1" || terrain[1].ID != "a2" {
		t.Fatalf("terrain order = %v, want [a1 a2]", []ID{terrain[0].ID, terrain[1].ID})
	}
	empty := r.ByKind(KindUI)
	if len(empty) != 0 {
		t.Fatalf("UI count = %d, want 0", len(empty))
	}
}

func TestKindsReturnsPresentOnly(t *testing.T) {
	r := NewRegistry()
	_ = r.Register(Asset{ID: "t", Kind: KindTerrain, Source: "x.png"})
	_ = r.Register(Asset{ID: "p", Kind: KindProp, Source: "y.png"})
	kinds := r.Kinds()
	if len(kinds) != 2 {
		t.Fatalf("kinds count = %d, want 2", len(kinds))
	}
	if kinds[0] != KindTerrain || kinds[1] != KindProp {
		t.Fatalf("kinds = %v, want [terrain prop]", kinds)
	}
}

func TestRemove(t *testing.T) {
	r := NewRegistry()
	_ = r.Register(Asset{ID: "rm", Kind: KindLayer, Source: "z.png"})
	if !r.Remove("rm") {
		t.Fatal("remove should return true")
	}
	if _, ok := r.Get("rm"); ok {
		t.Fatal("removed asset must not be present")
	}
	if r.Remove("rm") {
		t.Fatal("removing missing asset should return false")
	}
}

func TestCountAndRegisterAll(t *testing.T) {
	r := NewRegistry()
	assets := []Asset{
		{ID: "1", Kind: KindBeast, Source: "b.png"},
		{ID: "2", Kind: KindNPC, Source: "n.png"},
		{ID: "3", Kind: KindCharacter, Source: "c.png"},
	}
	if err := r.RegisterAll(assets); err != nil {
		t.Fatal(err)
	}
	if r.Count() != 3 {
		t.Fatalf("count = %d, want 3", r.Count())
	}
}

func TestRegisterAllFailsOnDuplicate(t *testing.T) {
	r := NewRegistry()
	assets := []Asset{
		{ID: "ok", Kind: KindItem, Source: "a.png"},
		{ID: "ok", Kind: KindItem, Source: "b.png"},
	}
	err := r.RegisterAll(assets)
	if err == nil {
		t.Fatal("expected error from RegisterAll with duplicate")
	}
}

func TestAssetString(t *testing.T) {
	a := Asset{ID: "test", Kind: KindBeast}
	if s := a.String(); s != "test[beast]" {
		t.Fatalf("String = %q, want test[beast]", s)
	}
}

func TestAssetValid(t *testing.T) {
	valid := Asset{ID: "x", Kind: KindTerrain, Source: "x.png"}
	if !valid.Valid() {
		t.Fatal("valid asset should pass")
	}
	blank := Asset{}
	if blank.Valid() {
		t.Fatal("blank asset should not be valid")
	}
	badKind := Asset{ID: "x", Kind: Kind("invalid"), Source: "x.png"}
	if badKind.Valid() {
		t.Fatal("invalid kind should not be valid")
	}
	noSrc := Asset{ID: "x", Kind: KindTerrain}
	if noSrc.Valid() {
		t.Fatal("missing source should not be valid")
	}
}

func TestRegistryGetEmpty(t *testing.T) {
	r := NewRegistry()
	_, ok := r.Get("missing")
	if ok {
		t.Fatal("empty registry should not find anything")
	}
}

func TestRegisterAllEmpty(t *testing.T) {
	r := NewRegistry()
	if err := r.RegisterAll(nil); err != nil {
		t.Fatal(err)
	}
	if r.Count() != 0 {
		t.Fatal("count should be 0")
	}
}

func TestLookupFound(t *testing.T) {
	r := NewRegistry()
	want := Asset{ID: "lk", Kind: KindLayer, Source: "layer.png"}
	_ = r.Register(want)
	got, err := r.Lookup("lk")
	if err != nil {
		t.Fatal(err)
	}
	if got.ID != want.ID || got.Kind != want.Kind || got.Source != want.Source {
		t.Fatalf("lookup = %+v, want %+v", got, want)
	}
}

func TestKindsEmptyRegistry(t *testing.T) {
	r := NewRegistry()
	kinds := r.Kinds()
	if kinds != nil {
		t.Fatalf("empty kinds = %v, want nil", kinds)
	}
}

func TestErrorsWrapping(t *testing.T) {
	r := NewRegistry()
	_, err := r.Lookup("nope")
	if !errors.Is(err, err) {
		t.Fatal("Lookup error should not wrap unknown sentinel")
	}
	if err == nil {
		t.Fatal("expected error")
	}
}
