package game_test

import (
	"bytes"
	"math"
	"reflect"
	"testing"

	"gem/internal/engine/input"
	"gem/internal/engine/render"
	"gem/internal/game"
	"gem/internal/game/cultivation"
	"gem/internal/game/motion"
	"gem/internal/game/world"
)

const (
	bgRGB       = 16
	worldRGB    = 96
	debugRGB    = 220
	originRGB   = 230
	entityRGB   = 80
	obstRGB     = 105
	interactRGB = 150
)

func colorRGB(c render.Color) int { return int(c.R) }

func TestNewGame(t *testing.T) {
	g := game.New()
	if g == nil {
		t.Fatal("New returned nil")
	}
	if g.Ticks() != 0 {
		t.Fatalf("new game should have 0 ticks, got %d", g.Ticks())
	}
	if g.Camera() == nil {
		t.Fatal("new game should have a camera")
	}
	if x, y := g.Camera().Position(); x != 0 || y != 0 {
		t.Fatalf("new camera position = (%v,%v), want (0,0)", x, y)
	}
}

func TestUpdateIncrementsTickCounter(t *testing.T) {
	g := game.New()
	dt := 1.0 / 60.0
	const want = 100
	for i := 0; i < want; i++ {
		if err := g.Update(dt, nil); err != nil {
			t.Fatalf("Update failed: %v", err)
		}
	}
	if got := g.Ticks(); got != want {
		t.Fatalf("ticks = %d, want %d", got, want)
	}
}

func TestGameStateIsIndependent(t *testing.T) {
	g1 := game.New()
	g2 := game.New()
	dt := 1.0 / 60.0
	for i := 0; i < 50; i++ {
		if err := g1.Update(dt, nil); err != nil {
			t.Fatal(err)
		}
	}
	for i := 0; i < 30; i++ {
		if err := g2.Update(dt, nil); err != nil {
			t.Fatal(err)
		}
	}
	if g1.Ticks() != 50 {
		t.Fatalf("g1 ticks = %d, want 50", g1.Ticks())
	}
	if g2.Ticks() != 30 {
		t.Fatalf("g2 ticks = %d, want 30", g2.Ticks())
	}
}

func TestDrawDoesNotMutateSimulationState(t *testing.T) {
	g := game.New()
	dt := 1.0 / 60.0
	for i := 0; i < 10; i++ {
		if err := g.Update(dt, nil); err != nil {
			t.Fatal(err)
		}
	}
	before := g.Snapshot()

	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)

	if after := g.Snapshot(); !reflect.DeepEqual(after, before) {
		t.Fatalf("Draw mutated simulation state: %+v -> %+v", before, after)
	}
	if got := g.Ticks(); got != 10 {
		t.Fatalf("Draw mutated tick counter, ticks=%d", got)
	}
	if c := colorRGB(canvas.PixelAt(5, 5)); c != bgRGB {
		t.Fatalf("background pixel R=%d, want %d", c, bgRGB)
	}
}

func TestDrawRendersBackground(t *testing.T) {
	g := game.New()
	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)
	for _, p := range [][2]int{{1, 1}, {1278, 718}, {640, 100}} {
		if got := colorRGB(canvas.PixelAt(p[0], p[1])); got != bgRGB {
			t.Fatalf("(%d,%d) R=%d, want background %d", p[0], p[1], got, bgRGB)
		}
	}
}

func TestDrawRendersWorldShape(t *testing.T) {
	g := game.New()
	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)
	centerX, centerY := 720, 420
	if got := colorRGB(canvas.PixelAt(centerX, centerY)); got != worldRGB {
		t.Fatalf("world shape center (%d,%d) R=%d, want %d", centerX, centerY, got, worldRGB)
	}
	if got := colorRGB(canvas.PixelAt(centerX-70, centerY)); got != bgRGB {
		t.Fatalf("point west of shape should be background, R=%d", got)
	}
}

func TestDrawRendersDebugOverlay(t *testing.T) {
	g := game.New()
	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)
	if got := colorRGB(canvas.PixelAt(630, 360)); got != debugRGB {
		t.Fatalf("debug crosshair R=%d, want %d", got, debugRGB)
	}
	if got := colorRGB(canvas.PixelAt(660, 399)); got != originRGB {
		t.Fatalf("world origin box R=%d, want %d", got, originRGB)
	}
}

