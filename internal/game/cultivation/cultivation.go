package cultivation

import (
	"errors"
	"math"
)

const (
	MinRank = 1
	MaxRank = 10

	BaseQi            = 1000.0
	MaxQiCap          = 10000.0
	BreatheTimeGain   = 200
	BreatheCostPer    = 1.0
	ActionDuration    = 60
	ActionQiPerTick   = 1.5
	ActionTimePerTick = 20
)

var (
	ErrRankOutOfRange = errors.New("cultivation: rank out of range")
	ErrQiExhausted    = errors.New("cultivation: not enough qi")
	ErrCapReached     = errors.New("cultivation: capacity cap reached")
	ErrNoMaterial     = errors.New("cultivation: no material to develop")
	ErrNoProgress     = errors.New("cultivation: insufficient progress")
	ErrTimeLocked     = errors.New("cultivation: temporal mystery not resolved")
)

type SkyEnter struct {
	Entered bool `json:"entered"`
}

type Cultivation struct {
	Rank  uint8    `json:"rank"`
	Paths PathSet  `json:"paths"`
	Qi    float64  `json:"qi"`
	Cap   float64  `json:"cap"`
	Time  uint64   `json:"time"`
	Sky   SkyEnter `json:"sky"`
	Act   Action   `json:"act"`
}

type Action struct {
	Active bool   `json:"active"`
	Gain   uint64 `json:"gain"`
}

func New() *Cultivation {
	return &Cultivation{
		Rank: MinRank,
		Qi:   BaseQi,
		Cap:  BaseQi,
	}
}

func (c *Cultivation) ValidRank() bool {
	return c.Rank >= MinRank && c.Rank <= MaxRank
}

func (c *Cultivation) Advancement() uint64 {
	return AdvancementFor(c.Rank)
}

func (c *Cultivation) NextRank() uint8 {
	r := c.Rank
	if r < MinRank {
		r = MinRank
	}
	if r >= MaxRank {
		return r
	}
	if r == MaxRank-1 && !c.Sky.Entered {
		return r
	}
	return r + 1
}

func (c *Cultivation) RankProgress() (float64, uint64) {
	need := c.Advancement()
	progress := math.Min(1.0, c.Cap/float64(need))
	return progress, need
}

func (c *Cultivation) Breathe() (uint64, bool, error) {
	if c.Cap >= MaxQiCap {
		return 0, false, ErrCapReached
	}
	if c.Qi < BreatheCostPer {
		c.Qi = math.Max(0, c.Qi)
		return 0, false, ErrQiExhausted
	}
	var gain uint64 = BreatheTimeGain
	if c.Cap+float64(gain) > MaxQiCap {
		gain = uint64(math.Floor(MaxQiCap - c.Cap))
	}
	c.Qi -= BreatheCostPer
	c.Cap += float64(gain)
	c.Time += gain
	return gain, true, nil
}

func (c *Cultivation) ActionMax() uint64 {
	return AdvancementFor(c.Rank)
}

func (c *Cultivation) ActionStep() (uint64, error) {
	if !c.ValidRank() {
		return 0, ErrRankOutOfRange
	}
	if c.Qi < ActionQiPerTick {
		c.Qi = 0
		return 0, ErrQiExhausted
	}
	if c.Cap >= MaxQiCap {
		return 0, ErrCapReached
	}
	c.Qi -= ActionQiPerTick
	gain := uint64(ActionTimePerTick)
	max := c.ActionMax()
	if c.Act.Gain+gain > max {
		gain = max - c.Act.Gain
	}
	if gain == 0 {
		return 0, ErrNoProgress
	}
	c.Act.Gain += gain
	return gain, nil
}

func (c *Cultivation) ActionComplete() (uint64, uint8, error) {
	to := c.NextRank()
	if to == c.Rank {
		return 0, c.Rank, ErrTimeLocked
	}
	need := c.Advancement()
	if c.Act.Gain < need {
		return 0, c.Rank, ErrNoProgress
	}
	c.Cap -= float64(need)
	c.Time += need
	c.Rank = to
	c.Act.Gain -= need
	c.Act.Active = false
	return need, c.Rank, nil
}

func (c *Cultivation) StartAction() error {
	if !c.ValidRank() {
		return ErrRankOutOfRange
	}
	if c.Qi <= 0 {
		return ErrQiExhausted
	}
	if c.Cap >= MaxQiCap {
		return ErrCapReached
	}
	c.Act.Active = true
	return nil
}

func (c *Cultivation) Advance() (uint64, uint8, error) {
	if c.Cap <= 0 {
		return 0, c.Rank, ErrNoProgress
	}
	next := c.NextRank()
	if next == c.Rank {
		return 0, c.Rank, ErrTimeLocked
	}
	need := c.Advancement()
	if c.Cap < float64(need) {
		return 0, c.Rank, nil
	}
	amount := uint64(math.Floor(c.Cap)) / need
	spent := uint64(amount) * need
	c.Cap -= float64(spent)
	c.Time += spent
	c.Rank = next
	return spent, c.Rank, nil
}

func (c *Cultivation) SpendQi(amount float64) error {
	if amount <= 0 || math.IsNaN(amount) || math.IsInf(amount, 0) {
		return ErrNoMaterial
	}
	if c.Qi < amount {
		return ErrQiExhausted
	}
	c.Qi -= amount
	return nil
}

func (c *Cultivation) DevelopPath(p Path, amount float64) (float64, error) {
	if err := c.SpendQi(amount); err != nil {
		return 0, err
	}
	c.Paths.Add(p, amount)
	return amount, nil
}

func (c *Cultivation) DebugCapture() DebugState {
	progress, need := c.RankProgress()
	return DebugState{
		Rank:         c.Rank,
		Qi:           c.Qi,
		QiMax:        MaxQiCap,
		Cap:          c.Cap,
		Paths:        c.Paths,
		Time:         c.Time,
		Progress:     progress,
		Need:         need,
		Acting:       c.Act.Active,
		ActGain:      c.Act.Gain,
		ActMax:       c.ActionMax(),
		TemporalOpen: c.Sky.Entered,
	}
}

func (c *Cultivation) UnlockTemporalMystery() {
	c.Sky.Entered = true
}

func (c *Cultivation) SetCapForRank(rank uint8) error {
	if rank < MinRank || rank > MaxRank {
		return ErrRankOutOfRange
	}
	c.Cap = float64(AdvancementFor(rank))
	return nil
}

func (c *Cultivation) DevelopedSum() float64 {
	return c.Paths.Sum()
}

func AdvancementFor(rank uint8) uint64 {
	if rank < MinRank {
		rank = MinRank
	}
	if rank > MaxRank-1 {
		rank = MaxRank - 1
	}
	return uint64(rank) * 100
}

func (c *Cultivation) CultivationInfo() (uint8, PathSet) {
	return c.Rank, c.Paths
}
