package cultivation

type DebugState struct {
	Rank         uint8
	Qi           float64
	QiMax        float64
	Cap          float64
	Paths        PathSet
	Time         uint64
	Progress     float64
	Need         uint64
	Acting       bool
	ActGain      uint64
	ActMax       uint64
	TemporalOpen bool
}
