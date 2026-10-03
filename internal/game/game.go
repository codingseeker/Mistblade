package game

import (
	"errors"
	"log/slog"
	"math"

	"gem/internal/engine/camera"
	"gem/internal/engine/eid"
	"gem/internal/engine/event"
	"gem/internal/engine/input"
	"gem/internal/engine/render"
	"gem/internal/engine/run"
	"gem/internal/engine/serial"
	"gem/internal/game/cultivation"
	"gem/internal/game/motion"
	"gem/internal/game/player"
	"gem/internal/game/world"
)

const MoveSpeed = 80.0

const (
	playerSize      = 1.0
	tickLogInterval = 120

	probeX      = 64.0
	probeY      = 48.0
	probeBase   = 8.0
	probeAmp    = 8.0
	probePeriod = 24.0
	originBox   = 32.0
	markerSize  = 10.0
	demoMoveA   = 15
	demoMoveB   = 30

	cultiCooldownTicks = 40
	panelTopX          = 1130.0
	panelTopY          = 640.0
	panelW             = 130.0
	panelH             = 64.0
	barH               = 4.0
	gap                = 4.0
)

var (
	bgColor           = render.Color{R: 16, G: 24, B: 32, A: 255}
	worldColor        = render.Color{R: 96, G: 196, B: 96, A: 255}
	debugColor        = render.Color{R: 220, G: 80, B: 80, A: 255}
	originColor       = render.Color{R: 230, G: 200, B: 80, A: 255}
	entityColor       = render.Color{R: 80, G: 150, B: 220, A: 255}
	obstacleColor     = render.Color{R: 105, G: 105, B: 115, A: 255}
	interactableColor = render.Color{R: 150, G: 90, B: 210, A: 255}

	qigColor        = render.Color{R: 100, G: 220, B: 255, A: 255}
	capColor        = render.Color{R: 255, G: 200, B: 80, A: 255}
	timeColor       = render.Color{R: 140, G: 255, B: 130, A: 255}
	panelBg         = render.Color{R: 20, G: 20, B: 28, A: 255}
	pathColorStreng = render.Color{R: 255, G: 90, B: 90, A: 255}
	pathColorDefn   = render.Color{R: 100, G: 180, B: 255, A: 255}
	pathColorWis    = render.Color{R: 230, G: 120, B: 255, A: 255}
	pathColorRefn   = render.Color{R: 255, G: 160, B: 100, A: 255}
	pathColorHeal   = render.Color{R: 160, G: 120, B: 255, A: 255}
	pathColorInfo   = render.Color{R: 120, G: 255, B: 200, A: 255}
)

type Game struct {
	log    *slog.Logger
	state  State
	camera *camera.Camera

	spawnRegion eid.ID

	demoSeeded  bool
	demoEntity  eid.ID
	demoRegionA eid.ID
	demoRegionB eid.ID
	demoRegionC eid.ID

	interactSpaceArmed bool
	interactEnterArmed bool

	player       *player.Player
	playerEvents *event.Bus
	prevRank     uint8
	prevPaths    cultivation.PathSet

	cultiArmed    bool
	cultiCooldown int
}

func New() *Game {
	w := world.New()
	r := w.CreateRegion("The Jade Shore")
	id, err := w.CreateEntity(r.ID, 16, 16)
	if err != nil {
		panic(err)
	}
	p := player.New(id, "Cultivator")
	g := &Game{
		state: State{
			World:  *w,
			Player: *p,
		},
		camera:      camera.New(0, 0, 1.25),
		spawnRegion: r.ID,
	}
	g.player = &g.state.Player
	g.playerEvents = w.EntityEvents()
	g.prevRank = g.player.Cult.Rank
	g.prevPaths = g.player.Cult.Paths
	g.playerEvents.Subscribe(g.handlePlayerEvent)
	return g
}

