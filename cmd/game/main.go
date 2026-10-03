package main

import (
	"fmt"
	"os"

	"gem/internal/engine/config"
	"gem/internal/engine/log"
	"gem/internal/engine/run"
	"gem/internal/game"
)

func main() {
	if err := runApp(); err != nil {
		fmt.Fprintf(os.Stderr, "fatal: %v\n", err)
		os.Exit(1)
	}
}

func runApp() error {
	cfg, err := config.Load("config.json")
	if err != nil {
		return fmt.Errorf("load config: %w", err)
	}

	logger, err := log.New(cfg.LogLevel, os.Stderr)
	if err != nil {
		return fmt.Errorf("create logger: %w", err)
	}

	logger.Info("application starting",
		"title", cfg.WindowTitle,
		"width", cfg.WindowWidth,
		"height", cfg.WindowHeight,
		"tps", cfg.TicksPerSecond)

	engine, err := run.New(cfg, run.WithLogger(logger))
	if err != nil {
		return fmt.Errorf("create engine: %w", err)
	}
	g := game.New()

	if err := engine.Run(g); err != nil {
		logger.Error("application terminated", "error", err)
		return err
	}

	logger.Info("application shutdown complete")
	return nil
}
