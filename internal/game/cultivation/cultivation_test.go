package cultivation

import (
	"encoding/json"
	"errors"
	"math"
	"reflect"
	"testing"
)

func TestNewCultivation(t *testing.T) {
	c := New()
	if c.Rank != MinRank {
		t.Fatalf("rank = %d, want %d", c.Rank, MinRank)
	}
	if c.Qi != BaseQi {
		t.Fatalf("qi = %v, want %v", c.Qi, BaseQi)
	}
	if c.Cap != BaseQi {
		t.Fatalf("capacity = %v, want %v", c.Cap, BaseQi)
	}
	if c.ValidRank() != true {
		t.Fatal("new cultivation should have a valid rank")
	}
	if c.Sky.Entered {
		t.Fatal("new cultivation must not have resolved the temporal mystery")
	}
	for _, p := range AllPaths {
		if c.Paths.Get(p) != 0 {
			t.Fatalf("path %v starts at %v, want 0", p, c.Paths.Get(p))
		}
	}
	if c.Time != 0 {
		t.Fatalf("cultivation time = %d, want 0", c.Time)
	}
}

func TestValidRankRange(t *testing.T) {
	for rank := uint8(1); rank <= 10; rank++ {
		c := New()
		c.Rank = rank
		if !c.ValidRank() {
			t.Fatalf("rank %d should be valid", rank)
		}
	}
}

func TestInvalidRankHandling(t *testing.T) {
	c := New()
	c.Rank = 0
	if c.ValidRank() {
		t.Fatal("rank 0 should be invalid")
	}
	c.Rank = 11
	if c.ValidRank() {
		t.Fatal("rank 11 should be invalid")
	}
	got := AdvancementFor(11)
	if got != 900 {
		t.Fatalf("advancement cost for rank 11 = %d, want clamped cost 900", got)
	}
}

func TestPathInitialization(t *testing.T) {
	c := New()
	s := c.Paths.Sum()
	if s != 0 {
		t.Fatalf("sum of initial path development = %v, want 0", s)
	}
	for _, p := range AllPaths {
		if !p.Valid() {
			t.Fatalf("path %v should be valid", p)
		}
		if int(p) < int(PathStrength) || int(p) > int(PathInformation) {
			t.Fatalf("path %v out of enum range", p)
		}
	}
	if Path(-1).Valid() {
		t.Fatal("negative path should be invalid")
	}
	if Path(99).Valid() {
		t.Fatal("out-of-range path should be invalid")
	}
}

func TestPathDevelopmentIndependentOfRank(t *testing.T) {
	a := New()
	b := New()
	a.Rank = 7
	b.Rank = 7
	wa, err := a.DevelopPath(PathStrength, 120)
	if err != nil {
		t.Fatal(err)
	}
	wb, err := b.DevelopPath(PathStrength, 120)
	if err != nil {
		t.Fatal(err)
	}
	if wa != 120 || wb != 120 {
		t.Fatalf("development amounts = (%v,%v), want (120,120)", wa, wb)
	}
	if a.Paths.Strength != b.Paths.Strength {
		t.Fatal("same input should give same path development")
	}
	if a.Paths.Strength == 0 {
		t.Fatal("path development failed to grow")
	}
	if a.Rank != 7 || b.Rank != 7 {
		t.Fatal("path development must not change rank")
	}
}

func TestIndependentSinglePathGrowth(t *testing.T) {
	c := New()
	if _, err := c.DevelopPath(PathWisdom, 60); err != nil {
		t.Fatal(err)
	}
	if c.Paths.Wisdom != 60 {
		t.Fatalf("wisdom = %v, want 60", c.Paths.Wisdom)
	}
	for _, p := range AllPaths {
		if p == PathWisdom {
			continue
		}
		if c.Paths.Get(p) != 0 {
			t.Fatalf("path %v changed to %v, want 0", p, c.Paths.Get(p))
		}
	}
}

func TestMultiplePathDevelopment(t *testing.T) {
	c := New()
	if _, err := c.DevelopPath(PathStrength, 100); err != nil {
		t.Fatal(err)
	}
	if _, err := c.DevelopPath(PathDefence, 50); err != nil {
		t.Fatal(err)
	}
	if _, err := c.DevelopPath(PathHealing, 25); err != nil {
		t.Fatal(err)
	}
	if c.Paths.Strength != 100 || c.Paths.Defence != 50 || c.Paths.Healing != 25 {
		t.Fatalf("multi-path development wrong: %+v", c.Paths)
	}
	if other := c.Paths.Wisdom + c.Paths.Refinement + c.Paths.Information; other != 0 {
		t.Fatalf("untouched paths changed: %v", other)
	}
}

