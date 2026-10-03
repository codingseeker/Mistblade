package world

import (
	"fmt"
	"math"

	"gem/internal/engine/eid"
	"gem/internal/engine/event"
	"gem/internal/game/collision"
)

type World struct {
	Regions            map[eid.ID]*Region
	Entities           map[eid.ID]*Entity
	Obstacles          map[eid.ID]*Obstacle
	Interactables      map[eid.ID]*Interactable
	NextRegionID       eid.Generator
	NextEntityID       eid.Generator
	NextObstacleID     eid.Generator
	NextInteractableID eid.Generator

	bus     *event.Bus
	systems []System
}

type EntityCreated struct {
	ID     eid.ID
	Region eid.ID
	X      float64
	Y      float64
}

type EntityDestroyed struct {
	ID     eid.ID
	Region eid.ID
}

type RegionTransitioned struct {
	Entity eid.ID
	From   eid.ID
	To     eid.ID
}

type Interacted struct {
	Entity       eid.ID
	Interactable eid.ID
	Region       eid.ID
	X            float64
	Y            float64
}

type Obstacle struct {
	ID     eid.ID
	Region eid.ID
	X      float64
	Y      float64
	W      float64
	H      float64
}

type Interactable struct {
	ID     eid.ID
	Region eid.ID
	Name   string
	X      float64
	Y      float64
	Radius float64
}

type System interface {
	Update(w *World, dt float64) error
}

func New() *World {
	return &World{
		Regions:            map[eid.ID]*Region{},
		Entities:           map[eid.ID]*Entity{},
		Obstacles:          map[eid.ID]*Obstacle{},
		Interactables:      map[eid.ID]*Interactable{},
		NextRegionID:       *eid.NewGenerator(),
		NextEntityID:       *eid.NewGenerator(),
		NextObstacleID:     *eid.NewGenerator(),
		NextInteractableID: *eid.NewGenerator(),
	}
}

func (w *World) CreateRegion(name string) *Region {
	id := w.NextRegionID.Generate()
	r := &Region{ID: id, Name: name}
	w.Regions[id] = r
	return r
}

func (w *World) Region(id eid.ID) (*Region, bool) {
	r, ok := w.Regions[id]
	return r, ok
}

func (w *World) CreateEntity(regionID eid.ID, x, y float64) (eid.ID, error) {
	if _, ok := w.Regions[regionID]; !ok {
		return 0, fmt.Errorf("world: region %d not found", regionID)
	}
	id := w.NextEntityID.Generate()
	w.Entities[id] = &Entity{ID: id, Region: regionID, Spatial: Spatial{X: x, Y: y}}
	w.Regions[regionID].Entities = append(w.Regions[regionID].Entities, id)
	w.events().Emit(EntityCreated{ID: id, Region: regionID, X: x, Y: y})
	return id, nil
}

func (w *World) Entity(id eid.ID) (*Entity, bool) {
	e, ok := w.Entities[id]
	return e, ok
}

func (w *World) Exists(id eid.ID) bool {
	_, ok := w.Entities[id]
	return ok
}

func (w *World) EntitiesIn(regionID eid.ID) ([]eid.ID, bool) {
	r, ok := w.Regions[regionID]
	if !ok {
		return nil, false
	}
	return r.Entities, true
}

func (w *World) MoveEntity(id, regionID eid.ID) error {
	e, ok := w.Entities[id]
	if !ok {
		return fmt.Errorf("world: entity %d not found", id)
	}
	to, ok := w.Regions[regionID]
	if !ok {
		return fmt.Errorf("world: region %d not found", regionID)
	}
	if e.Region == regionID {
		return nil
	}
	src, ok := w.Regions[e.Region]
	if !ok || !containsID(src.Connections, regionID) {
		return fmt.Errorf("world: region %d not connected to region %d", e.Region, regionID)
	}
	src.Entities = removeID(src.Entities, id)
	to.Entities = append(to.Entities, id)
	from := e.Region
	e.Region = regionID
	w.events().Emit(RegionTransitioned{Entity: id, From: from, To: regionID})
	return nil
}

func (w *World) RemoveEntity(id eid.ID) error {
	e, ok := w.Entities[id]
	if !ok {
		return fmt.Errorf("world: entity %d not found", id)
	}
	if r, ok := w.Regions[e.Region]; ok {
		r.Entities = removeID(r.Entities, id)
	}
	delete(w.Entities, id)
	w.events().Emit(EntityDestroyed{ID: id, Region: e.Region})
	return nil
}

func (w *World) SetEntityPosition(id eid.ID, x, y float64) error {
	e, ok := w.Entities[id]
	if !ok {
		return fmt.Errorf("world: entity %d not found", id)
	}
	e.Spatial.X = x
	e.Spatial.Y = y
	return nil
}

