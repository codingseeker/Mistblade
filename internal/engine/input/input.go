package input

type Key int

const (
	KeyUnknown Key = iota
	KeyUp
	KeyDown
	KeyLeft
	KeyRight
	KeyW
	KeyA
	KeyS
	KeyD
	KeySpace
	KeyEnter
	KeyEscape
	KeyC
)

type Reader interface {
	IsHeld(k Key) bool
}

type State struct {
	held map[Key]bool
}

func NewState() *State {
	return &State{held: make(map[Key]bool)}
}

func (s *State) IsHeld(k Key) bool {
	if s == nil {
		return false
	}
	return s.held[k]
}

func (s *State) SetHeld(k Key, down bool) {
	s.held[k] = down
}

func (s *State) Clear() {
	for k := range s.held {
		delete(s.held, k)
	}
}