func TestQiResourceConsumption(t *testing.T) {
	c := New()
	start := c.Qi
	if _, err := c.DevelopPath(PathInformation, 200); err != nil {
		t.Fatal(err)
	}
	if c.Qi != start-200 {
		t.Fatalf("qi = %v, want %v", c.Qi, start-200)
	}
	_, err := c.DevelopPath(PathInformation, start)
	if err == nil {
		t.Fatal("expected ErrQiExhausted when developing beyond available qi")
	} else if !errors.Is(err, ErrQiExhausted) {
		t.Fatalf("err = %v, want ErrQiExhausted", err)
	}
	if c.Paths.Information != 200 {
		t.Fatalf("information = %v, want 200", c.Paths.Information)
	}
}

func TestBreatheConvertsQiToCultivationTime(t *testing.T) {
	c := New()
	beforeQi := c.Qi
	beforeCap := c.Cap
	beforeTime := c.Time
	gain, changed, err := c.Breathe()
	if err != nil {
		t.Fatal(err)
	}
	if !changed {
		t.Fatal("breathe should be a change")
	}
	if gain != BreatheTimeGain {
		t.Fatalf("gain = %d, want %d", gain, BreatheTimeGain)
	}
	if c.Qi != beforeQi-BreatheCostPer {
		t.Fatalf("qi = %v, want %v", c.Qi, beforeQi-BreatheCostPer)
	}
	if c.Cap != beforeCap+float64(BreatheTimeGain) {
		t.Fatalf("capacity = %v, want %v", c.Cap, beforeCap+float64(BreatheTimeGain))
	}
	if c.Time != beforeTime+BreatheTimeGain {
		t.Fatalf("time = %d, want %d", c.Time, beforeTime+BreatheTimeGain)
	}
}

func TestAdvanceConsumesCapacity(t *testing.T) {
	c := New()
	for c.Rank < 5 {
		c.SetCapForRank(c.Rank)
		need := c.Advancement()
		from := c.Rank
		spent, rank, err := c.Advance()
		if err != nil {
			t.Fatal(err)
		}
		if rank != from+1 {
			t.Fatalf("advance returned rank %d, want %d", rank, from+1)
		}
		if spent != need {
			t.Fatalf("advance spent %d, want %d", spent, need)
		}
	}
	if c.Rank != 5 {
		t.Fatalf("rank = %d, want 5", c.Rank)
	}
}

func TestAdvanceRequiresSufficientCapacity(t *testing.T) {
	c := New()
	c.Cap = 80
	before := *c
	spent, rank, err := c.Advance()
	if err != nil {
		t.Fatal(err)
	}
	if spent != 0 {
		t.Fatalf("spent = %d, want 0", spent)
	}
	if rank != 1 {
		t.Fatalf("rank = %d, want 1", rank)
	}
	if !reflect.DeepEqual(*c, before) {
		t.Fatal("failed advance mutated state")
	}
}

func TestRankNineGateBlocksRankTen(t *testing.T) {
	c := New()
	for c.Rank < 9 {
		c.SetCapForRank(c.Rank)
		if _, _, err := c.Advance(); err != nil {
			t.Fatal(err)
		}
	}
	if c.Rank != 9 {
		t.Fatalf("rank = %d, want 9", c.Rank)
	}
	c.Cap = 900
	spent, rank, err := c.Advance()
	if err == nil {
		t.Fatal("advance to rank 10 without temporal mystery should fail")
	}
	if !errors.Is(err, ErrTimeLocked) {
		t.Fatalf("err = %v, want ErrTimeLocked", err)
	}
	if spent != 0 {
		t.Fatalf("spent = %d, want 0 under gate", spent)
	}
	if rank != 9 {
		t.Fatalf("rank = %d, want 9 under gate", rank)
	}
}

func TestRankTenReachedAfterTemporalMystery(t *testing.T) {
	c := New()
	for c.Rank < 9 {
		c.SetCapForRank(c.Rank)
		if _, _, err := c.Advance(); err != nil {
			t.Fatal(err)
		}
	}
	c.UnlockTemporalMystery()
	if !c.Sky.Entered {
		t.Fatal("temporal mystery should be resolved")
	}
	c.Cap = 900
	spent, rank, err := c.Advance()
	if err != nil {
		t.Fatal(err)
	}
	if spent != 900 {
		t.Fatalf("spent = %d, want 900", spent)
	}
	if rank != 10 {
		t.Fatalf("rank = %d, want 10", rank)
	}
	c.SetCapForRank(10)
	if _, _, err := c.Advance(); err == nil {
		t.Fatal("rank 10 must not advance further")
	}
}