func (w *World) ConnectRegions(a, b eid.ID) error {
	ra, ok := w.Regions[a]
	if !ok {
		return fmt.Errorf("world: region %d not found", a)
	}
	rb, ok := w.Regions[b]
	if !ok {
		return fmt.Errorf("world: region %d not found", b)
	}
	if a == b {
		return fmt.Errorf("world: cannot connect region %d to itself", a)
	}
	if !containsID(ra.Connections, b) {
		ra.Connections = append(ra.Connections, b)
	}
	if !containsID(rb.Connections, a) {
		rb.Connections = append(rb.Connections, a)
	}
	return nil
}

func (w *World) CreateObstacle(regionID eid.ID, x, y, wd, ht float64) (*Obstacle, error) {
	if _, ok := w.Regions[regionID]; !ok {
		return nil, fmt.Errorf("world: region %d not found", regionID)
	}
	if wd <= 0 || ht <= 0 {
		return nil, fmt.Errorf("world: obstacle width and height must be positive")
	}
	id := w.NextObstacleID.Generate()
	o := &Obstacle{ID: id, Region: regionID, X: x, Y: y, W: wd, H: ht}
	w.Obstacles[id] = o
	return o, nil
}

func (w *World) Obstacle(id eid.ID) (*Obstacle, bool) {
	o, ok := w.Obstacles[id]
	return o, ok
}

func (w *World) CanOccupy(regionID eid.ID, cx, cy, wd, ht float64) bool {
	probe := collision.AABB{X: cx - wd/2, Y: cy - ht/2, W: wd, H: ht}
	for _, o := range w.Obstacles {
		if o.Region != regionID {
			continue
		}
		if probe.Overlaps(collision.AABB{X: o.X, Y: o.Y, W: o.W, H: o.H}) {
			return false
		}
	}
	return true
}

func (w *World) CreateInteractable(regionID eid.ID, name string, x, y, radius float64) (*Interactable, error) {
	if _, ok := w.Regions[regionID]; !ok {
		return nil, fmt.Errorf("world: region %d not found", regionID)
	}
	if radius <= 0 {
		return nil, fmt.Errorf("world: interactable radius must be positive")
	}
	id := w.NextInteractableID.Generate()
	it := &Interactable{ID: id, Region: regionID, Name: name, X: x, Y: y, Radius: radius}
	w.Interactables[id] = it
	return it, nil
}

func (w *World) Interactable(id eid.ID) (*Interactable, bool) {
	it, ok := w.Interactables[id]
	return it, ok
}

func (w *World) NearestInteractable(regionID eid.ID, x, y float64) (*Interactable, float64, bool) {
	var best *Interactable
	var bestDist float64
	for _, it := range w.Interactables {
		if it.Region != regionID {
			continue
		}
		dx := it.X - x
		dy := it.Y - y
		d2 := dx*dx + dy*dy
		if d2 > it.Radius*it.Radius {
			continue
		}
		if best == nil || d2 < (best.X-x)*(best.X-x)+(best.Y-y)*(best.Y-y) {
			bestDist = math.Sqrt(d2)
			best = it
		}
	}
	return best, bestDist, best != nil
}

func (w *World) Interact(from, target eid.ID) error {
	f, ok := w.Entities[from]
	if !ok {
		return fmt.Errorf("world: entity %d not found", from)
	}
	it, ok := w.Interactables[target]
	if !ok {
		return fmt.Errorf("world: interactable %d not found", target)
	}
	if f.Region != it.Region {
		return fmt.Errorf("world: entity in region %d, interactable in region %d", f.Region, it.Region)
	}
	dx := f.Spatial.X - it.X
	dy := f.Spatial.Y - it.Y
	if dx*dx+dy*dy > it.Radius*it.Radius {
		return fmt.Errorf("world: interactable %d out of range", target)
	}
	w.events().Emit(Interacted{Entity: from, Interactable: target, Region: it.Region, X: it.X, Y: it.Y})
	return nil
}

func (w *World) AddSystem(s System) {
	w.systems = append(w.systems, s)
}

func (w *World) Update(dt float64) error {
	for _, s := range w.systems {
		if err := s.Update(w, dt); err != nil {
			return err
		}
	}
	return nil
}

func (w *World) EntityEvents() *event.Bus {
	return w.events()
}

func (w *World) events() *event.Bus {
	if w.bus == nil {
		w.bus = event.New()
	}
	return w.bus
}

func removeID(list []eid.ID, id eid.ID) []eid.ID {
	out := list[:0]
	for _, v := range list {
		if v != id {
			out = append(out, v)
		}
	}
	return out
}

func containsID(list []eid.ID, id eid.ID) bool {
	for _, v := range list {
		if v == id {
			return true
		}
	}
	return false
}
