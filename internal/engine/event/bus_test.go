package event

import "testing"

func TestDeliversInOrder(t *testing.T) {
	b := New()
	var got []int
	for _, v := range []int{1, 2, 3} {
		v := v
		b.Subscribe(func(any) { got = append(got, v) })
	}
	b.Emit(42)
	if len(got) != 3 || got[0] != 1 || got[1] != 2 || got[2] != 3 {
		t.Fatalf("delivery order = %v, want [1 2 3]", got)
	}
}

func TestPassesThroughValue(t *testing.T) {
	b := New()
	var received any
	b.Subscribe(func(e any) { received = e })
	want := struct{ Tick int }{Tick: 7}
	b.Emit(want)
	if received != want {
		t.Fatalf("received %v, want %v", received, want)
	}
}

func TestEmitWithNoHandlersIsNoop(t *testing.T) {
	New().Emit(42)
}

func TestHandlerCount(t *testing.T) {
	b := New()
	b.Subscribe(func(any) {})
	b.Subscribe(func(any) {})
	if b.Len() != 2 {
		t.Fatalf("Len = %d, want 2", b.Len())
	}
}
