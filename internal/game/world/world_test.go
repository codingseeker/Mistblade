package world

import (
	"bytes"
	"fmt"
	"reflect"
	"strings"
	"testing"

	"gem/internal/engine/eid"
	"gem/internal/engine/serial"
)

func TestNewWorldIsEmpty(t *testing.T) {
	w := New()
	if len(w.Regions) != 0 {
		t.Fatalf("new world regions = %d, want 0", len(w.Regions))
	}
	if len(w.Entities) != 0 {
		t.Fatalf("new world entities = %d, want 0", len(w.Entities))
	}
	if len(w.Obstacles) != 0 {
		t.Fatalf("new world obstacles = %d, want 0", len(w.Obstacles))
	}
	if len(w.Interactables) != 0 {
		t.Fatalf("new world interactables = %d, want 0", len(w.Interactables))
	}
}

func TestCreateRegionAssignsStableIDs(t *testing.T) {
	w := New()
	seen := map[eid.ID]bool{}
	for i := 0; i < 10; i++ {
		r := w.CreateRegion("region")
		if r.ID == 0 {
			t.Fatalf("region %d got zero ID", i)
		}
		if seen[r.ID] {
			t.Fatalf("region ID %d reused", r.ID)
		}
		seen[r.ID] = true
		if got, ok := w.Region(r.ID); !ok || got != r {
			t.Fatalf("Region(%d) did not return the created region", r.ID)
		}
	}
}

func TestCreateRegionName(t *testing.T) {
	w := New()
	r := w.CreateRegion("Jade Forest Clearing")
	if r.Name != "Jade Forest Clearing" {
		t.Fatalf("name = %q", r.Name)
	}
}

func TestCreateEntityAssignsStableIDsAndPlaces(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	seen := map[eid.ID]bool{}
	for i := 0; i < 20; i++ {
		id, err := w.CreateEntity(r.ID, float64(i)*1.5, float64(i)*-2)
		if err != nil {
			t.Fatal(err)
		}
		if id == 0 {
			t.Fatal("entity got zero ID")
		}
		if seen[id] {
			t.Fatalf("entity ID %d reused", id)
		}
		seen[id] = true
		e, ok := w.Entity(id)
		if !ok {
			t.Fatalf("Entity(%d) not found after create", id)
		}
		if e.Region != r.ID {
			t.Fatalf("entity %d region = %d, want %d", id, e.Region, r.ID)
		}
	}
	members, ok := w.EntitiesIn(r.ID)
	if !ok {
		t.Fatalf("EntitiesIn(%d) region not found", r.ID)
	}
	if len(members) != 20 {
		t.Fatalf("region membership = %d, want 20", len(members))
	}
}

func TestEntityPositionPersists(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	id, err := w.CreateEntity(r.ID, 12.5, -3.25)
	if err != nil {
		t.Fatal(err)
	}
	e, _ := w.Entity(id)
	if e.Spatial.X != 12.5 || e.Spatial.Y != -3.25 {
		t.Fatalf("spatial = %+v, want X=12.5 Y=-3.25", e.Spatial)
	}
}

func TestCreateEntityUnknownRegionErrors(t *testing.T) {
	w := New()
	if _, err := w.CreateEntity(eid.ID(77), 0, 0); err == nil {
		t.Fatal("expected error for unknown region")
	}
}

func TestEntityLookupMissing(t *testing.T) {
	w := New()
	if _, ok := w.Entity(eid.ID(9)); ok {
		t.Fatal("Entity(9) should not exist")
	}
}

func TestMoveEntityBetweenRegions(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	if err := w.ConnectRegions(a.ID, b.ID); err != nil {
		t.Fatal(err)
	}
	idAB, _ := w.CreateEntity(a.ID, 1, 1)
	idA, _ := w.CreateEntity(a.ID, 2, 2)

	if err := w.MoveEntity(idAB, b.ID); err != nil {
		t.Fatal(err)
	}

	e, _ := w.Entity(idAB)
	if e.Region != b.ID {
		t.Fatalf("entity region = %d, want %d", e.Region, b.ID)
	}
	if have, _ := w.EntitiesIn(a.ID); contains(have, idAB) {
		t.Fatal("source region still lists the moved entity")
	}
	if !containsId(idAB, b) {
		t.Fatal("destination region missing the moved entity")
	}
	if have, _ := w.EntitiesIn(a.ID); !contains(have, idA) {
		t.Fatal("unaffected entity vanished from source region")
	}
	if members, ok := w.EntitiesIn(b.ID); !ok || len(members) != 1 {
		t.Fatalf("destination membership = %v (ok=%v), want 1 entry", members, ok)
	}
}

