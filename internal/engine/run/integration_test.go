package run

import (
	"testing"

	"gem/internal/engine/config"
	"gem/internal/engine/input"
)

func TestSimulationIndependentOfRenderRate(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 8
	const simTime = 1.0

	rates := []struct {
		name  string
		delta float64
	}{
		{"2fps", 1.0 / 2.0},
		{"4fps", 1.0 / 4.0},
		{"8fps", 1.0 / 8.0},
		{"16fps", 1.0 / 16.0},
		{"32fps", 1.0 / 32.0},
	}

	var baseline int
	for _, r := range rates {
		e := mustNew(cfg)
		f := &fakeGame{}
		e.game = f
		frames := int(simTime / r.delta)
		for i := 0; i < frames; i++ {
			if err := e.stepFrame(r.delta); err != nil {
				t.Fatalf("%s: %v", r.name, err)
			}
		}
		if baseline == 0 {
			baseline = f.ticks
		}
		if f.ticks != baseline {
			t.Fatalf("%s: ticks=%d, want %d (rate independence broken)", r.name, f.ticks, baseline)
		}
		if int(e.Clock.Ticks) != baseline {
			t.Fatalf("%s: clock=%d, want %d", r.name, e.Clock.Ticks, baseline)
		}
	}
	want := int(simTime * cfg.TicksPerSecond)
	if baseline != want {
		t.Fatalf("all rates gave %d ticks, want %d", baseline, want)
	}
}

func TestSimulationAdvancesOnlyViaFixedTimestep(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	deltas := []float64{
		1.0 / 40.0,
		1.0 / 200.0,
		1.0 / 90.0,
		0.001,
		1.0 / 1000.0,
		1.0 / 10.0,
	}
	for _, d := range deltas {
		if err := e.stepFrame(d); err != nil {
			t.Fatal(err)
		}
	}

	if f.ticks == 0 {
		t.Fatal("expected at least one tick")
	}
	for i, dt := range f.dts {
		if dt != e.fixedDT {
			t.Fatalf("tick %d received dt=%v, want fixedDT=%v", i, dt, e.fixedDT)
		}
	}
	if int(e.Clock.Ticks) != f.ticks {
		t.Fatalf("clock=%d gameTicks=%d: must stay in sync", e.Clock.Ticks, f.ticks)
	}
}

func TestPausePreventsSimulationUpdates(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	e.Clock.Pause()
	if err := e.stepFrame(1.0); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 0 || e.Clock.Ticks != 0 {
		t.Fatalf("paused: game=%d clock=%d, want 0", f.ticks, e.Clock.Ticks)
	}
	if e.accumulator != 0 {
		t.Fatalf("paused: accumulator=%v, want drained", e.accumulator)
	}

	e.Clock.Resume()
	if err := e.stepFrame(e.fixedDT); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 || e.Clock.Ticks != 1 {
		t.Fatalf("resumed: game=%d clock=%d, want 1", f.ticks, e.Clock.Ticks)
	}
}

func TestSingleStepAdvancesExactlyOneTick(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	e.RequestStep()
	e.accumulator = 5.0
	if err := e.advance(e.fixedDT * 10); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 || e.Clock.Ticks != 1 {
		t.Fatalf("single step: game=%d clock=%d, want 1", f.ticks, e.Clock.Ticks)
	}
	if e.accumulator != 0 {
		t.Fatalf("single step: accumulator=%v, want 0", e.accumulator)
	}
	if e.stepReq {
		t.Fatal("step request not consumed")
	}
}

func TestSingleStepWhilePaused(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	e.Clock.Pause()
	e.RequestStep()
	if err := e.advance(e.fixedDT * 10); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 || e.Clock.Ticks != 1 {
		t.Fatalf("step while paused: game=%d clock=%d, want 1", f.ticks, e.Clock.Ticks)
	}
	if e.stepReq {
		t.Fatal("step request not consumed")
	}
}

func TestInputReachesGameThroughAbstraction(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	e.Input.SetHeld(input.KeyW, true)
	e.Input.SetHeld(input.KeySpace, true)

	if err := e.runOneTick(); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 {
		t.Fatalf("expected 1 tick, got %d", f.ticks)
	}
	if f.lastInput == nil {
		t.Fatal("game received nil input")
	}
	if f.lastInput != e.Input {
		t.Fatal("game input is not the engine input state")
	}
	if !f.lastInput.IsHeld(input.KeyW) {
		t.Fatal("KeyW state did not reach the game")
	}
	if !f.lastInput.IsHeld(input.KeySpace) {
		t.Fatal("KeySpace state did not reach the game")
	}
}

func TestInputPersistsAcrossTicks(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	e.Input.SetHeld(input.KeyLeft, true)
	for i := 0; i < 3; i++ {
		if err := e.runOneTick(); err != nil {
			t.Fatal(err)
		}
	}
	if f.lastInput != e.Input {
		t.Fatal("input reference changed between ticks")
	}
	if !f.lastInput.IsHeld(input.KeyLeft) {
		t.Fatal("KeyLeft not held across ticks")
	}
}

func TestRequestStepIsIdempotent(t *testing.T) {
	e := mustNew(config.Default())
	e.RequestStep()
	e.RequestStep()
	f := &fakeGame{}
	e.game = f
	if err := e.advance(e.fixedDT); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 {
		t.Fatalf("multiple RequestStep should produce exactly 1 tick, got %d", f.ticks)
	}
}