func TestBreatheCappedByMaxQiCap(t *testing.T) {
	c := New()
	for {
		_, changed, err := c.Breathe()
		if errors.Is(err, ErrCapReached) {
			break
		}
		if err != nil {
			t.Fatal(err)
		}
		if !changed {
			t.Fatal("breathe should mutate until cap")
		}
	}
	if c.Cap != MaxQiCap {
		t.Fatalf("capacity = %v, want %v", c.Cap, MaxQiCap)
	}
	if _, _, err := c.Breathe(); !errors.Is(err, ErrCapReached) {
		t.Fatalf("final breathe err = %v, want ErrCapReached", err)
	}
}

func TestAdvancementCostsScaleWithRank(t *testing.T) {
	want := map[uint8]uint64{1: 100, 2: 200, 3: 300, 4: 400, 5: 500, 6: 600, 7: 700, 8: 800, 9: 900, 10: 900}
	for rank := uint8(1); rank <= 10; rank++ {
		got := AdvancementFor(rank)
		if got != want[rank] {
			t.Fatalf("rank %d cost = %d, want %d", rank, got, want[rank])
		}
	}
}

func TestDistinctPathDistributionsPreserved(t *testing.T) {
	strong := New()
	strong.Rank = 5
	if _, err := strong.DevelopPath(PathStrength, 900); err != nil {
		t.Fatal(err)
	}
	if _, err := strong.DevelopPath(PathInformation, 40); err != nil {
		t.Fatal(err)
	}

	wise := New()
	wise.Rank = 5
	if _, err := wise.DevelopPath(PathStrength, 40); err != nil {
		t.Fatal(err)
	}
	if _, err := wise.DevelopPath(PathInformation, 900); err != nil {
		t.Fatal(err)
	}

	if strong.Rank != wise.Rank {
		t.Fatalf("ranks differ: %d vs %d", strong.Rank, wise.Rank)
	}
	if strong.Paths.Strength < 800 || strong.Paths.Information > 100 {
		t.Fatalf("strong cultivator distribution wrong: %+v", strong.Paths)
	}
	if wise.Paths.Information < 800 || wise.Paths.Strength > 100 {
		t.Fatalf("wise cultivator distribution wrong: %+v", wise.Paths)
	}
	if strong.Paths.Strength == wise.Paths.Strength {
		t.Fatal("different path distributions collapsed to same strength")
	}
	if strong.Paths.Information == wise.Paths.Information {
		t.Fatal("different path distributions collapsed to same information")
	}
	if strong.Paths.Sum() != wise.Paths.Sum() {
		t.Fatalf("total development differs: %v vs %v", strong.Paths.Sum(), wise.Paths.Sum())
	}
	aStrong, aWise := strong.CultivationInfo()
	bStrong, bWise := wise.CultivationInfo()
	if aStrong == bStrong && aWise == bWise {
		t.Fatal("cultivation info collapsed to identical state")
	}
	if strong.Rank != 5 || wise.Rank != 5 {
		t.Fatalf("ranks = (%d,%d), want (5,5)", strong.Rank, wise.Rank)
	}
}

func TestSerializationRoundTrip(t *testing.T) {
	c := New()
	c.Rank = 6
	if _, err := c.DevelopPath(PathStrength, 120); err != nil {
		t.Fatal(err)
	}
	if _, err := c.DevelopPath(PathInformation, 60); err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 3; i++ {
		if _, _, err := c.Breathe(); err != nil {
			t.Fatal(err)
		}
	}
	c.UnlockTemporalMystery()

	data, err := json.Marshal(c)
	if err != nil {
		t.Fatal(err)
	}
	var out Cultivation
	if err := json.Unmarshal(data, &out); err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(out, *c) {
		t.Fatalf("round trip mismatch:\n got  %+v\n want %+v", out, *c)
	}
	if out.Rank != 6 || out.Paths.Strength != 120 || out.Paths.Information != 60 {
		t.Fatalf("state values lost: %+v", out)
	}
	if !out.Sky.Entered {
		t.Fatal("temporal mystery flag lost in serialization")
	}
}