func TestDrawRendersEntityFromWorldState(t *testing.T) {
	g := game.New()
	r := g.World().CreateRegion("A")
	if _, err := g.World().CreateEntity(r.ID, 10, 10); err != nil {
		t.Fatal(err)
	}
	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)
	if got := colorRGB(canvas.PixelAt(652, 372)); got != entityRGB {
		t.Fatalf("entity marker R=%d, want %d", got, entityRGB)
	}
	if got := colorRGB(canvas.PixelAt(640, 100)); got != bgRGB {
		t.Fatalf("empty area R=%d, want background %d", got, bgRGB)
	}
}

func TestDrawCamerasZoomScalesWorldShape(t *testing.T) {
	g := game.New()
	g.Camera().SetZoom(2.5)
	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)
	if got := colorRGB(canvas.PixelAt(800, 480)); got != worldRGB {
		t.Fatalf("zoomed shape center R=%d, want %d", got, worldRGB)
	}
	if got := colorRGB(canvas.PixelAt(790, 490)); got != worldRGB {
		t.Fatalf("zoomed shape extent R=%d, want %d (zoom must scale the shape)", got, worldRGB)
	}
}

func TestDrawCameraPositionShiftsWorldShape(t *testing.T) {
	g := game.New()
	g.Camera().SetPosition(64, 48)
	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)
	if got := colorRGB(canvas.PixelAt(635, 355)); got != worldRGB {
		t.Fatalf("camera look-at shape R=%d, want %d", got, worldRGB)
	}
	if got := colorRGB(canvas.PixelAt(560, 300)); got != originRGB {
		t.Fatalf("origin box border R=%d, want %d", got, originRGB)
	}
}

func TestShutdownDoesNotPanic(t *testing.T) {
	g := game.New()
	g.Shutdown()
}

func TestGameWorldSurvivesSaveLoad(t *testing.T) {
	g := game.New()
	r := g.World().CreateRegion("Jade Hollow")
	id, err := g.World().CreateEntity(r.ID, 7.5, -2.5)
	if err != nil {
		t.Fatal(err)
	}
	if err := g.World().ConnectRegions(r.ID, r.ID); err == nil {
		t.Fatal("expected self-connect error on persisted world")
	}

	data, err := g.Save()
	if err != nil {
		t.Fatal(err)
	}

	g2 := game.New()
	if err := g2.Load(data); err != nil {
		t.Fatal(err)
	}

	e, ok := g2.World().Entity(id)
	if !ok {
		t.Fatalf("entity %d lost after save/load", id)
	}
	if e.Spatial.X != 7.5 || e.Spatial.Y != -2.5 {
		t.Fatalf("entity position lost after save/load: %+v", e.Spatial)
	}
	r2, ok := g2.World().Region(r.ID)
	if !ok || r2.Name != "Jade Hollow" {
		t.Fatalf("region identity lost after save/load: %+v", r2)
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
		t.Fatal("persisted state diverged after save/load")
	}
}

func playerEntity(g *game.Game) *world.Entity {
	id := g.Player().ID
	e, _ := g.World().Entity(id)
	return e
}

func TestPlayerState(t *testing.T) {
	g := game.New()
	p := g.Player()
	if p.Name != "Cultivator" {
		t.Fatalf("player name = %q, want Cultivator", p.Name)
	}
	if !p.Alive {
		t.Fatal("player should start alive")
	}
	if p.ID == 0 {
		t.Fatal("player entity ID is zero")
	}
	e, ok := g.World().Entity(p.ID)
	if !ok {
		t.Fatal("player entity missing from world")
	}
	if _, ok := g.World().Region(e.Region); !ok {
		t.Fatal("player region missing from world")
	}
	if e.Spatial.X != 16 || e.Spatial.Y != 16 {
		t.Fatalf("player spawn = %+v, want (16,16)", e.Spatial)
	}
}

