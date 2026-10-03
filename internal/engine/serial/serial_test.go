package serial_test

import (
	"bytes"
	"encoding/json"
	"testing"

	"gem/internal/engine/serial"
)

type sample struct {
	Count uint64 `json:"count"`
	Label string `json:"label"`
}

func TestMarshalUnmarshalRoundTrip(t *testing.T) {
	in := sample{Count: 7, Label: "gem"}
	data, err := serial.Marshal(in)
	if err != nil {
		t.Fatal(err)
	}
	var out sample
	if err := serial.Unmarshal(data, &out); err != nil {
		t.Fatal(err)
	}
	if out != in {
		t.Fatalf("round trip = %+v, want %+v", out, in)
	}
}

func TestEnvelopeCarriesVersion(t *testing.T) {
	data, err := serial.Marshal(sample{Count: 1})
	if err != nil {
		t.Fatal(err)
	}
	var env serial.Envelope
	if err := json.Unmarshal(data, &env); err != nil {
		t.Fatal(err)
	}
	if env.Version != serial.Version {
		t.Fatalf("version = %d, want %d", env.Version, serial.Version)
	}
}

func TestMarshalIsDeterministic(t *testing.T) {
	a, err := serial.Marshal(sample{Count: 9, Label: "x"})
	if err != nil {
		t.Fatal(err)
	}
	b, err := serial.Marshal(sample{Count: 9, Label: "x"})
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(a, b) {
		t.Fatalf("marshal not deterministic:\n%s\n%s", a, b)
	}
}

func TestUnmarshalVersionMismatch(t *testing.T) {
	data := []byte(`{"version":999,"state":{}}`)
	var out sample
	if err := serial.Unmarshal(data, &out); err == nil {
		t.Fatal("expected version mismatch error")
	}
}

func TestUnmarshalInvalidJSON(t *testing.T) {
	if err := serial.Unmarshal([]byte("not json"), &sample{}); err == nil {
		t.Fatal("expected error on invalid json")
	}
}
