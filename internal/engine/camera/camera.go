package camera

type Viewport struct {
	Width  float64
	Height float64
}

type Camera struct {
	x, y float64
	zoom float64
}

func New(x, y, zoom float64) *Camera {
	if zoom <= 0 {
		zoom = 1
	}
	return &Camera{x: x, y: y, zoom: zoom}
}

func (c *Camera) Position() (float64, float64) {
	return c.x, c.y
}

func (c *Camera) SetPosition(x, y float64) {
	c.x = x
	c.y = y
}

func (c *Camera) Move(dx, dy float64) {
	c.x += dx
	c.y += dy
}

func (c *Camera) Zoom() float64 {
	return c.zoom
}

func (c *Camera) SetZoom(z float64) {
	if z > 0 {
		c.zoom = z
	}
}

func (c *Camera) WorldToScreen(wx, wy float64, v Viewport) (float64, float64) {
	return (wx-c.x)*c.zoom + v.Width/2, (wy-c.y)*c.zoom + v.Height/2
}

func (c *Camera) ScreenToWorld(sx, sy float64, v Viewport) (float64, float64) {
	return c.x + (sx-v.Width/2)/c.zoom, c.y + (sy-v.Height/2)/c.zoom
}
