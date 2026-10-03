package serial

import (
	"encoding/json"
	"fmt"
)

const Version uint64 = 1

type Envelope struct {
	Version uint64          `json:"version"`
	State   json.RawMessage `json:"state"`
}

func Marshal(v any) ([]byte, error) {
	raw, err := json.Marshal(v)
	if err != nil {
		return nil, err
	}
	return json.Marshal(Envelope{Version: Version, State: raw})
}

func Unmarshal(data []byte, v any) error {
	var env Envelope
	if err := json.Unmarshal(data, &env); err != nil {
		return err
	}
	if env.Version != Version {
		return fmt.Errorf("serial: unsupported version %d, want %d", env.Version, Version)
	}
	return json.Unmarshal(env.State, v)
}
