package run

import (
	"testing"

	"gem/internal/engine/config"
	"gem/internal/engine/input"
	"gem/internal/engine/render"
)

type fakeGame struct {
	ticks      int
	lastDT     float64
	dts        []float64
	shutdowns  int
	initCalls  int
	initErr    error
	drawCanvas render.Canvas
	lastInput  input.Reader
}

func (f *fakeGame) Init(e *Engine) error {
	f.initCalls++
	return f.initErr
}

func (f *fakeGame) Update(dt float64, st input.Reader) error {
	f.ticks++
	f.lastDT = dt
	f.dts = append(f.dts, dt)
	f.lastInput = st
	return nil
}

func (f *fakeGame) Draw(canvas render.Canvas) {
	f.drawCanvas = canvas
}

func (f *fakeGame) Shutdown() {
	f.shutdowns++
}

func TestNewCreatesEngine(t *testing.T) {
	e := mustNew(config.Default())
	if e.Clock == nil {
		t.Fatal("Clock is nil")
	}
	if e.Config.TicksPerSecond == 0 {
		t.Fatal("Config missing tick rate")
	}
}

func TestFixedDTMatchesConfig(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	want := 1.0 / 60.0
	if e.fixedDT != want {
		t.Fatalf("fixedDT = %f, want %f", e.fixedDT, want)
	}
}

func TestConsumeTicksPartialStep(t *testing.T) {
	e := mustNew(config.Default())
	e.accumulator = e.fixedDT - 0.001
	if n := e.consumeTicks(); n != 0 {
		t.Fatalf("ticks = %d, want 0", n)
	}
	if e.accumulator != e.fixedDT-0.001 {
		t.Fatalf("accumulator changed to %f", e.accumulator)
	}
}

func TestConsumeTicksExactStep(t *testing.T) {
	e := mustNew(config.Default())
	e.accumulator = e.fixedDT
	if n := e.consumeTicks(); n != 1 {
		t.Fatalf("ticks = %d, want 1", n)
	}
	if e.accumulator != 0 {
		t.Fatalf("accumulator = %f, want 0", e.accumulator)
	}
}

func TestConsumeTicksManySteps(t *testing.T) {
	e := mustNew(config.Default())
	e.accumulator = e.fixedDT * 5.5
	if n := e.consumeTicks(); n != 5 {
		t.Fatalf("ticks = %d, want 5", n)
	}
	wantAcc := e.fixedDT * 0.5
	if !almostEqual(e.accumulator, wantAcc) {
		t.Fatalf("accumulator = %f, want %f", e.accumulator, wantAcc)
	}
}

func TestStepFrameFiresOneTickPerStep(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	if err := e.stepFrame(e.fixedDT); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 || e.Clock.Ticks != 1 {
		t.Fatalf("ticks=%d clock=%d, want 1 and 1", f.ticks, e.Clock.Ticks)
	}
	if f.lastDT != e.fixedDT {
		t.Fatalf("game received dt=%f, want fixedDT=%f", f.lastDT, e.fixedDT)
	}
}

func TestStepFrameCatchesUpMultipleTicks(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	if err := e.stepFrame(e.fixedDT * 3.5); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 3 {
		t.Fatalf("ticks=%d, want 3", f.ticks)
	}
	wantAcc := e.fixedDT * 0.5
	if !almostEqual(e.accumulator, wantAcc) {
		t.Fatalf("accumulator=%f, want %f", e.accumulator, wantAcc)
	}
}

func TestStepFramePausedDoesNotTick(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f
	e.Clock.Pause()

	if err := e.stepFrame(e.fixedDT * 100); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 0 || e.Clock.Ticks != 0 {
		t.Fatalf("ticks=%d clock=%d, want 0 and 0", f.ticks, e.Clock.Ticks)
	}
	if e.accumulator != 0 {
		t.Fatalf("accumulator=%f, want drained 0", e.accumulator)
	}
}

func TestStepFrameResumeContinues(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	e.Clock.Pause()
	e.stepFrame(e.fixedDT)
	e.Clock.Resume()
	if err := e.stepFrame(e.fixedDT); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 || e.Clock.Ticks != 1 {
		t.Fatalf("ticks=%d clock=%d, want 1 and 1", f.ticks, e.Clock.Ticks)
	}
}

func TestRunOneTickAdvancesClock(t *testing.T) {
	cfg := config.Default()
	cfg.TicksPerSecond = 60
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f

	if err := e.runOneTick(); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 || e.Clock.Ticks != 1 {
		t.Fatalf("ticks=%d clock=%d, want 1 and 1", f.ticks, e.Clock.Ticks)
	}
}

func TestRunOneTickEvenWhenPaused(t *testing.T) {
	cfg := config.Default()
	e := mustNew(cfg)
	f := &fakeGame{}
	e.game = f
	e.Clock.Pause()

	if err := e.runOneTick(); err != nil {
		t.Fatal(err)
	}
	if f.ticks != 1 || e.Clock.Ticks != 1 {
		t.Fatalf("single step ticks=%d clock=%d, want 1 and 1", f.ticks, e.Clock.Ticks)
	}
}

func TestRequestStepFlagsOnce(t *testing.T) {
	e := mustNew(config.Default())
	e.RequestStep()
	if !e.stepReq {
		t.Fatal("RequestStep did not set flag")
	}
	e.RequestStep()
	if !e.stepReq {
		t.Fatal("RequestStep cleared flag prematurely")
	}
}

func almostEqual(a, b float64) bool {
	d := a - b
	if d < 0 {
		d = -d
	}
	return d < 1e-9
}

func mustNew(cfg config.Config) *Engine {
	e, err := New(cfg)
	if err != nil {
		panic(err)
	}
	return e
}

func TestNewRejectsNonPositiveTickRate(t *testing.T) {
	for _, tps := range []float64{0, -60} {
		cfg := config.Default()
		cfg.TicksPerSecond = tps
		if e, err := New(cfg); err == nil {
			t.Fatalf("New(tps=%v) = %v, want error", tps, e)
		}
	}
}
