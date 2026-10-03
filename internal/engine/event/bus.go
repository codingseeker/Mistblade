package event

type Handler func(any)

type Bus struct {
	handlers []Handler
}

func New() *Bus {
	return &Bus{}
}

func (b *Bus) Subscribe(h Handler) {
	b.handlers = append(b.handlers, h)
}

func (b *Bus) Emit(e any) {
	for _, h := range b.handlers {
		h(e)
	}
}

func (b *Bus) Len() int {
	return len(b.handlers)
}
