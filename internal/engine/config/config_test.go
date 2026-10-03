package config

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLoadMissingReturnsDefaults(t *testing.T) {
	c, err := Load(filepath.Join(t.TempDir(), "nope.json"))
	if err != nil {
		t.Fatal(err)
	}
	d := Default()
	if c != d {
		t.Fatalf("got %+v, want defaults %+v", c, d)
	}
}

func TestLoadAppliesOverrides(t *testing.T) {
	p := filepath.Join(t.TempDir(), "config.json")
	if err := os.WriteFile(p, []byte(`{"window_title":"Test","ticks_per_second":120,"seed":7}`), 0o644); err != nil {
		t.Fatal(err)
	}
	c, err := Load(p)
	if err != nil {
		t.Fatal(err)
	}
	if c.WindowTitle != "Test" || c.TicksPerSecond != 120 || c.Seed != 7 {
		t.Fatalf("overrides not applied: %+v", c)
	}
	if c.WindowWidth != Default().WindowWidth {
		t.Fatalf("untouched field lost its default: %+v", c)
	}
}

func TestLoadInvalidJSONErrors(t *testing.T) {
	p := filepath.Join(t.TempDir(), "config.json")
	if err := os.WriteFile(p, []byte(`{not json`), 0o644); err != nil {
		t.Fatal(err)
	}
	if _, err := Load(p); err == nil {
		t.Fatalf("expected error for malformed config")
	}
}