func TestDeterministicProgression(t *testing.T) {
	a := New()
	b := New()
	seq := []func(*Cultivation){
		func(c *Cultivation) { _, _, _ = c.Breathe() },
		func(c *Cultivation) { _, _ = c.DevelopPath(PathStrength, 80) },
		func(c *Cultivation) { _, _, _ = c.Breathe() },
		func(c *Cultivation) { _, _ = c.DevelopPath(PathHealing, 30) },
		func(c *Cultivation) { _ = c.SetCapForRank(c.Rank); _, _, _ = c.Advance() },
		func(c *Cultivation) { _, _, _ = c.Breathe() },
	}
	for _, f := range seq {
		f(a)
		f(b)
	}
	if !reflect.DeepEqual(*a, *b) {
		t.Fatalf("deterministic progression diverged:\n a=%+v\n b=%+v", *a, *b)
	}
}

func TestQiNeverGoesNegative(t *testing.T) {
	c := New()
	c.Qi = 0
	if _, _, err := c.Breathe(); err == nil || !errors.Is(err, ErrQiExhausted) {
		t.Fatalf("breathe with no qi err = %v, want ErrQiExhausted", err)
	}
	if c.Qi < 0 {
		t.Fatalf("qi went negative: %v", c.Qi)
	}
	if _, err := c.DevelopPath(PathStrength, 10); err == nil {
		t.Fatal("develop with no qi should fail")
	}
	if c.Qi < 0 {
		t.Fatalf("qi went negative after develop: %v", c.Qi)
	}
}

func TestNonFiniteDevelopmentRejected(t *testing.T) {
	c := New()
	for _, bad := range []float64{math.NaN(), math.Inf(1), math.Inf(-1), -5} {
		if _, err := c.DevelopPath(PathStrength, bad); err == nil {
			t.Fatalf("develop with %v should fail", bad)
		}
	}
	if c.Paths.Strength != 0 {
		t.Fatalf("invalid development mutated strength: %v", c.Paths.Strength)
	}
}

func TestPlayerRankFiveMixedDistribution(t *testing.T) {
	high := New()
	high.Rank = 5
	if _, err := high.DevelopPath(PathStrength, 640); err != nil {
		t.Fatal(err)
	}
	low := New()
	low.Rank = 5
	if _, err := low.DevelopPath(PathInformation, 640); err != nil {
		t.Fatal(err)
	}
	a, _ := high.CultivationInfo()
	b, _ := low.CultivationInfo()
	if a != 5 || b != 5 {
		t.Fatalf("ranks = (%d,%d), want (5,5)", a, b)
	}
	if high.Paths.Strength == low.Paths.Strength {
		t.Fatal("strength distributions must differ for different cultivators")
	}
}

func TestCapabilityQueryBasic(t *testing.T) {
	c := New()
	if c.CapabilityLevel(PathStrength) != CapBlocked {
		t.Fatalf("fresh strength capability = %v, want blocked", c.CapabilityLevel(PathStrength))
	}
	if c.CapabilityLevelFor(CapPhysicalForce) != CapBlocked {
		t.Fatal("fresh physical force should be blocked")
	}
	if c.CanPerform(CapPhysicalForce) {
		t.Fatal("fresh cultivator cannot perform physical force capability")
	}
	if _, err := c.DevelopPath(PathStrength, 25); err != nil {
		t.Fatal(err)
	}
	if lvl := c.CapabilityLevel(PathStrength); lvl != CapBasic {
		t.Fatalf("strength 25 -> level %v, want basic", lvl)
	}
	if !c.CanPerform(CapPhysicalForce) {
		t.Fatal("strength 25 should enable physical force")
	}
	if lvl := c.CapabilityLevelFor(CapOffense); lvl != CapBasic {
		t.Fatalf("offense level %v, want basic", lvl)
	}
}

func TestCapabilityLevelsScale(t *testing.T) {
	c := New()
	devs := []float64{10, 25, 65, 135, 250, 420}
	wants := []CapabilityLevel{CapBlocked, CapBasic, CapPracticed, CapAdvanced, CapExpert, CapMaster}
	for i, v := range devs {
		c.Paths.Set(PathDefence, v)
		if lvl := c.CapabilityLevel(PathDefence); lvl != wants[i] {
			t.Fatalf("defence %v -> %v, want %v", v, lvl, wants[i])
		}
	}
}

