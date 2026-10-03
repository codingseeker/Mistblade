package cultivation

type Capability string

const (
	CapPhysicalForce       Capability = "physical_force"
	CapOffense             Capability = "offense"
	CapResistance          Capability = "resistance"
	CapSurvivability       Capability = "survivability"
	CapDefence             Capability = "defence"
	CapDeduction           Capability = "deduction"
	CapTechniqueUnderstand Capability = "technique_understanding"
	CapStrategy            Capability = "strategic_analysis"
	CapMaterialRefine      Capability = "material_refinement"
	CapTreatment           Capability = "treatment"
	CapRecovery            Capability = "recovery"
	CapDiscovery           Capability = "information_discovery"
	CapSensing             Capability = "sensing"
	CapAnalysis            Capability = "information_analysis"
	CapInfoHandling        Capability = "information_handling"
)

type CapabilityLevel int

const (
	CapBlocked CapabilityLevel = iota
	CapBasic
	CapPracticed
	CapAdvanced
	CapExpert
	CapMaster
)

func (l CapabilityLevel) String() string {
	switch l {
	case CapBlocked:
		return "blocked"
	case CapBasic:
		return "basic"
	case CapPracticed:
		return "practiced"
	case CapAdvanced:
		return "advanced"
	case CapExpert:
		return "expert"
	case CapMaster:
		return "master"
	default:
		return "unknown"
	}
}

type CapabilitySpec struct {
	Path        Path
	Description string
	Thresholds  [5]float64
}

var capabilitySpecs = []CapabilitySpec{
	{Path: PathStrength, Description: "physical force and offensive capability", Thresholds: [5]float64{20, 60, 130, 240, 400}},
	{Path: PathDefence, Description: "resistance, survivability and defensive capability", Thresholds: [5]float64{20, 60, 130, 240, 400}},
	{Path: PathWisdom, Description: "deduction, technique interpretation and strategic reasoning", Thresholds: [5]float64{20, 60, 130, 240, 400}},
	{Path: PathRefinement, Description: "creation and transformation of materials and artifacts", Thresholds: [5]float64{20, 60, 130, 240, 400}},
	{Path: PathHealing, Description: "treatment and restoration capability", Thresholds: [5]float64{20, 60, 130, 240, 400}},
	{Path: PathInformation, Description: "discovery, sensing, analysis and information handling", Thresholds: [5]float64{20, 60, 130, 240, 400}},
}

func Capabilities() []CapabilitySpec {
	out := make([]CapabilitySpec, len(capabilitySpecs))
	copy(out, capabilitySpecs)
	return out
}

func SpecFor(p Path) (CapabilitySpec, bool) {
	for _, s := range capabilitySpecs {
		if s.Path == p {
			return s, true
		}
	}
	return CapabilitySpec{}, false
}

func (c *Cultivation) CapabilityLevel(p Path) CapabilityLevel {
	return CapabilityLevelFor(c.Paths.Get(p), p)
}

func (c *Cultivation) CapabilityLevelFor(cap Capability) CapabilityLevel {
	for _, s := range capabilitySpecs {
		switch cap {
		case CapPhysicalForce, CapOffense:
			if s.Path == PathStrength {
				return CapabilityLevelFor(c.Paths.Strength, s.Path)
			}
		case CapResistance, CapSurvivability, CapDefence:
			if s.Path == PathDefence {
				return CapabilityLevelFor(c.Paths.Defence, s.Path)
			}
		case CapDeduction, CapTechniqueUnderstand, CapStrategy:
			if s.Path == PathWisdom {
				return CapabilityLevelFor(c.Paths.Wisdom, s.Path)
			}
		case CapMaterialRefine:
			if s.Path == PathRefinement {
				return CapabilityLevelFor(c.Paths.Refinement, s.Path)
			}
		case CapTreatment, CapRecovery:
			if s.Path == PathHealing {
				return CapabilityLevelFor(c.Paths.Healing, s.Path)
			}
		case CapDiscovery, CapSensing, CapAnalysis, CapInfoHandling:
			if s.Path == PathInformation {
				return CapabilityLevelFor(c.Paths.Information, s.Path)
			}
		}
	}
	return CapBlocked
}

func CapabilityLevelFor(v float64, p Path) CapabilityLevel {
	spec, ok := SpecFor(p)
	if !ok {
		return CapBlocked
	}
	if v < spec.Thresholds[0] {
		return CapBlocked
	}
	max := 0
	for i := 0; i < len(spec.Thresholds); i++ {
		if v >= spec.Thresholds[i] {
			max = i + 1
		}
	}
	return CapabilityLevel(max)
}

func (c *Cultivation) CanPerform(cap Capability) bool {
	return c.CapabilityLevelFor(cap) >= CapBasic
}

func (c *Cultivation) BaselineCapability(p Path) CapabilityLevel {
	return c.CapabilityLevel(p)
}

func (c *Cultivation) CapabilitySnapshot() map[Capability]CapabilityLevel {
	out := map[Capability]CapabilityLevel{}
	for _, cap := range AllCapabilities {
		out[cap] = c.CapabilityLevelFor(cap)
	}
	return out
}

var AllCapabilities = []Capability{
	CapPhysicalForce,
	CapOffense,
	CapResistance,
	CapSurvivability,
	CapDefence,
	CapDeduction,
	CapTechniqueUnderstand,
	CapStrategy,
	CapMaterialRefine,
	CapTreatment,
	CapRecovery,
	CapDiscovery,
	CapSensing,
	CapAnalysis,
	CapInfoHandling,
}