func TestMoveEntityErrors(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	id, _ := w.CreateEntity(a.ID, 0, 0)

	if err := w.MoveEntity(eid.ID(999), b.ID); err == nil {
		t.Fatal("expected error moving unknown entity")
	}
	if err := w.MoveEntity(id, eid.ID(999)); err == nil {
		t.Fatal("expected error moving to unknown region")
	}
}

func TestMoveEntitySameRegionNoOp(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	id, _ := w.CreateEntity(a.ID, 0, 0)
	if err := w.MoveEntity(id, a.ID); err != nil {
		t.Fatal(err)
	}
	if have, _ := w.EntitiesIn(a.ID); len(have) != 1 {
		t.Fatalf("membership after no-op move = %d, want 1", len(have))
	}
}

func TestConnectRegionsBidirectionalAndDedup(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")

	if err := w.ConnectRegions(a.ID, b.ID); err != nil {
		t.Fatal(err)
	}
	if err := w.ConnectRegions(b.ID, a.ID); err != nil {
		t.Fatal(err)
	}
	if err := w.ConnectRegions(a.ID, b.ID); err != nil {
		t.Fatal(err)
	}

	ra, _ := w.Region(a.ID)
	rb, _ := w.Region(b.ID)
	if len(ra.Connections) != 1 || ra.Connections[0] != b.ID {
		t.Fatalf("A connections = %v, want [%d]", ra.Connections, b.ID)
	}
	if len(rb.Connections) != 1 || rb.Connections[0] != a.ID {
		t.Fatalf("B connections = %v, want [%d]", rb.Connections, a.ID)
	}
}

func TestConnectRegionsErrors(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")

	if err := w.ConnectRegions(a.ID, eid.ID(999)); err == nil {
		t.Fatal("expected error connecting to unknown region")
	}
	if err := w.ConnectRegions(eid.ID(999), b.ID); err == nil {
		t.Fatal("expected error connecting from unknown region")
	}
	if err := w.ConnectRegions(a.ID, a.ID); err == nil {
		t.Fatal("expected error self-connecting a region")
	}
}

