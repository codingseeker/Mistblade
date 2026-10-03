package player

import (
	"gem/internal/engine/eid"
	"gem/internal/game/cultivation"
)

type Player struct {
	ID    eid.ID                  `json:"id"`
	Name  string                  `json:"name"`
	Alive bool                    `json:"alive"`
	Cult  cultivation.Cultivation `json:"cultivation"`
}

func New(id eid.ID, name string) *Player {
	return &Player{ID: id, Name: name, Alive: true, Cult: *cultivation.New()}
}

func (p *Player) Cultivation() *cultivation.Cultivation {
	return &p.Cult
}

func (p *Player) CopyCultivation() cultivation.Cultivation {
	return p.Cult
}

func (p *Player) CultivationInfo() (uint8, cultivation.PathSet) {
	return p.Cult.Rank, p.Cult.Paths
}