func (g *Game) handlePlayerEvent(e any) {
	if g.log == nil {
		return
	}
	switch ev := e.(type) {
	case cultivation.CultivationProgressed:
		g.log.Info("player cultivation progressed", "rank", ev.Rank, "time", ev.Time, "cap", ev.Cap)
	case cultivation.RankChanged:
		g.log.Info("player rank changed", "from", ev.From, "to", ev.To, "gated", ev.Gated)
	case cultivation.PathDeveloped:
		g.log.Info("player path developed", "path", ev.Path.String(), "amount", ev.Amount, "value", ev.Value)
	case cultivation.Breakthrough:
		g.log.Info("player breakthrough", "rank", ev.Rank)
	case cultivation.ActionBlocked:
		g.log.Info("player action blocked", "reason", ev.Reason)
	case cultivation.ActionExhausted:
		g.log.Info("player action exhausted", "gain", ev.Gain)
	}
}

func (g *Game) syncPlayerEvents() {
	c := g.Player().Cultivation()
	if c.Rank != g.prevRank {
		g.playerEvents.Emit(cultivation.RankChanged{From: g.prevRank, To: c.Rank, Gated: c.Rank >= cultivation.MaxRank-1 && !c.Sky.Entered})
		g.prevRank = c.Rank
	}
	for _, p := range cultivation.AllPaths {
		v := c.Paths.Get(p)
		if v != g.prevPaths.Get(p) {
			g.playerEvents.Emit(cultivation.PathDeveloped{Path: p, Amount: v - g.prevPaths.Get(p), Value: v})
			g.prevPaths.Set(p, v)
		}
	}
}

func (g *Game) cultiTriggered(r input.Reader) bool {
	if r == nil {
		return false
	}
	c := r.IsHeld(input.KeyC)
	if c && !g.cultiArmed {
		g.cultiArmed = true
		return true
	}
	if !c {
		g.cultiArmed = false
	}
	return false
}

func (g *Game) updateCultivationAction() {
	if !g.Player().Alive {
		return
	}
	c := g.Cultivation()
	if !c.Act.Active {
		return
	}
	_, stepErr := c.ActionStep()
	if stepErr != nil {
		if errors.Is(stepErr, cultivation.ErrCapReached) {
			return
		}
		if errors.Is(stepErr, cultivation.ErrQiExhausted) {
			_, _, _ = c.ActionComplete()
			g.playerEvents.Emit(cultivation.ActionExhausted{Gain: c.Act.Gain})
			return
		}
	}
	g.playerEvents.Emit(cultivation.CultivationProgressed{Rank: c.Rank, Time: c.Time, QiAvail: c.Qi, Cap: c.Cap})
	_, rank, err := c.ActionComplete()
	if err != nil {
		if errors.Is(err, cultivation.ErrTimeLocked) {
			g.playerEvents.Emit(cultivation.ActionBlocked{Reason: cultivation.ErrTimeLocked})
		}
		return
	}
	g.playerEvents.Emit(cultivation.Breakthrough{Rank: rank})
	g.cultiCooldown = cultiCooldownTicks
}

func (g *Game) tryStartCultivation() {
	if !g.Player().Alive {
		return
	}
	c := g.Cultivation()
	if c.Act.Active {
		return
	}
	if err := c.StartAction(); err != nil {
		g.playerEvents.Emit(cultivation.ActionBlocked{Reason: err})
		return
	}
}

func (g *Game) DevelopPath(p cultivation.Path, amount float64) (float64, error) {
	gained, err := g.Player().Cultivation().DevelopPath(p, amount)
	if err != nil {
		return 0, err
	}
	return gained, nil
}

func (g *Game) Cultivate() (uint64, error) {
	amount, changed, err := g.Cultivation().Breathe()
	if changed && amount > 0 {
		c := g.Cultivation()
		g.playerEvents.Emit(cultivation.CultivationProgressed{Rank: c.Rank, Time: c.Time, QiAvail: c.Qi, Cap: c.Cap})
	}
	return amount, err
}