func TestCapabilityIndependence(t *testing.T) {
	c := New()
	_, _ = c.DevelopPath(PathWisdom, 300)
	if lvl := c.CapabilityLevelFor(CapStrategy); lvl != CapExpert {
		t.Fatalf("wisdom-driven strategy level = %v, want expert", lvl)
	}
	if c.CapabilityLevelFor(CapPhysicalForce) != CapBlocked {
		t.Fatal("strength capability must stay blocked when only wisdom developed")
	}
}

func TestCaseARankSixStrong(t *testing.T) {
	c := New()
	c.Rank = 6
	_, _ = c.DevelopPath(PathStrength, 500)
	_, _ = c.DevelopPath(PathDefence, 300)
	_, _ = c.DevelopPath(PathInformation, 10)
	if a := c.CapabilityLevelFor(CapOffense); a != CapMaster {
		t.Fatalf("offense = %v, want master", a)
	}
	if a := c.CapabilityLevelFor(CapSurvivability); a != CapExpert {
		t.Fatalf("survivability = %v, want expert", a)
	}
	if a := c.CapabilityLevelFor(CapDiscovery); a != CapBlocked {
		t.Fatalf("discovery = %v, want blocked", a)
	}
	if c.Rank != 6 {
		t.Fatalf("rank = %d, want 6", c.Rank)
	}
}

func TestCaseBRankSixInformed(t *testing.T) {
	c := New()
	c.Rank = 6
	_, _ = c.DevelopPath(PathInformation, 500)
	_, _ = c.DevelopPath(PathWisdom, 300)
	_, _ = c.DevelopPath(PathStrength, 10)
	if a := c.CapabilityLevelFor(CapDiscovery); a != CapMaster {
		t.Fatalf("discovery = %v, want master", a)
	}
	if a := c.CapabilityLevelFor(CapOffense); a != CapBlocked {
		t.Fatalf("offense = %v, want blocked", a)
	}
	if a := c.CapabilityLevelFor(CapStrategy); a != CapExpert {
		t.Fatalf("strategy = %v, want expert", a)
	}
}

func TestRankSevenWeakPathsDoesNotAutoWin(t *testing.T) {
	weak := New()
	weak.Rank = 7
	strong := New()
	strong.Rank = 6
	_, _ = strong.DevelopPath(PathStrength, 320)
	_, _ = strong.DevelopPath(PathDefence, 320)
	_, _ = strong.DevelopPath(PathHealing, 120)

	if lvl := weak.CapabilityLevelFor(CapOffense); lvl != CapBlocked {
		t.Fatalf("weak rank-7 offense = %v, want blocked", lvl)
	}
	if lvl := strong.CapabilityLevelFor(CapOffense); lvl != CapExpert {
		t.Fatalf("strong rank-6 offense = %v, want expert", lvl)
	}
	if c := compareCultivators(weak, strong); c >= 0 {
		t.Fatalf("rank-7 weak paths must not dominate rank-6 strong paths, compare=%d", c)
	}
}

func compareCultivators(a, b *Cultivation) int {
	as := a.Paths.Strength + 2*a.Paths.Defence
	bs := b.Paths.Strength + 2*b.Paths.Defence
	switch {
	case as > bs:
		return 1
	case as < bs:
		return -1
	default:
		return 0
	}
}

func TestActionLifecycle(t *testing.T) {
	c := New()
	if c.Act.Active {
		t.Fatal("fresh cultivation should not be acting")
	}
	if err := c.StartAction(); err != nil {
		t.Fatal(err)
	}
	if !c.Act.Active {
		t.Fatal("action should be active after start")
	}
	gain, err := c.ActionStep()
	if err != nil {
		t.Fatal(err)
	}
	if gain != ActionTimePerTick {
		t.Fatalf("step gain = %d, want %d", gain, ActionTimePerTick)
	}
	if c.Qi != BaseQi-ActionQiPerTick {
		t.Fatalf("qi = %v, want %v", c.Qi, BaseQi-ActionQiPerTick)
	}
	if c.Act.Gain != ActionTimePerTick {
		t.Fatalf("act gain = %d, want %d", c.Act.Gain, ActionTimePerTick)
	}
}

func TestActionConsumesQiEachTick(t *testing.T) {
	c := New()
	_ = c.StartAction()
	for i := 0; i < 5; i++ {
		if _, err := c.ActionStep(); err != nil {
			t.Fatal(err)
		}
	}
	if c.Qi != BaseQi-5*ActionQiPerTick {
		t.Fatalf("qi = %v, want %v", c.Qi, BaseQi-5*ActionQiPerTick)
	}
}

