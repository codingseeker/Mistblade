package world

import "gem/internal/engine/eid"

type Region struct {
	ID          eid.ID
	Name        string
	Entities    []eid.ID
	Connections []eid.ID
}
