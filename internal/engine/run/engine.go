package run

import (
	"fmt"
	"log/slog"

	"github.com/hajimehoshi/ebiten/v2"

	"gem/internal/engine/clock"
	"gem/internal/engine/config"
	"gem/internal/engine/input"
	"gem/internal/engine/render"
	ebitencanvas "gem/internal/engine/render/ebiten"
)

type Game interface {
	Init(e *Engine) error
	Update(dt float64, input input.Reader) error
	Draw(canvas render.Canvas)
	Shutdown()
}

type Engine struct {
	Config config.Config
	Clock  *clock.Clock
	Log    *slog.Logger
	Input  *input.State

	game        Game
	fixedDT     float64
	accumulator float64
	stepReq     bool
	canvas      *ebitencanvas.Canvas
}

type Option func(*Engine)

func WithLogger(l *slog.Logger) Option {
	return func(e *Engine) { e.Log = l }
}

func New(cfg config.Config, opts ...Option) (*Engine, error) {
	if cfg.TicksPerSecond <= 0 {
		return nil, fmt.Errorf("run: ticks_per_second must be positive, got %v", cfg.TicksPerSecond)
	}
	e := &Engine{
		Config:  cfg,
		Clock:   clock.New(),
		Log:     slog.Default(),
		Input:   input.NewState(),
		fixedDT: 1.0 / cfg.TicksPerSecond,
	}
	for _, o := range opts {
		o(e)
	}
	return e, nil
}

var keyMap = []struct {
	eb ebiten.Key
	in input.Key
}{
	{ebiten.KeyArrowUp, input.KeyUp},
	{ebiten.KeyArrowDown, input.KeyDown},
	{ebiten.KeyArrowLeft, input.KeyLeft},
	{ebiten.KeyArrowRight, input.KeyRight},
	{ebiten.KeyW, input.KeyW},
	{ebiten.KeyA, input.KeyA},
	{ebiten.KeyS, input.KeyS},
	{ebiten.KeyD, input.KeyD},
	{ebiten.KeySpace, input.KeySpace},
	{ebiten.KeyEnter, input.KeyEnter},
	{ebiten.KeyEscape, input.KeyEscape},
	{ebiten.KeyC, input.KeyC},
}

func (e *Engine) Run(g Game) error {
	e.game = g
	if err := e.game.Init(e); err != nil {
		return err
	}
	ebiten.SetWindowTitle(e.Config.WindowTitle)
	ebiten.SetWindowSize(e.Config.WindowWidth, e.Config.WindowHeight)
	err := ebiten.RunGame(e)
	e.game.Shutdown()
	return err
}

func (e *Engine) RequestStep() {
	e.stepReq = true
}

func (e *Engine) pollInput() {
	for _, m := range keyMap {
		e.Input.SetHeld(m.in, ebiten.IsKeyPressed(m.eb))
	}
}

func (e *Engine) Update() error {
	if ebiten.IsWindowBeingClosed() {
		return ebiten.Termination
	}
	e.pollInput()
	return e.advance(1.0 / float64(ebiten.TPS()))
}

func (e *Engine) advance(frameDelta float64) error {
	if e.stepReq {
		e.stepReq = false
		e.accumulator = 0
		return e.runOneTick()
	}
	return e.stepFrame(frameDelta)
}

func (e *Engine) Draw(screen *ebiten.Image) {
	w, h := screen.Bounds().Dx(), screen.Bounds().Dy()
	if e.canvas == nil || e.canvas.Width() != w || e.canvas.Height() != h {
		e.canvas = ebitencanvas.NewCanvas(w, h)
	}
	e.game.Draw(e.canvas)
	e.canvas.Blit(screen)
}

func (e *Engine) Layout(outsideWidth, outsideHeight int) (int, int) {
	return e.Config.WindowWidth, e.Config.WindowHeight
}

func (e *Engine) runOneTick() error {
	if err := e.game.Update(e.fixedDT, e.Input); err != nil {
		return err
	}
	e.Clock.Step()
	return nil
}

func (e *Engine) stepFrame(frameDelta float64) error {
	if e.Clock.Paused {
		e.accumulator = 0
		return nil
	}
	e.accumulator += frameDelta
	for n := e.consumeTicks(); n > 0; n-- {
		if err := e.runOneTick(); err != nil {
			return err
		}
		if e.Clock.Paused {
			e.accumulator = 0
			break
		}
	}
	return nil
}

func (e *Engine) consumeTicks() int {
	n := 0
	for e.accumulator >= e.fixedDT {
		e.accumulator -= e.fixedDT
		n++
	}
	return n
}