func TestPlayerMovesRightOnKeyHold(t *testing.T) {
	g := game.New()
	start := playerEntity(g).Spatial.X
	st := input.NewState()
	st.SetHeld(input.KeyD, true)
	const ticks = 10
	for i := 0; i < ticks; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	got := playerEntity(g).Spatial
	want := start + game.MoveSpeed*float64(ticks)/60.0
	if math.Abs(got.X-want) > 1e-9 {
		t.Fatalf("x = %v, want %v", got.X, want)
	}
}

func TestPlayerMovesUpWithArrowKeys(t *testing.T) {
	g := game.New()
	start := playerEntity(g).Spatial.Y
	st := input.NewState()
	st.SetHeld(input.KeyUp, true)
	for i := 0; i < 5; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	got := playerEntity(g).Spatial.Y
	want := start - game.MoveSpeed*5.0/60.0
	if math.Abs(got-want) > 1e-9 {
		t.Fatalf("y = %v, want %v", got, want)
	}
}

func TestSingleStepMovesExactlyOneFixedTick(t *testing.T) {
	g := game.New()
	start := playerEntity(g).Spatial.X
	dt := 1.0 / 60.0
	st := input.NewState()
	st.SetHeld(input.KeyRight, true)
	if err := g.Update(dt, st); err != nil {
		t.Fatal(err)
	}
	got := playerEntity(g).Spatial.X
	want := start + game.MoveSpeed*dt
	if math.Abs(got-want) > 1e-9 {
		t.Fatalf("one tick moved x by %v, want exactly %v", got-start, game.MoveSpeed*dt)
	}
	if g.Ticks() != 1 {
		t.Fatalf("ticks = %d, want 1", g.Ticks())
	}
}

func TestPauseStopsPlayerMovement(t *testing.T) {
	g := game.New()
	before := playerEntity(g).Spatial
	g.Pause()
	st := input.NewState()
	st.SetHeld(input.KeyRight, true)
	for i := 0; i < 30; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	after := playerEntity(g).Spatial
	if before != after {
		t.Fatalf("paused player moved: %+v -> %+v", before, after)
	}
	if g.Ticks() != 0 {
		t.Fatalf("paused ticks = %d, want 0", g.Ticks())
	}

	g.Resume()
	if err := g.Update(1.0/60.0, st); err != nil {
		t.Fatal(err)
	}
	if g.Ticks() != 1 {
		t.Fatalf("resumed ticks = %d, want 1", g.Ticks())
	}
}

func TestMovementIndependentOfFrameRate(t *testing.T) {
	total := 1.0
	for _, dt := range []float64{1.0 / 60.0, 1.0 / 30.0, 1.0 / 120.0, 1.0 / 10.0} {
		ticks := int(total / dt)
		dx, _ := motion.Delta(game.MoveSpeed, dt*float64(ticks), motion.Dir{X: 1})
		if math.Abs(dx-game.MoveSpeed) > 1e-9 {
			t.Fatalf("dt=%v: total dx=%v, want %v", dt, dx, game.MoveSpeed)
		}
	}
}

func TestPlayerBlockedByObstacle(t *testing.T) {
	g := game.New()
	home := playerEntity(g).Region
	if _, err := g.World().CreateObstacle(home, 26, 12, 4, 8); err != nil {
		t.Fatal(err)
	}
	st := input.NewState()
	st.SetHeld(input.KeyRight, true)
	for i := 0; i < 120; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	pos := playerEntity(g).Spatial
	if pos.X > 25.5 {
		t.Fatalf("player crossed obstacle: x=%v > 25.5", pos.X)
	}
	if pos.X < 24 {
		t.Fatalf("player barely moved: x=%v", pos.X)
	}
	last := pos.X
	for i := 0; i < 30; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	if playerEntity(g).Spatial.X != last {
		t.Fatal("player kept moving after being blocked")
	}
}

func TestPlayerMovesFreelyWithoutObstacle(t *testing.T) {
	g := game.New()
	start := playerEntity(g).Spatial.X
	st := input.NewState()
	st.SetHeld(input.KeyRight, true)
	for i := 0; i < 30; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	got := playerEntity(g).Spatial.X
	want := start + game.MoveSpeed*0.5
	if math.Abs(got-want) > 1e-9 {
		t.Fatalf("x = %v, want %v", got, want)
	}
}

