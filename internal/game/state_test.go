package game_test

import (
	"bytes"
	"reflect"
	"strings"
	"testing"

	"gem/internal/game"
)

const step = 1.0 / 60.0

func runTicks(g *game.Game, n int) {
	for i := 0; i < n; i++ {
		if err := g.Update(step, nil); err != nil {
			panic("update failed: " + err.Error())
		}
	}
}

func TestSaveLoadRoundTrip(t *testing.T) {
	g := game.New()
	runTicks(g, 50)

	data, err := g.Save()
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Contains(data, []byte(`"version":1`)) {
		t.Fatalf("saved data missing version envelope: %s", data)
	}

	g2 := game.New()
	if err := g2.Load(data); err != nil {
		t.Fatal(err)
	}

	a, err := g.Save()
	if err != nil {
		t.Fatal(err)
	}
	b, err := g2.Save()
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(a, b) {
		t.Fatal("state mismatch after round trip")
	}
	if g2.Ticks() != 50 {
		t.Fatalf("loaded ticks = %d, want 50", g2.Ticks())
	}
	if g2.Ticks() != g.Ticks() {
		t.Fatalf("loaded ticks=%d diverge from source=%d", g2.Ticks(), g.Ticks())
	}
}

func TestSnapshotRestoreProducesEquivalentSimulation(t *testing.T) {
	a := game.New()
	runTicks(a, 40)
	state := a.Snapshot()

	b := game.New()
	b.Restore(state)
	if !reflect.DeepEqual(b.Snapshot(), state) {
		t.Fatalf("restored state = %+v, want %+v", b.Snapshot(), state)
	}

	for i := 0; i < 25; i++ {
		a.Update(step, nil)
		b.Update(step, nil)
	}
	if !reflect.DeepEqual(a.Snapshot(), b.Snapshot()) {
		t.Fatalf("simulations diverged after restore:\n a=%+v\n b=%+v", a.Snapshot(), b.Snapshot())
	}
	if a.Ticks() != 65 || b.Ticks() != 65 {
		t.Fatalf("ticks after 25 more steps: a=%d b=%d, want 65", a.Ticks(), b.Ticks())
	}
}

func TestRestoreEarlierStateContinuesSimulation(t *testing.T) {
	g := game.New()
	runTicks(g, 30)
	earlier := g.Snapshot()
	runTicks(g, 20)
	if g.Ticks() != 50 {
		t.Fatalf("ticks = %d, want 50", g.Ticks())
	}

	g.Restore(earlier)
	if g.Ticks() != 30 {
		t.Fatalf("after restore ticks = %d, want 30", g.Ticks())
	}

	g.Update(step, nil)
	if g.Ticks() != 31 {
		t.Fatalf("after continuing from restored state ticks = %d, want 31", g.Ticks())
	}
}

func TestSaveIsDeterministic(t *testing.T) {
	a := game.New()
	b := game.New()
	runTicks(a, 15)
	runTicks(b, 15)

	da, err := a.Save()
	if err != nil {
		t.Fatal(err)
	}
	db, err := b.Save()
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(da, db) {
		t.Fatalf("save output not deterministic:\n%s\n%s", da, db)
	}
}

func TestStateExcludesRuntimeData(t *testing.T) {
	g := game.New()
	runTicks(g, 10)

	data, err := g.Save()
	if err != nil {
		t.Fatal(err)
	}
	for _, forbidden := range []string{"log", "logger"} {
		if strings.Contains(string(data), forbidden) {
			t.Fatalf("runtime field %q leaked into serialized state: %s", forbidden, data)
		}
	}
}

func TestLoadRejectsUnknownVersion(t *testing.T) {
	data := []byte(`{"version":999,"state":{"clock":{"ticks":3,"paused":false}}}`)
	g := game.New()
	if err := g.Load(data); err == nil {
		t.Fatal("expected version mismatch error")
	}
}
