package ebiten

import (
	ge "github.com/hajimehoshi/ebiten/v2"

	"gem/internal/engine/render"
)

type Canvas struct {
	*render.Framebuffer
}

func NewCanvas(width, height int) *Canvas {
	return &Canvas{Framebuffer: render.NewFramebuffer(width, height)}
}

func (c *Canvas) Blit(screen *ge.Image) {
	screen.ReplacePixels(c.Pixels())
}
