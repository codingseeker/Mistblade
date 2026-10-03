package cultivation

type CultivationProgressed struct {
	Rank    uint8
	Time    uint64
	QiAvail float64
	Cap     float64
}

type RankChanged struct {
	From  uint8
	To    uint8
	Gated bool
}

type PathDeveloped struct {
	Path   Path
	Amount float64
	Value  float64
}

type Breakthrough struct {
	Rank uint8
}

type ActionBlocked struct {
	Reason error
}

type ActionExhausted struct {
	Gain uint64
}
