package rng

import "math/rand/v2"

const golden = 0x9E3779B97F4A7C15

type Source struct {
	seed1 uint64
	seed2 uint64
	pcg   *rand.PCG
	rd    *rand.Rand
}

func New(seed uint64) *Source {
	s := &Source{seed1: seed, seed2: seed*golden + 1}
	s.rebuild()
	return s
}

func (s *Source) rebuild() {
	s.pcg = rand.NewPCG(s.seed1, s.seed2)
	s.rd = rand.New(s.pcg)
}

func (s *Source) Uint64() uint64 {
	return s.rd.Uint64()
}

func (s *Source) Intn(n int) int {
	return s.rd.IntN(n)
}

func (s *Source) Float64() float64 {
	return s.rd.Float64()
}

func (s *Source) Seed() uint64 {
	return s.seed1
}

func (s *Source) Reset() {
	s.rebuild()
}

func (s *Source) Save() ([]byte, error) {
	return s.pcg.MarshalBinary()
}

func (s *Source) Restore(data []byte) error {
	return s.pcg.UnmarshalBinary(data)
}