func TestCameraFollowsPlayer(t *testing.T) {
	g := game.New()
	st := input.NewState()
	st.SetHeld(input.KeyRight, true)
	for i := 0; i < 60; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	p := playerEntity(g).Spatial
	px, py := g.Camera().Position()
	if px != p.X || py != p.Y {
		t.Fatalf("camera (%v,%v) != player (%v,%v)", px, py, p.X, p.Y)
	}
}

type eventCapture struct {
	got []any
}

func (c *eventCapture) handle(e any) {
	c.got = append(c.got, e)
}

func countInteracted(got []any) int {
	n := 0
	for _, e := range got {
		if _, ok := e.(world.Interacted); ok {
			n++
		}
	}
	return n
}

func TestInteractionInRangeEmitsEvent(t *testing.T) {
	g := game.New()
	home := playerEntity(g).Region
	_, err := g.World().CreateInteractable(home, "jade tablet", 16, 16, 3)
	if err != nil {
		t.Fatal(err)
	}
	c := &eventCapture{}
	g.World().EntityEvents().Subscribe(c.handle)

	st := input.NewState()
	if err := g.Update(1.0/60.0, st); err != nil {
		t.Fatal(err)
	}
	st.SetHeld(input.KeySpace, true)
	if err := g.Update(1.0/60.0, st); err != nil {
		t.Fatal(err)
	}
	if err := g.Update(1.0/60.0, st); err != nil {
		t.Fatal(err)
	}
	if n := countInteracted(c.got); n != 1 {
		t.Fatalf("interacted events = %d, want 1", n)
	}
	if _, ok := c.got[len(c.got)-1].(world.Interacted); !ok {
		t.Fatalf("last event = %T, want world.Interacted", c.got[len(c.got)-1])
	}
}

func TestInteractionOutOfRangeNoEvent(t *testing.T) {
	g := game.New()
	home := playerEntity(g).Region
	if _, err := g.World().CreateInteractable(home, "far stone", 1000, 1000, 1); err != nil {
		t.Fatal(err)
	}
	c := &eventCapture{}
	g.World().EntityEvents().Subscribe(c.handle)

	st := input.NewState()
	if err := g.Update(1.0/60.0, st); err != nil {
		t.Fatal(err)
	}
	st.SetHeld(input.KeySpace, true)
	for i := 0; i < 3; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	if n := countInteracted(c.got); n != 0 {
		t.Fatalf("out-of-range interaction emitted %d events", n)
	}
}

func TestInteractionEdgeTriggeredOnce(t *testing.T) {
	g := game.New()
	home := playerEntity(g).Region
	if _, err := g.World().CreateInteractable(home, "jade tablet", 16, 16, 3); err != nil {
		t.Fatal(err)
	}
	c := &eventCapture{}
	g.World().EntityEvents().Subscribe(c.handle)

	st := input.NewState()
	st.SetHeld(input.KeySpace, true)
	for i := 0; i < 5; i++ {
		if err := g.Update(1.0/60.0, st); err != nil {
			t.Fatal(err)
		}
	}
	if n := countInteracted(c.got); n != 1 {
		t.Fatalf("held key fired %d interactions, want 1", n)
	}
}

func TestDrawRendersObstacleAndInteractable(t *testing.T) {
	g := game.New()
	home := playerEntity(g).Region
	if _, err := g.World().CreateObstacle(home, 70, 50, 8, 8); err != nil {
		t.Fatal(err)
	}
	if _, err := g.World().CreateInteractable(home, "marker", 100, 60, 3); err != nil {
		t.Fatal(err)
	}
	canvas := render.NewFramebuffer(1280, 720)
	g.Draw(canvas)
	if got := colorRGB(canvas.PixelAt(730, 426)); got != obstRGB {
		t.Fatalf("obstacle pixel R=%d, want %d", got, obstRGB)
	}
	if got := colorRGB(canvas.PixelAt(765, 435)); got != interactRGB {
		t.Fatalf("interactable pixel R=%d, want %d", got, interactRGB)
	}
}

func TestPlayerHasCultivationState(t *testing.T) {
	g := game.New()
	c := g.Player().Cultivation()
	if c == nil {
		t.Fatal("player has no cultivation state")
	}
	if c.Rank != cultivation.MinRank {
		t.Fatalf("rank = %d, want %d", c.Rank, cultivation.MinRank)
	}
	if c.Qi != cultivation.BaseQi {
		t.Fatalf("qi = %v, want %v", c.Qi, cultivation.BaseQi)
	}
	if g.Cultivation() != c {
		t.Fatal("game cultivation accessor must point at the player state")
	}
}

