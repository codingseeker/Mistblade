package eid

import (
	"encoding/json"
	"testing"
)

func TestGenerateIncrements(t *testing.T) {
	g := NewGenerator()
	if id := g.Generate(); id != 1 {
		t.Fatalf("first id = %d, want 1", id)
	}
	if id := g.Generate(); id != 2 {
		t.Fatalf("second id = %d, want 2", id)
	}
	if g.NextID != 3 {
		t.Fatalf("NextID = %d, want 3", g.NextID)
	}
}

func TestNoReuseAfterFreshRestart(t *testing.T) {
	g := NewGenerator()
	first := g.Generate()
	second := NewGenerator().Generate()
	if first != 1 || second != 1 {
		t.Fatalf("fresh generators must start at 1, got %d and %d", first, second)
	}
}

func TestJSONRoundtripPreservesCounter(t *testing.T) {
	g := NewGenerator()
	g.Generate()
	g.Generate()
	data, err := json.Marshal(g)
	if err != nil {
		t.Fatal(err)
	}
	var restored Generator
	if err := json.Unmarshal(data, &restored); err != nil {
		t.Fatal(err)
	}
	seen := map[ID]bool{1: true, 2: true}
	for i := 0; i < 1000; i++ {
		id := restored.Generate()
		if seen[id] {
			t.Fatalf("id %d reused after restore", id)
		}
		seen[id] = true
	}
}
