package input_test

import (
	"testing"

	"gem/internal/engine/input"
)

func TestNewState(t *testing.T) {
	s := input.NewState()
	if s == nil {
		t.Fatal("NewState returned nil")
	}
}

func TestIsHeldDefaultFalse(t *testing.T) {
	s := input.NewState()
	if s.IsHeld(input.KeyW) {
		t.Error("expected KeyW to not be held")
	}
}

func TestSetHeldAndIsHeld(t *testing.T) {
	s := input.NewState()
	s.SetHeld(input.KeyW, true)
	if !s.IsHeld(input.KeyW) {
		t.Error("expected KeyW to be held after press")
	}
	s.SetHeld(input.KeyW, false)
	if s.IsHeld(input.KeyW) {
		t.Error("expected KeyW to not be held after release")
	}
}

func TestClearDropsAllKeys(t *testing.T) {
	s := input.NewState()
	s.SetHeld(input.KeyW, true)
	s.SetHeld(input.KeySpace, true)
	s.Clear()
	if s.IsHeld(input.KeyW) || s.IsHeld(input.KeySpace) {
		t.Error("expected all keys released after Clear")
	}
}

func TestNilStateIsSafe(t *testing.T) {
	var s *input.State
	if s.IsHeld(input.KeyW) {
		t.Error("expected nil state to report key as not held")
	}
}
