package clock

type Clock struct {
	Ticks  uint64 `json:"ticks"`
	Paused bool   `json:"paused"`
}

func New() *Clock {
	return &Clock{}
}

func (c *Clock) Advance(n uint64) {
	if c.Paused || n == 0 {
		return
	}
	c.Ticks += n
}

func (c *Clock) Step() {
	c.Ticks++
}

func (c *Clock) Pause() {
	c.Paused = true
}

func (c *Clock) Resume() {
	c.Paused = false
}
