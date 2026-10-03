package cultivation

type Path int

const (
	PathStrength Path = iota
	PathDefence
	PathWisdom
	PathRefinement
	PathHealing
	PathInformation
)

func (p Path) String() string {
	switch p {
	case PathStrength:
		return "strength"
	case PathDefence:
		return "defence"
	case PathWisdom:
		return "wisdom"
	case PathRefinement:
		return "refinement"
	case PathHealing:
		return "healing"
	case PathInformation:
		return "information"
	default:
		return "unknown"
	}
}

func (p Path) Valid() bool {
	return p >= PathStrength && p <= PathInformation
}

type PathSet struct {
	Strength    float64 `json:"strength"`
	Defence     float64 `json:"defence"`
	Wisdom      float64 `json:"wisdom"`
	Refinement  float64 `json:"refinement"`
	Healing     float64 `json:"healing"`
	Information float64 `json:"information"`
}

func (s *PathSet) Get(p Path) float64 {
	switch p {
	case PathStrength:
		return s.Strength
	case PathDefence:
		return s.Defence
	case PathWisdom:
		return s.Wisdom
	case PathRefinement:
		return s.Refinement
	case PathHealing:
		return s.Healing
	case PathInformation:
		return s.Information
	default:
		return 0
	}
}

func (s *PathSet) Set(p Path, v float64) {
	switch p {
	case PathStrength:
		s.Strength = v
	case PathDefence:
		s.Defence = v
	case PathWisdom:
		s.Wisdom = v
	case PathRefinement:
		s.Refinement = v
	case PathHealing:
		s.Healing = v
	case PathInformation:
		s.Information = v
	}
}

func (s *PathSet) Add(p Path, v float64) {
	s.Set(p, s.Get(p)+v)
}

func (s PathSet) Sum() float64 {
	return s.Strength + s.Defence + s.Wisdom + s.Refinement + s.Healing + s.Information
}

var AllPaths = []Path{
	PathStrength,
	PathDefence,
	PathWisdom,
	PathRefinement,
	PathHealing,
	PathInformation,
}
