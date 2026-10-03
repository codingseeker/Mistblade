package player

import (
	"encoding/json"
	"testing"

	"gem/internal/engine/eid"
	"gem/internal/game/cultivation"
)

func TestNewPlayer(t *testing.T) {
	p := New(eid.ID(7), "Cultivator")
	if p.ID != 7 {
		t.Fatalf("id = %d, want 7", p.ID)
	}
	if p.Name != "Cultivator" {
		t.Fatalf("name = %q", p.Name)
	}
	if !p.Alive {
		t.Fatal("new player should be alive")
	}
	if p.Cultivation().Rank != cultivation.MinRank {
		t.Fatalf("cultivation rank = %d, want %d", p.Cultivation().Rank, cultivation.MinRank)
	}
}

func TestPlayerAliveFlag(t *testing.T) {
	p := New(eid.ID(1), "Cultivator")
	p.Alive = false
	if p.Alive {
		t.Fatal("alive flag not updated")
	}
}

func TestPlayerCultivationAccessor(t *testing.T) {
	p := New(eid.ID(1), "Cultivator")
	c := p.Cultivation()
	c.Rank = 6
	if p.Cultivation().Rank != 6 {
		t.Fatal("cultivation accessor must return pointer to the same struct")
	}
	if _, ps := p.CultivationInfo(); ps.Strength != 0 {
		t.Fatal("cultivation info should reflect current state")
	}
}

func TestPlayerCultivationRoundTrip(t *testing.T) {
	p := New(eid.ID(42), "Master")
	p.Cultivation().Rank = 7
	if _, err := p.Cultivation().DevelopPath(cultivation.PathStrength, 120); err != nil {
		t.Fatal(err)
	}
	if _, err := p.Cultivation().DevelopPath(cultivation.PathWisdom, 80); err != nil {
		t.Fatal(err)
	}

	data, err := json.Marshal(p)
	if err != nil {
		t.Fatal(err)
	}
	var out Player
	if err := json.Unmarshal(data, &out); err != nil {
		t.Fatal(err)
	}
	if out.ID != 42 || out.Name != "Master" {
		t.Fatalf("player fields lost: %+v", out)
	}
	if out.Cultivation().Rank != 7 {
		t.Fatalf("cultivation rank lost: %d", out.Cultivation().Rank)
	}
	if out.Cultivation().Paths.Strength != 120 || out.Cultivation().Paths.Wisdom != 80 {
		t.Fatalf("path development lost: %+v", out.Cultivation().Paths)
	}
}

func TestCopyCultivationIsIndependent(t *testing.T) {
	p := New(eid.ID(1), "Cultivator")
	if _, err := p.Cultivation().DevelopPath(cultivation.PathDefence, 50); err != nil {
		t.Fatal(err)
	}
	snap := p.CopyCultivation()
	p.Cultivation().Rank = 9
	if snap.Rank != cultivation.MinRank {
		t.Fatal("CopyCultivation snapshot was mutated")
	}
	if p.Cultivation().Rank != 9 {
		t.Fatal("CopyCultivation failed to isolate mutation")
	}
}
