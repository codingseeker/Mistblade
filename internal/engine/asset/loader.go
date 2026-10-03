package asset

import (
	"fmt"
	"image"
	_ "image/png"
	"io/fs"
	"log/slog"
)

type Loader interface {
	Load(a Asset) (image.Image, error)
}

type FileLoader struct {
	Root   fs.FS
	Logger *slog.Logger
}

func NewFileLoader(root fs.FS, logger *slog.Logger) *FileLoader {
	l := logger
	if l == nil {
		l = slog.Default()
	}
	return &FileLoader{Root: root, Logger: l}
}

func (l *FileLoader) Load(a Asset) (image.Image, error) {
	if !a.Valid() {
		return nil, fmt.Errorf("asset: invalid asset %q", a.ID)
	}
	f, err := l.Root.Open(a.Source)
	if err != nil {
		return nil, fmt.Errorf("asset: open %s: %w", a.Source, err)
	}
	defer f.Close()
	img, _, err := image.Decode(f)
	if err != nil {
		return nil, fmt.Errorf("asset: decode %s: %w", a.Source, err)
	}
	l.Logger.Debug("asset decoded", "id", a.ID, "source", a.Source, "width", img.Bounds().Dx(), "height", img.Bounds().Dy())
	return img, nil
}
