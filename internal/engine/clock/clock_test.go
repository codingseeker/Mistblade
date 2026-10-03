package clock

import (
	"encoding/json"
	"testing"
)

func TestAdvanceMovesForward(t *testing.T) {
	c := New()
	c.Advance(5)
	if c.Ticks != 5 {
		t.Fatalf("ticks = %d, want 5", c.Ticks)
	}
	c.Advance(0)
	if c.Ticks != 5 {
		t.Fatalf("zero advance changed ticks to %d", c.Ticks)
	}
}

func TestPausedBlocksAdvanceNotStep(t *testing.T) {
	c := New()
	c.Advance(3)
	c.Pause()
	c.Advance(10)
	if c.Ticks != 3 {
		t.Fatalf("paused advance moved to %d, want 3", c.Ticks)
	}
	c.Step()
	if c.Ticks != 4 {
		t.Fatalf("paused step tick = %d, want 4", c.Ticks)
	}
	c.Resume()
	c.Advance(2)
	if c.Ticks != 6 {
		t.Fatalf("resumed advance tick = %d, want 6", c.Ticks)
	}
}

func TestJSONRoundtripPreservesState(t *testing.T) {
	c := New()
	c.Advance(42)
	c.Pause()
	data, err := json.Marshal(c)
	if err != nil {
		t.Fatal(err)
	}
	var restored Clock
	if err := json.Unmarshal(data, &restored); err != nil {
		t.Fatal(err)
	}
	if restored.Ticks != 42 || !restored.Paused {
		t.Fatalf("restored = %+v, want ticks 42 paused", restored)
	}
}