func (g *Game) Cultivation() *cultivation.Cultivation {
	return g.Player().Cultivation()
}

func (g *Game) Init(e *run.Engine) error {
	g.log = e.Log
	g.log.Info("game initialized", "ticks_per_second", e.Config.TicksPerSecond)
	c := g.Player().Cultivation()
	g.log.Info("cultivation state initialized",
		"rank", c.Rank,
		"qi", c.Qi,
		"capacity", c.Cap,
		"path_strength", c.Paths.Strength,
		"path_defence", c.Paths.Defence,
		"path_wisdom", c.Paths.Wisdom,
		"path_refinement", c.Paths.Refinement,
		"path_healing", c.Paths.Healing,
		"path_information", c.Paths.Information)
	if !g.demoSeeded {
		g.seedDemoWorld()
	}
	return nil
}

func (g *Game) seedDemoWorld() {
	w := g.World()
	home, ok := w.Region(g.spawnRegion)
	if !ok {
		return
	}
	b := w.CreateRegion("The Quiet Garden")
	c := w.CreateRegion("The Jade Hollow")
	_ = w.ConnectRegions(home.ID, b.ID)
	g.demoRegionA = home.ID
	g.demoRegionB = b.ID
	g.demoRegionC = c.ID
	w.EntityEvents().Subscribe(g.handleWorldEvent)
	re, err := w.CreateEntity(home.ID, 120, 40)
	if err == nil {
		g.demoEntity = re
	}
	_, _ = w.CreateObstacle(home.ID, 26, 12, 4, 8)
	_, _ = w.CreateInteractable(home.ID, "jade tablet", 20, 16, 3)
	g.demoSeeded = true
}

func (g *Game) handleWorldEvent(e any) {
	if g.log == nil {
		return
	}
	switch ev := e.(type) {
	case world.EntityCreated:
		g.log.Info("world event: entity created", "entity", ev.ID, "region", ev.Region, "x", ev.X, "y", ev.Y)
	case world.EntityDestroyed:
		g.log.Info("world event: entity destroyed", "entity", ev.ID, "region", ev.Region)
	case world.RegionTransitioned:
		g.log.Info("world event: region transition", "entity", ev.Entity, "from", ev.From, "to", ev.To)
	case world.Interacted:
		g.log.Info("world event: interaction", "entity", ev.Entity, "target", ev.Interactable, "region", ev.Region, "x", ev.X, "y", ev.Y)
	}
}

func (g *Game) Update(dt float64, r input.Reader) error {
	if g.state.Clock.Paused {
		return nil
	}
	g.state.Clock.Step()
	if err := g.World().Update(dt); err != nil {
		return err
	}
	g.syncPlayerEvents()
	if g.Player().Alive {
		var dir motion.Dir
		if r != nil {
			dir = readMoveDir(r)
		}
		g.movePlayer(dir, dt)
		g.followPlayer()
	}
	if g.Player().Alive && g.interactionTriggered(r) {
		g.tryInteract()
	}
	if g.Player().Alive && g.cultiTriggered(r) {
		g.tryStartCultivation()
	}
	if g.cultiCooldown > 0 {
		g.cultiCooldown--
	}
	g.updateCultivationAction()
	g.runDemoTransitions()
	if g.state.Clock.Ticks%tickLogInterval == 0 && g.log != nil {
		g.log.Info("simulation tick", "tick", g.state.Clock.Ticks, "dt", dt)
	}
	return nil
}

func readMoveDir(r input.Reader) motion.Dir {
	var d motion.Dir
	if r.IsHeld(input.KeyLeft) || r.IsHeld(input.KeyA) {
		d.X--
	}
	if r.IsHeld(input.KeyRight) || r.IsHeld(input.KeyD) {
		d.X++
	}
	if r.IsHeld(input.KeyUp) || r.IsHeld(input.KeyW) {
		d.Y--
	}
	if r.IsHeld(input.KeyDown) || r.IsHeld(input.KeyS) {
		d.Y++
	}
	return d
}