func TestCultivationStateSurvivesSaveLoad(t *testing.T) {
	g := game.New()
	c := g.Player().Cultivation()
	c.Rank = 6
	if _, err := c.DevelopPath(cultivation.PathStrength, 150); err != nil {
		t.Fatal(err)
	}
	if _, err := c.DevelopPath(cultivation.PathInformation, 90); err != nil {
		t.Fatal(err)
	}

	data, err := g.Save()
	if err != nil {
		t.Fatal(err)
	}

	g2 := game.New()
	if err := g2.Load(data); err != nil {
		t.Fatal(err)
	}

	c2 := g2.Player().Cultivation()
	if c2.Rank != 6 {
		t.Fatalf("rank lost on load: %d", c2.Rank)
	}
	if c2.Paths.Strength != 150 || c2.Paths.Information != 90 {
		t.Fatalf("paths lost on load: %+v", c2.Paths)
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
		t.Fatal("cultivation state diverged after save/load")
	}
}

func TestCultivateProgressesPlayer(t *testing.T) {
	g := game.New()
	before := g.Player().Cultivation().Time
	amount, err := g.Cultivate()
	if err != nil {
		t.Fatal(err)
	}
	if amount != cultivation.BreatheTimeGain {
		t.Fatalf("gain = %d, want %d", amount, cultivation.BreatheTimeGain)
	}
	if g.Player().Cultivation().Time != before+uint64(cultivation.BreatheTimeGain) {
		t.Fatalf("cultivation time not recorded: %d", g.Player().Cultivation().Time)
	}
	if g.Player().Cultivation().Cap <= float64(before) {
		t.Fatal("capacity did not grow with cultivation")
	}
}

func TestDevelopPathThroughGame(t *testing.T) {
	g := game.New()
	c := g.Player().Cultivation()
	beforeQi := c.Qi
	amount, err := g.DevelopPath(cultivation.PathRefinement, 70)
	if err != nil {
		t.Fatal(err)
	}
	if amount != 70 {
		t.Fatalf("developed = %v, want 70", amount)
	}
	if c.Paths.Refinement != 70 {
		t.Fatalf("refinement = %v, want 70", c.Paths.Refinement)
	}
	if c.Qi != beforeQi-70 {
		t.Fatalf("qi = %v, want %v", c.Qi, beforeQi-70)
	}
}

func TestCultivationEventsEmitted(t *testing.T) {
	g := game.New()
	c := &eventCapture{}
	g.World().EntityEvents().Subscribe(c.handle)

	if _, err := g.DevelopPath(cultivation.PathInformation, 40); err != nil {
		t.Fatal(err)
	}
	if err := g.Update(1.0/60.0, nil); err != nil {
		t.Fatal(err)
	}
	if err := g.Update(1.0/60.0, nil); err != nil {
		t.Fatal(err)
	}

	pathDeveloped := 0
	for _, e := range c.got {
		switch e.(type) {
		case cultivation.PathDeveloped:
			pathDeveloped++
		case cultivation.RankChanged, cultivation.CultivationProgressed:
			t.Fatalf("unexpected event %T with no cultivate call", e)
		}
	}
	if pathDeveloped != 1 {
		t.Fatalf("path developed events = %d, want 1", pathDeveloped)
	}
}

func TestCultivateEmitsProgressEvent(t *testing.T) {
	g := game.New()
	c := &eventCapture{}
	g.World().EntityEvents().Subscribe(c.handle)

	if _, err := g.Cultivate(); err != nil {
		t.Fatal(err)
	}
	g.Update(1.0/60.0, nil)

	count := 0
	for _, e := range c.got {
		if ce, ok := e.(cultivation.CultivationProgressed); ok {
			count++
			if ce.Rank != cultivation.MinRank {
				t.Fatalf("progressed event rank = %d, want %d", ce.Rank, cultivation.MinRank)
			}
		}
	}
	if count != 1 {
		t.Fatalf("progressed events = %d, want 1", count)
	}
}
