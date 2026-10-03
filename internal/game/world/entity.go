package world

import "gem/internal/engine/eid"

type Spatial struct {
	X float64
	Y float64
}

type Entity struct {
	ID      eid.ID
	Region  eid.ID
	Spatial Spatial
}
