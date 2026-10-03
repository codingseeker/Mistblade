package game

import (
	"gem/internal/engine/clock"
	"gem/internal/game/player"
	"gem/internal/game/world"
)

type State struct {
	Clock  clock.Clock   `json:"clock"`
	World  world.World   `json:"world"`
	Player player.Player `json:"player"`
}
