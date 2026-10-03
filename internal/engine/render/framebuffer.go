package render

import (
	"image"
	"image/color"
	"image/draw"
	"math"
)

type Framebuffer struct {
	width  int
	height int
	rgba   *image.RGBA
}

func NewFramebuffer(width, height int) *Framebuffer {
	return &Framebuffer{
		width:  width,
		height: height,
		rgba:   image.NewRGBA(image.Rect(0, 0, width, height)),
	}
}

func (f *Framebuffer) Width() int  { return f.width }
func (f *Framebuffer) Height() int { return f.height }

func (f *Framebuffer) Pixels() []byte {
	return f.rgba.Pix
}

func (f *Framebuffer) PixelAt(x, y int) Color {
	if x < 0 || y < 0 || x >= f.width || y >= f.height {
		return Color{}
	}
	i := (y*f.width + x) * 4
	return Color{R: f.rgba.Pix[i], G: f.rgba.Pix[i+1], B: f.rgba.Pix[i+2], A: f.rgba.Pix[i+3]}
}

func (f *Framebuffer) Fill(c Color) {
	draw.Draw(f.rgba, f.rgba.Bounds(), image.NewUniform(toRGBA(c)), image.Point{}, draw.Src)
}

func (f *Framebuffer) FillRect(x, y, w, h float64, c Color) {
	r := rectFromFloats(x, y, w, h, f)
	if r.Empty() {
		return
	}
	draw.Draw(f.rgba, r, image.NewUniform(toRGBA(c)), image.Point{}, draw.Src)
}

func (f *Framebuffer) StrokeRect(x, y, w, h float64, c Color) {
	r := rectFromFloats(x, y, w, h, f)
	if r.Empty() {
		return
	}
	if r.Dx() < 1 || r.Dy() < 1 {
		return
	}
	draw.Draw(f.rgba, image.Rect(r.Min.X, r.Min.Y, r.Max.X, r.Min.Y+1), image.NewUniform(toRGBA(c)), image.Point{}, draw.Src)
	draw.Draw(f.rgba, image.Rect(r.Min.X, r.Max.Y-1, r.Max.X, r.Max.Y), image.NewUniform(toRGBA(c)), image.Point{}, draw.Src)
	draw.Draw(f.rgba, image.Rect(r.Min.X, r.Min.Y, r.Min.X+1, r.Max.Y), image.NewUniform(toRGBA(c)), image.Point{}, draw.Src)
	draw.Draw(f.rgba, image.Rect(r.Max.X-1, r.Min.Y, r.Max.X, r.Max.Y), image.NewUniform(toRGBA(c)), image.Point{}, draw.Src)
}

func (f *Framebuffer) DrawImage(dstX, dstY float64, src image.Image, srcX, srcY, srcW, srcH int) {
	sr := src.Bounds()
	if srcX < sr.Min.X {
		srcX = sr.Min.X
	}
	if srcY < sr.Min.Y {
		srcY = sr.Min.Y
	}
	if srcX+srcW > sr.Max.X {
		srcW = sr.Max.X - srcX
	}
	if srcY+srcH > sr.Max.Y {
		srcH = sr.Max.Y - srcY
	}
	if srcW <= 0 || srcH <= 0 {
		return
	}
	dx0 := int(math.Floor(dstX))
	dy0 := int(math.Floor(dstY))
	if dx0 < 0 {
		srcX -= dx0
		srcW += dx0
		dx0 = 0
	}
	if dy0 < 0 {
		srcY -= dy0
		srcH += dy0
		dy0 = 0
	}
	if dx0+srcW > f.width {
		srcW = f.width - dx0
	}
	if dy0+srcH > f.height {
		srcH = f.height - dy0
	}
	if srcW <= 0 || srcH <= 0 {
		return
	}
	for dy := 0; dy < srcH; dy++ {
		for dx := 0; dx < srcW; dx++ {
			f.blend(dx0+dx, dy0+dy, src.At(srcX+dx, srcY+dy))
		}
	}
}

func (f *Framebuffer) blend(x, y int, c color.Color) {
	if x < 0 || y < 0 || x >= f.width || y >= f.height {
		return
	}
	sc, sg, sb, sa := c.RGBA()
	if sa == 0 {
		return
	}
	i := (y*f.width + x) * 4
	da := uint32(f.rgba.Pix[i+3]) * 0x101
	if da == 0xffff && sa == 0xffff {
		f.rgba.Pix[i] = uint8(sc >> 8)
		f.rgba.Pix[i+1] = uint8(sg >> 8)
		f.rgba.Pix[i+2] = uint8(sb >> 8)
		f.rgba.Pix[i+3] = 255
		return
	}
	o := 0xffff - sa
	dr := uint32(f.rgba.Pix[i]) * 0x101
	dg := uint32(f.rgba.Pix[i+1]) * 0x101
	db := uint32(f.rgba.Pix[i+2]) * 0x101
	oa := da*o/0xffff + sa
	f.rgba.Pix[i] = uint8((dr*o/0xffff + sc) >> 8)
	f.rgba.Pix[i+1] = uint8((dg*o/0xffff + sg) >> 8)
	f.rgba.Pix[i+2] = uint8((db*o/0xffff + sb) >> 8)
	f.rgba.Pix[i+3] = uint8(oa >> 8)
}

func rectFromFloats(x, y, w, h float64, f *Framebuffer) image.Rectangle {
	x0 := int(math.Floor(x))
	y0 := int(math.Floor(y))
	x1 := int(math.Ceil(x + w))
	y1 := int(math.Ceil(y + h))
	if x0 < 0 {
		x0 = 0
	}
	if y0 < 0 {
		y0 = 0
	}
	if x1 > f.width {
		x1 = f.width
	}
	if y1 > f.height {
		y1 = f.height
	}
	if x1 <= x0 || y1 <= y0 {
		return image.Rectangle{}
	}
	return image.Rect(x0, y0, x1, y1)
}

func toRGBA(c Color) color.RGBA {
	r := uint32(c.R) * uint32(c.A) / 255
	g := uint32(c.G) * uint32(c.A) / 255
	b := uint32(c.B) * uint32(c.A) / 255
	return color.RGBA{R: uint8(r), G: uint8(g), B: uint8(b), A: c.A}
}