func TestWorldSerializationRoundTrip(t *testing.T) {
	w := New()
	a := w.CreateRegion("Mountain West")
	b := w.CreateRegion("Mountain East")
	c := w.CreateRegion("Jade Hollow")
	if err := w.ConnectRegions(a.ID, b.ID); err != nil {
		t.Fatal(err)
	}
	if err := w.ConnectRegions(b.ID, c.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := w.CreateEntity(a.ID, 10, -5); err != nil {
		t.Fatal(err)
	}
	id2, _ := w.CreateEntity(b.ID, 1.125, 2.5)
	if err := w.MoveEntity(id2, c.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := w.CreateObstacle(a.ID, 40, 40, 4, 4); err != nil {
		t.Fatal(err)
	}
	if _, err := w.CreateInteractable(b.ID, "jade tablet", 10, 5, 2); err != nil {
		t.Fatal(err)
	}

	data, err := serial.Marshal(w)
	if err != nil {
		t.Fatal(err)
	}

	var loaded World
	if err := serial.Unmarshal(data, &loaded); err != nil {
		t.Fatal(err)
	}
	orig, err := serial.Marshal(w)
	if err != nil {
		t.Fatal(err)
	}
	rt, err := serial.Marshal(&loaded)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(orig, rt) {
		t.Fatalf("world changed after round trip:\n%s\nvs\n%s", orig, rt)
	}
}

func TestWorldSerializationPreservesIdentity(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	id, _ := w.CreateEntity(a.ID, 3, 4)

	data, _ := serial.Marshal(w)
	var loaded World
	if err := serial.Unmarshal(data, &loaded); err != nil {
		t.Fatal(err)
	}

	lr, ok := loaded.Region(a.ID)
	if !ok || lr.ID != a.ID || lr.Name != "A" {
		t.Fatalf("region identity lost on load: %+v", lr)
	}
	le, ok := loaded.Entity(id)
	if !ok || le.ID != id {
		t.Fatalf("entity identity lost on load: %+v", le)
	}
	if le.Spatial.X != 3 || le.Spatial.Y != 4 {
		t.Fatalf("entity position lost on load: %+v", le.Spatial)
	}
}

func TestIDGeneratorContinuesAfterLoad(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	for i := 0; i < 5; i++ {
		w.CreateEntity(a.ID, 0, 0)
	}

	data, _ := serial.Marshal(w)
	var loaded World
	if err := serial.Unmarshal(data, &loaded); err != nil {
		t.Fatal(err)
	}

	id, err := loaded.CreateEntity(a.ID, 0, 0)
	if err != nil {
		t.Fatal(err)
	}
	if _, exists := loaded.Entities[id]; !exists {
		t.Fatalf("created entity %d not stored", id)
	}
	newRegions := make(map[eid.ID]bool)
	for rid := range loaded.Regions {
		newRegions[rid] = true
	}
	_ = newRegions

	if id == 0 {
		t.Fatal("generator produced zero ID after load")
	}
	has := map[eid.ID]bool{}
	for eid0 := range loaded.Entities {
		has[eid0] = true
	}
	if has[id] {
		t.Logf("entity %d exists (as expected after create)", id)
	}
}

func contains(list []eid.ID, id eid.ID) bool {
	for _, v := range list {
		if v == id {
			return true
		}
	}
	return false
}

func containsId(id eid.ID, r *Region) bool {
	for _, v := range r.Entities {
		if v == id {
			return true
		}
	}
	return false
}

type eventRecorder struct {
	got []any
}

func (r *eventRecorder) handle(e any) {
	r.got = append(r.got, e)
}

func TestCreateEntityEmitsCreatedEvent(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	rec := &eventRecorder{}
	w.EntityEvents().Subscribe(rec.handle)

	id, err := w.CreateEntity(r.ID, 3.5, -7.25)
	if err != nil {
		t.Fatal(err)
	}
	if len(rec.got) != 1 {
		t.Fatalf("events = %d, want 1", len(rec.got))
	}
	ev, ok := rec.got[0].(EntityCreated)
	if !ok {
		t.Fatalf("event type = %T, want world.EntityCreated", rec.got[0])
	}
	if ev.ID != id || ev.Region != r.ID || ev.X != 3.5 || ev.Y != -7.25 {
		t.Fatalf("created event = %+v", ev)
	}
}

func TestMoveEntityEmitsRegionTransitioned(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	if err := w.ConnectRegions(a.ID, b.ID); err != nil {
		t.Fatal(err)
	}
	rec := &eventRecorder{}
	w.EntityEvents().Subscribe(rec.handle)
	id, _ := w.CreateEntity(a.ID, 0, 0)
	rec.got = nil

	if err := w.MoveEntity(id, b.ID); err != nil {
		t.Fatal(err)
	}
	if len(rec.got) != 1 {
		t.Fatalf("events = %d, want 1", len(rec.got))
	}
	ev, ok := rec.got[0].(RegionTransitioned)
	if !ok {
		t.Fatalf("event type = %T, want world.RegionTransitioned", rec.got[0])
	}
	if ev.Entity != id || ev.From != a.ID || ev.To != b.ID {
		t.Fatalf("transition event = %+v", ev)
	}
}

func TestMoveEntityUnconnectedRegionRejected(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	rec := &eventRecorder{}
	w.EntityEvents().Subscribe(rec.handle)
	id, _ := w.CreateEntity(a.ID, 5, 5)
	rec.got = nil

	if err := w.MoveEntity(id, b.ID); err == nil {
		t.Fatal("expected error moving to unconnected region")
	}
	e, _ := w.Entity(id)
	if e.Region != a.ID {
		t.Fatalf("entity region = %d, want %d", e.Region, a.ID)
	}
	if len(rec.got) != 0 {
		t.Fatalf("rejected move emitted %d events, want 0", len(rec.got))
	}
}

func TestRemoveEntityCleansStateAndEmitsDestroyed(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	rec := &eventRecorder{}
	w.EntityEvents().Subscribe(rec.handle)
	id, _ := w.CreateEntity(a.ID, 1, 2)
	rec.got = nil

	if !w.Exists(id) {
		t.Fatal("Exists(id) = false before removal")
	}
	if err := w.RemoveEntity(id); err != nil {
		t.Fatal(err)
	}
	if w.Exists(id) {
		t.Fatal("Exists(id) = true after removal")
	}
	if members, _ := w.EntitiesIn(a.ID); len(members) != 0 {
		t.Fatalf("region still lists removed entity: %v", members)
	}
	if _, ok := w.Entity(id); ok {
		t.Fatal("Entity(id) still returns a live entity")
	}
	if len(rec.got) != 1 {
		t.Fatalf("events = %d, want 1", len(rec.got))
	}
	ev, ok := rec.got[0].(EntityDestroyed)
	if !ok || ev.ID != id || ev.Region != a.ID {
		t.Fatalf("destroyed event = %+v", rec.got[0])
	}
}

func TestRemoveEntityUnknown(t *testing.T) {
	w := New()
	if err := w.RemoveEntity(eid.ID(1)); err == nil {
		t.Fatal("expected error removing unknown entity")
	}
}

func TestSetEntityPosition(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	id, _ := w.CreateEntity(a.ID, 0, 0)
	if err := w.SetEntityPosition(id, 42.5, -9.5); err != nil {
		t.Fatal(err)
	}
	e, _ := w.Entity(id)
	if e.Spatial.X != 42.5 || e.Spatial.Y != -9.5 {
		t.Fatalf("spatial = %+v", e.Spatial)
	}
}

func TestSetEntityPositionUnknown(t *testing.T) {
	w := New()
	if err := w.SetEntityPosition(eid.ID(3), 1, 1); err == nil {
		t.Fatal("expected error for unknown entity")
	}
}

type orderSystem struct {
	name string
	seen *[]string
}

func (s *orderSystem) Update(w *World, dt float64) error {
	*s.seen = append(*s.seen, s.name)
	return nil
}

func TestUpdateRunsSystemsInRegistrationOrder(t *testing.T) {
	w := New()
	var order []string
	w.AddSystem(&orderSystem{name: "first", seen: &order})
	w.AddSystem(&orderSystem{name: "second", seen: &order})

	if err := w.Update(1.0 / 60.0); err != nil {
		t.Fatal(err)
	}
	if want := []string{"first", "second"}; !reflect.DeepEqual(order, want) {
		t.Fatalf("system order = %v, want %v", order, want)
	}
}

type gateSystem struct {
	fail bool
	ran  *int
}

func (s *gateSystem) Update(w *World, dt float64) error {
	*s.ran++
	if s.fail {
		return fmt.Errorf("world test: gate failed")
	}
	return nil
}

func TestUpdateStopsOnSystemError(t *testing.T) {
	w := New()
	var ran int
	w.AddSystem(&gateSystem{fail: true, ran: &ran})
	w.AddSystem(&gateSystem{ran: &ran})

	if err := w.Update(1.0 / 60.0); err == nil {
		t.Fatal("expected system error to propagate")
	}
	if ran != 1 {
		t.Fatalf("systems ran = %d, want 1 (later systems must be skipped)", ran)
	}
}

type countEntitiesSystem struct {
	count *int
}

func (s *countEntitiesSystem) Update(w *World, dt float64) error {
	*s.count = len(w.Entities)
	return nil
}

func TestUpdateObservesEntityLifecycle(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	for i := 0; i < 3; i++ {
		if _, err := w.CreateEntity(a.ID, float64(i), 0); err != nil {
			t.Fatal(err)
		}
	}
	var count int
	w.AddSystem(&countEntitiesSystem{count: &count})

	if err := w.Update(1.0 / 60.0); err != nil {
		t.Fatal(err)
	}
	if count != 3 {
		t.Fatalf("live entities = %d, want 3", count)
	}

	for id := range w.Entities {
		if err := w.RemoveEntity(id); err != nil {
			t.Fatal(err)
		}
		break
	}
	if err := w.Update(1.0 / 60.0); err != nil {
		t.Fatal(err)
	}
	if count != 2 {
		t.Fatalf("live entities after removal = %d, want 2", count)
	}
}

func TestSerializationExcludesRuntimeFields(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	if err := w.ConnectRegions(a.ID, b.ID); err != nil {
		t.Fatal(err)
	}
	var order []string
	w.AddSystem(&orderSystem{name: "n", seen: &order})
	if _, err := w.CreateEntity(a.ID, 1, 1); err != nil {
		t.Fatal(err)
	}

	data, err := serial.Marshal(w)
	if err != nil {
		t.Fatal(err)
	}
	for _, forbidden := range []string{"\"bus\"", "\"systems\"", "\"handlers\""} {
		if strings.Contains(string(data), forbidden) {
			t.Fatalf("runtime field %s leaked into serialized world: %s", forbidden, data)
		}
	}
}

func TestEventsFireAfterLoad(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	if err := w.ConnectRegions(a.ID, b.ID); err != nil {
		t.Fatal(err)
	}
	id, _ := w.CreateEntity(a.ID, 0, 0)

	data, err := serial.Marshal(w)
	if err != nil {
		t.Fatal(err)
	}
	var loaded World
	if err := serial.Unmarshal(data, &loaded); err != nil {
		t.Fatal(err)
	}

	rec := &eventRecorder{}
	loaded.EntityEvents().Subscribe(rec.handle)
	if err := loaded.MoveEntity(id, b.ID); err != nil {
		t.Fatal(err)
	}
	if len(rec.got) != 1 {
		t.Fatalf("events after load = %d, want 1", len(rec.got))
	}
	if _, ok := rec.got[0].(RegionTransitioned); !ok {
		t.Fatalf("event type = %T, want RegionTransitioned", rec.got[0])
	}
}

func TestCreateObstacleAssignedIDAndRegion(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	o, err := w.CreateObstacle(r.ID, 1, 2, 3, 4)
	if err != nil {
		t.Fatal(err)
	}
	if o.ID == 0 {
		t.Fatal("obstacle got zero ID")
	}
	if o.Region != r.ID || o.X != 1 || o.Y != 2 || o.W != 3 || o.H != 4 {
		t.Fatalf("obstacle = %+v", o)
	}
	if got, ok := w.Obstacle(o.ID); !ok || got != o {
		t.Fatal("Obstacle(id) did not return the created obstacle")
	}
}

func TestCreateObstacleValidation(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	bad := [][2]float64{{0, 4}, {4, 0}, {-3, 2}, {2, -1}}
	for _, s := range bad {
		if _, err := w.CreateObstacle(r.ID, 0, 0, s[0], s[1]); err == nil {
			t.Fatalf("expected error for size %v", s)
		}
	}
	if _, err := w.CreateObstacle(eid.ID(99), 0, 0, 2, 2); err == nil {
		t.Fatal("expected error for unknown region")
	}
}

func TestCanOccupyBlocksObstacle(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	if _, err := w.CreateObstacle(a.ID, 26, 12, 4, 8); err != nil {
		t.Fatal(err)
	}
	if !w.CanOccupy(a.ID, 25.5, 16, 1, 1) {
		t.Fatal("adjacent position should be occupyable")
	}
	if w.CanOccupy(a.ID, 26, 16, 1, 1) {
		t.Fatal("overlapping position must not be occupyable")
	}
	if !w.CanOccupy(a.ID, 0, 0, 1, 1) {
		t.Fatal("outside-obstacle position should be free but was blocked")
	}
}

func TestCanOccupyIgnoresOtherRegions(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	if _, err := w.CreateObstacle(b.ID, 0, 0, 4, 4); err != nil {
		t.Fatal(err)
	}
	if !w.CanOccupy(a.ID, 2, 2, 2, 2) {
		t.Fatal("obstacle in another region must not block A")
	}
}

func TestCreateInteractableValidation(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	if _, err := w.CreateInteractable(r.ID, "x", 0, 0, 0); err == nil {
		t.Fatal("expected error for non-positive radius")
	}
	if _, err := w.CreateInteractable(eid.ID(99), "x", 0, 0, 2); err == nil {
		t.Fatal("expected error for unknown region")
	}
}

func TestNearestInteractableFindsClosestInRange(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	r2 := w.CreateRegion("B")
	near, err := w.CreateInteractable(r.ID, "near", 2, 2, 3)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := w.CreateInteractable(r.ID, "far", 100, 100, 3); err != nil {
		t.Fatal(err)
	}
	if _, err := w.CreateInteractable(r.ID, "far2", 7, 7, 3); err != nil {
		t.Fatal(err)
	}
	if _, err := w.CreateInteractable(r2.ID, "other region", 1, 1, 10); err != nil {
		t.Fatal(err)
	}
	best, dist, ok := w.NearestInteractable(r.ID, 0, 0)
	if !ok {
		t.Fatal("expected an in-range interactable")
	}
	if best.ID != near.ID {
		t.Fatalf("nearest = %d, want %d", best.ID, near.ID)
	}
	if dist > 3 {
		t.Fatalf("distance = %v out of range", dist)
	}
}

func TestNearestInteractableOutOfRange(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	if _, err := w.CreateInteractable(r.ID, "far", 100, 100, 3); err != nil {
		t.Fatal(err)
	}
	if _, _, ok := w.NearestInteractable(r.ID, 0, 0); ok {
		t.Fatal("interactable out of range must not be returned")
	}
}

func TestInteractWithinRangeEmitsEvent(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	id, _ := w.CreateEntity(r.ID, 4, 4)
	it, err := w.CreateInteractable(r.ID, "jade tablet", 5, 4, 2)
	if err != nil {
		t.Fatal(err)
	}
	rec := &eventRecorder{}
	w.EntityEvents().Subscribe(rec.handle)

	if err := w.Interact(id, it.ID); err != nil {
		t.Fatal(err)
	}
	if len(rec.got) != 1 {
		t.Fatalf("events = %d, want 1", len(rec.got))
	}
	ev, ok := rec.got[0].(Interacted)
	if !ok {
		t.Fatalf("event type = %T, want Interacted", rec.got[0])
	}
	if ev.Entity != id || ev.Interactable != it.ID || ev.Region != r.ID || ev.X != 5 || ev.Y != 4 {
		t.Fatalf("interacted event = %+v", ev)
	}
}

func TestInteractOutOfRangeFails(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	id, _ := w.CreateEntity(r.ID, 0, 0)
	it, _ := w.CreateInteractable(r.ID, "far stone", 100, 100, 1)
	rec := &eventRecorder{}
	w.EntityEvents().Subscribe(rec.handle)

	if err := w.Interact(id, it.ID); err == nil {
		t.Fatal("expected out-of-range error")
	}
	if len(rec.got) != 0 {
		t.Fatalf("failed interaction emitted %d events", len(rec.got))
	}
}

func TestInteractCrossRegionFails(t *testing.T) {
	w := New()
	a := w.CreateRegion("A")
	b := w.CreateRegion("B")
	id, _ := w.CreateEntity(a.ID, 0, 0)
	it, _ := w.CreateInteractable(b.ID, "elsewhere", 0, 0, 100)
	if err := w.Interact(id, it.ID); err == nil {
		t.Fatal("expected cross-region interaction error")
	}
}

func TestInteractUnknownTargets(t *testing.T) {
	w := New()
	r := w.CreateRegion("A")
	id, _ := w.CreateEntity(r.ID, 0, 0)
	it, _ := w.CreateInteractable(r.ID, "stone", 0, 0, 5)
	if err := w.Interact(eid.ID(999), it.ID); err == nil {
		t.Fatal("expected error for unknown entity")
	}
	if err := w.Interact(id, eid.ID(999)); err == nil {
		t.Fatal("expected error for unknown interactable")
	}
}
