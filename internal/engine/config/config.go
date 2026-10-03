package config

import (
	"encoding/json"
	"errors"
	"io/fs"
	"os"
)

type Config struct {
	WindowTitle    string  `json:"window_title"`
	WindowWidth    int     `json:"window_width"`
	WindowHeight   int     `json:"window_height"`
	TicksPerSecond float64 `json:"ticks_per_second"`
	LogLevel       string  `json:"log_level"`
	Seed           uint64  `json:"seed"`
}

func Default() Config {
	return Config{
		WindowTitle:    "Gem Cultivation",
		WindowWidth:    1280,
		WindowHeight:   720,
		TicksPerSecond: 60,
		LogLevel:       "info",
		Seed:           42,
	}
}

func Load(path string) (Config, error) {
	c := Default()
	data, err := os.ReadFile(path)
	if err != nil {
		if errors.Is(err, fs.ErrNotExist) {
			return c, nil
		}
		return Config{}, err
	}
	if err := json.Unmarshal(data, &c); err != nil {
		return Config{}, err
	}
	return c, nil
}
