package asset

type Kind string

const (
	KindRegion    Kind = "region"
	KindLayer     Kind = "layer"
	KindTerrain   Kind = "terrain"
	KindTile      Kind = "tile"
	KindProp      Kind = "prop"
	KindCharacter Kind = "character"
	KindNPC       Kind = "npc"
	KindBeast     Kind = "beast"
	KindItem      Kind = "item"
	KindEffect    Kind = "effect"
	KindAnimation Kind = "animation"
	KindUI        Kind = "ui"
)

var AllKinds = []Kind{
	KindRegion,
	KindLayer,
	KindTerrain,
	KindTile,
	KindProp,
	KindCharacter,
	KindNPC,
	KindBeast,
	KindItem,
	KindEffect,
	KindAnimation,
	KindUI,
}

func (k Kind) Valid() bool {
	for _, v := range AllKinds {
		if v == k {
			return true
		}
	}
	return false
}