func TestActionCapsGainPerStep(t *testing.T) {
	c := New()
	_ = c.StartAction()
	for {
		_, err := c.ActionStep()
		if errors.Is(err, ErrNoProgress) {
			break
		}
		if err != nil {
			t.Fatal(err)
		}
	}
	if c.Act.Gain != 100 {
		t.Fatalf("max gain = %d, want %d", c.Act.Gain, 100)
	}
	if !c.Act.Active {
		t.Fatal("capped action should still be active")
	}
}

func TestActionExhaustQi(t *testing.T) {
	c := New()
	c.Qi = 4.0
	_ = c.StartAction()
	for i := 0; i < 2; i++ {
		if _, err := c.ActionStep(); err != nil {
			t.Fatalf("step %d err = %v", i, err)
		}
	}
	if _, err := c.ActionStep(); err != ErrQiExhausted {
		t.Fatalf("final step err = %v, want ErrQiExhausted", err)
	}
}

func TestActionRespectsRankGate(t *testing.T) {
	c := New()
	for c.Rank < 9 {
		_ = c.SetCapForRank(c.Rank)
		_, _, err := c.Advance()
		if err != nil {
			t.Fatal(err)
		}
	}
	_ = c.SetCapForRank(9)
	_ = c.StartAction()
	for i := 0; i < 50; i++ {
		_, err := c.ActionStep()
		if errors.Is(err, ErrNoProgress) {
			break
		}
		if err != nil {
			t.Fatal(err)
		}
	}
	_, rank, err := c.ActionComplete()
	if rank != 9 {
		t.Fatalf("rank = %d, want 9", rank)
	}
	if err == nil {
		t.Fatal("action at rank 9 without temporal mystery must not complete")
	}
	if !errors.Is(err, ErrTimeLocked) {
		t.Fatalf("err = %v, want ErrTimeLocked", err)
	}
}

func TestActionRankUpAndGainReset(t *testing.T) {
	c := New()
	_ = c.SetCapForRank(1)
	_ = c.StartAction()
	for {
		gain, err := c.ActionStep()
		if err != nil && errors.Is(err, ErrNoProgress) {
			break
		}
		if err != nil {
			t.Fatal(err)
		}
		if int(c.Act.Gain) == int(c.Advancement()) {
			break
		}
		_ = gain
	}
	_, rank, err := c.ActionComplete()
	if err != nil {
		t.Fatal(err)
	}
	if rank != 2 {
		t.Fatalf("rank = %d, want 2", rank)
	}
	if c.Act.Gain != 0 {
		t.Fatalf("gain not reset after breakthrough: %d", c.Act.Gain)
	}
}

func TestActionDeadRankRejected(t *testing.T) {
	c := New()
	c.Rank = 0
	if err := c.StartAction(); err != ErrRankOutOfRange {
		t.Fatalf("start err = %v, want ErrRankOutOfRange", err)
	}
	_, err := c.ActionStep()
	if err == nil || !errors.Is(err, ErrRankOutOfRange) {
		t.Fatalf("step err = %v, want ErrRankOutOfRange", err)
	}
}

func TestDebugCaptureReadOnly(t *testing.T) {
	c := New()
	c.Rank = 4
	_, _ = c.DevelopPath(PathStrength, 100)
	before := *c
	d := c.DebugCapture()
	if !reflect.DeepEqual(*c, before) {
		t.Fatal("DebugCapture mutated state")
	}
	if d.Rank != 4 || d.Qi != before.Qi || d.QiMax != MaxQiCap {
		t.Fatalf("debug state mismatch: %+v", d)
	}
	if d.Paths.Strength != 100 {
		t.Fatalf("debug path strength = %v, want 100", d.Paths.Strength)
	}
	progress, need := c.RankProgress()
	if d.Progress != progress || d.Need != need {
		t.Fatalf("debug progress = %v/%v, want %v/%v", d.Progress, d.Need, progress, need)
	}
}

func TestDebugCaptureComplete(t *testing.T) {
	c := New()
	d := c.DebugCapture()
	if d.Rank != MinRank {
		t.Fatalf("rank = %d, want %d", d.Rank, MinRank)
	}
	if d.Need != 100 {
		t.Fatalf("need = %d, want 100", d.Need)
	}
	if d.TemporalOpen {
		t.Fatal("temporal gate must appear closed")
	}
	if d.Acting {
		t.Fatal("no action should be running")
	}
}
