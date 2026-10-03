package eid

type ID uint64

type Generator struct {
	NextID ID
}

func NewGenerator() *Generator {
	return &Generator{NextID: 1}
}

func (g *Generator) Generate() ID {
	id := g.NextID
	g.NextID++
	return id
}
