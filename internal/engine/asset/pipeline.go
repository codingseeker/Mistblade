package asset

import (
	"fmt"
	"log/slog"
)

type Pipeline struct {
	registry Registry
	loader   Loader
	cache    Cache
	log      *slog.Logger
}

func NewPipeline(reg Registry, load Loader, cache Cache, logger *slog.Logger) *Pipeline {
	l := logger
	if l == nil {
		l = slog.Default()
	}
	return &Pipeline{registry: reg, loader: load, cache: cache, log: l}
}

func (p *Pipeline) Registry() Registry { return p.registry }

func (p *Pipeline) Acquire(id ID) (any, error) {
	a, err := p.registry.Lookup(id)
	if err != nil {
		return nil, err
	}
	if v, ok := p.cache.Get(id); ok {
		return v, nil
	}
	img, err := p.loader.Load(a)
	if err != nil {
		return nil, fmt.Errorf("asset: load %s: %w", id, err)
	}
	bytes := img.Bounds().Dx() * img.Bounds().Dy()
	p.cache.Put(id, img, bytes)
	p.log.Debug("asset cached", "id", id, "bytes", bytes)
	return img, nil
}

func (p *Pipeline) Invalidate(id ID) {
	p.cache.Drop(id)
}

func (p *Pipeline) Flush() {
	p.cache.Clear()
}

func (p *Pipeline) Stats() CacheStats {
	return p.cache.Stats()
}