func (g *Game) movePlayer(dir motion.Dir, dt float64) {
	p, ok := g.World().Entity(g.Player().ID)
	if !ok {
		return
	}
	dx, dy := motion.Delta(MoveSpeed, dt, dir)
	nx, ny := p.Spatial.X+dx, p.Spatial.Y+dy
	if g.World().CanOccupy(p.Region, nx, ny, playerSize, playerSize) {
		_ = g.World().SetEntityPosition(p.ID, nx, ny)
	}
}

func (g *Game) followPlayer() {
	p, ok := g.World().Entity(g.Player().ID)
	if !ok {
		return
	}
	g.camera.SetPosition(p.Spatial.X, p.Spatial.Y)
}

func (g *Game) interactionTriggered(r input.Reader) bool {
	if r == nil {
		return false
	}
	space := r.IsHeld(input.KeySpace)
	enter := r.IsHeld(input.KeyEnter)
	triggered := (space && !g.interactSpaceArmed) || (enter && !g.interactEnterArmed)
	g.interactSpaceArmed = space
	g.interactEnterArmed = enter
	return triggered
}

func (g *Game) tryInteract() {
	w := g.World()
	p, ok := w.Entity(g.Player().ID)
	if !ok {
		return
	}
	it, _, ok := w.NearestInteractable(p.Region, p.Spatial.X, p.Spatial.Y)
	if !ok {
		if g.log != nil {
			g.log.Info("interaction: nothing in range")
		}
		return
	}
	if err := w.Interact(g.Player().ID, it.ID); err != nil {
		if g.log != nil {
			g.log.Error("interaction failed", "err", err)
		}
		return
	}
	if g.log != nil {
		g.log.Info("interaction performed", "target", it.Name)
	}
}

func (g *Game) runDemoTransitions() {
	if !g.demoSeeded || g.log == nil {
		return
	}
	ticks := g.state.Clock.Ticks
	switch {
	case ticks == demoMoveA:
		g.log.Info("demo: transitioning A -> B", "tick", ticks)
		if err := g.World().MoveEntity(g.demoEntity, g.demoRegionB); err != nil {
			g.log.Error("demo: transition rejected", "err", err)
		} else {
			g.log.Info("demo: transition applied")
		}
	case ticks == demoMoveB:
		g.log.Info("demo: transitioning B -> C", "tick", ticks)
		if err := g.World().MoveEntity(g.demoEntity, g.demoRegionC); err != nil {
			g.log.Error("demo: transition rejected", "err", err)
		} else {
			g.log.Info("demo: transition applied")
		}
	}
}

func (g *Game) Draw(canvas render.Canvas) {
	g.drawBackground(canvas)
	g.drawWorld(canvas)
	g.drawDebug(canvas)
	g.drawActors(canvas)
}

func (g *Game) drawBackground(canvas render.Canvas) {
	canvas.Fill(bgColor)
}

func (g *Game) drawWorld(canvas render.Canvas) {
	view := camera.Viewport{Width: float64(canvas.Width()), Height: float64(canvas.Height())}
	half := (probeBase + probeAmp*math.Sin(float64(g.Ticks())/probePeriod)) * g.camera.Zoom()
	cx, cy := g.camera.WorldToScreen(probeX, probeY, view)
	canvas.FillRect(cx-half, cy-half, half*2, half*2, worldColor)

	for _, o := range g.World().Obstacles {
		x, y := g.camera.WorldToScreen(o.X, o.Y, view)
		canvas.FillRect(x, y, o.W*g.camera.Zoom(), o.H*g.camera.Zoom(), obstacleColor)
	}
}

