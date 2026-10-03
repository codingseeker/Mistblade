package log

import (
	"bytes"
	"strings"
	"testing"
)

func TestNewAcceptsKnownLevels(t *testing.T) {
	for _, lvl := range []string{"debug", "info", "warn", "error"} {
		if _, err := New(lvl, &bytes.Buffer{}); err != nil {
			t.Fatalf("level %q rejected: %v", lvl, err)
		}
	}
}

func TestNewRejectsUnknownLevel(t *testing.T) {
	if _, err := New("shout", &bytes.Buffer{}); err == nil {
		t.Fatalf("expected error for unknown level")
	}
}

func TestLoggerWritesStructuredOutput(t *testing.T) {
	var buf bytes.Buffer
	l, err := New("debug", &buf)
	if err != nil {
		t.Fatal(err)
	}
	l.Info("hello", "tick", 3)
	out := buf.String()
	if !strings.Contains(out, "msg=hello") || !strings.Contains(out, "tick=3") {
		t.Fatalf("unexpected log output: %q", out)
	}
}
