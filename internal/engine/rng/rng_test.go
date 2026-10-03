package rng

import (
	"bytes"
	"testing"
)

func sequence(s *Source, n int) []uint64 {
	out := make([]uint64, n)
	for i := range out {
		out[i] = s.Uint64()
	}
	return out
}

func TestSameSeedReplaysIdentically(t *testing.T) {
	a := sequence(New(7), 64)
	b := sequence(New(7), 64)
	for i := range a {
		if a[i] != b[i] {
			t.Fatalf("sequence diverged at %d", i)
		}
	}
}

func TestDifferentSeedDiffers(t *testing.T) {
	a := sequence(New(7), 64)
	b := sequence(New(8), 64)
	if bytes.Equal(asBytes(a), asBytes(b)) {
		t.Fatalf("different seeds produced identical streams")
	}
}

func TestResetReplays(t *testing.T) {
	s := New(7)
	first := sequence(s, 16)
	s.Reset()
	second := sequence(s, 16)
	for i := range first {
		if first[i] != second[i] {
			t.Fatalf("reset did not replay stream at %d", i)
		}
	}
}

func TestSaveRestoreContinuesStream(t *testing.T) {
	a := New(7)
	sequence(a, 16)
	data, err := a.Save()
	if err != nil {
		t.Fatal(err)
	}
	b := New(7)
	if err := b.Restore(data); err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 100; i++ {
		x, y := a.Uint64(), b.Uint64()
		if x != y {
			t.Fatalf("streams diverged at %d", i)
		}
	}
}

func asBytes(v []uint64) []byte {
	b := make([]byte, 0, len(v)*8)
	for _, x := range v {
		b = append(b, byte(x), byte(x>>8), byte(x>>16), byte(x>>24), byte(x>>32), byte(x>>40), byte(x>>48), byte(x>>56))
	}
	return b
}