func (g *Game) drawDebug(canvas render.Canvas) {
	view := camera.Viewport{Width: float64(canvas.Width()), Height: float64(canvas.Height())}
	canvas.StrokeRect(0, 0, view.Width, view.Height, debugColor)
	canvas.FillRect(view.Width/2-1, view.Height/2-20, 2, 40, debugColor)
	canvas.FillRect(view.Width/2-20, view.Height/2-1, 40, 2, debugColor)
	x, y := g.camera.WorldToScreen(0, 0, view)
	ox, oy := g.camera.WorldToScreen(originBox, originBox, view)
	canvas.StrokeRect(x, y, ox-x, oy-y, originColor)
	g.drawCultiDebug(canvas)
}

func (g *Game) drawCultiDebug(canvas render.Canvas) {
	d := g.Cultivation().DebugCapture()
	canvas.FillRect(panelTopX, panelTopY, panelW, panelH, panelBg)
	rankW := float64(d.Rank) / float64(cultivation.MaxRank) * (panelW - 8)
	canvas.FillRect(panelTopX+4, panelTopY+4, rankW, barH, originColor)
	qiW := (d.Qi / d.QiMax) * (panelW - 8)
	canvas.FillRect(panelTopX+4, panelTopY+4+barH+gap, qiW, barH, qigColor)
	capW := (d.Cap / d.QiMax) * (panelW - 8)
	canvas.FillRect(panelTopX+4, panelTopY+4+2*(barH+gap), capW, barH, capColor)
	progressW := d.Progress * (panelW - 8)
	canvas.FillRect(panelTopX+4, panelTopY+4+3*(barH+gap), progressW, barH, timeColor)
	pathColors := [6]render.Color{pathColorStreng, pathColorDefn, pathColorWis, pathColorRefn, pathColorHeal, pathColorInfo}
	pathVals := [6]float64{d.Paths.Strength, d.Paths.Defence, d.Paths.Wisdom, d.Paths.Refinement, d.Paths.Healing, d.Paths.Information}
	for i, v := range pathVals {
		pW := v / 500.0 * (panelW - 8)
		if pW > panelW-8 {
			pW = panelW - 8
		}
		y := float64(panelTopY+4+4*(barH+gap)) + float64(i)*(2+gap)
		canvas.FillRect(panelTopX+4, y, pW, 2, pathColors[i])
	}
}

func (g *Game) drawActors(canvas render.Canvas) {
	view := camera.Viewport{Width: float64(canvas.Width()), Height: float64(canvas.Height())}
	for _, it := range g.World().Interactables {
		sx, sy := g.camera.WorldToScreen(it.X, it.Y, view)
		cr := it.Radius * g.camera.Zoom()
		canvas.StrokeRect(sx-cr, sy-cr, cr*2, cr*2, interactableColor)
		canvas.FillRect(sx-3, sy-3, 6, 6, interactableColor)
	}
	for _, e := range g.World().Entities {
		sx, sy := g.camera.WorldToScreen(e.Spatial.X, e.Spatial.Y, view)
		canvas.FillRect(sx-markerSize/2, sy-markerSize/2, markerSize, markerSize, entityColor)
	}
}

func (g *Game) Camera() *camera.Camera {
	return g.camera
}

func (g *Game) World() *world.World {
	return &g.state.World
}

func (g *Game) Player() *player.Player {
	return &g.state.Player
}

func (g *Game) Ticks() uint64 {
	return g.state.Clock.Ticks
}

func (g *Game) Pause() {
	g.state.Clock.Pause()
}

func (g *Game) Resume() {
	g.state.Clock.Resume()
}

func (g *Game) Snapshot() State {
	return g.state
}

func (g *Game) Restore(s State) {
	g.state = s
}

func (g *Game) Save() ([]byte, error) {
	return serial.Marshal(g.state)
}

func (g *Game) Load(data []byte) error {
	var s State
	if err := serial.Unmarshal(data, &s); err != nil {
		return err
	}
	g.state = s
	return nil
}

func (g *Game) Shutdown() {
	if g.log != nil {
		g.log.Info("game shutdown complete", "ticks", g.state.Clock.Ticks)
	}
}
