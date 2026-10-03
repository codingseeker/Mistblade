package asset

import (
	"fmt"
	"sort"
	"sync"
)

type Registry interface {
	Register(a Asset) error
	RegisterAll(assets []Asset) error
	Get(id ID) (Asset, bool)
	Lookup(id ID) (Asset, error)
	ByKind(k Kind) []Asset
	Kinds() []Kind
	Count() int
	Remove(id ID) bool
}

type MapRegistry struct {
	mu     sync.RWMutex
	assets map[ID]Asset
}

func NewRegistry() *MapRegistry {
	return &MapRegistry{assets: make(map[ID]Asset)}
}

func (r *MapRegistry) Register(a Asset) error {
	if !a.Valid() {
		return fmt.Errorf("asset: invalid asset %q", a.ID)
	}
	r.mu.Lock()
	defer r.mu.Unlock()
	if _, exists := r.assets[a.ID]; exists {
		return fmt.Errorf("asset: %s already registered", a.ID)
	}
	r.assets[a.ID] = a
	return nil
}

func (r *MapRegistry) RegisterAll(as []Asset) error {
	for _, a := range as {
		if err := r.Register(a); err != nil {
			return err
		}
	}
	return nil
}

func (r *MapRegistry) Get(id ID) (Asset, bool) {
	r.mu.RLock()
	defer r.mu.RUnlock()
	a, ok := r.assets[id]
	return a, ok
}

func (r *MapRegistry) Lookup(id ID) (Asset, error) {
	a, ok := r.Get(id)
	if !ok {
		return Asset{}, fmt.Errorf("asset: unknown id %q", id)
	}
	return a, nil
}

func (r *MapRegistry) ByKind(k Kind) []Asset {
	r.mu.RLock()
	defer r.mu.RUnlock()
	var out []Asset
	for _, a := range r.assets {
		if a.Kind == k {
			out = append(out, a)
		}
	}
	sort.Slice(out, func(i, j int) bool { return out[i].ID < out[j].ID })
	return out
}

func (r *MapRegistry) Kinds() []Kind {
	r.mu.RLock()
	defer r.mu.RUnlock()
	seen := make(map[Kind]bool)
	for _, a := range r.assets {
		seen[a.Kind] = true
	}
	var out []Kind
	for _, k := range AllKinds {
		if seen[k] {
			out = append(out, k)
		}
	}
	return out
}

func (r *MapRegistry) Count() int {
	r.mu.RLock()
	defer r.mu.RUnlock()
	return len(r.assets)
}

func (r *MapRegistry) Remove(id ID) bool {
	r.mu.Lock()
	defer r.mu.Unlock()
	if _, ok := r.assets[id]; !ok {
		return false
	}
	delete(r.assets, id)
	return true
}
