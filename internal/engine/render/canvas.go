package render

import "image"

type Color struct {
	R, G, B, A uint8
}

type Canvas interface {
	Width() int
	Height() int
	Fill(c Color)
	FillRect(x, y, w, h float64, c Color)
	StrokeRect(x, y, w, h float64, c Color)
	DrawImage(dstX, dstY float64, src image.Image, srcX, srcY, srcW, srcH int)
}
