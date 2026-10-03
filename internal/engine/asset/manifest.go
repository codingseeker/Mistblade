package asset

import (
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
)

type Manifest struct {
	Version int     `json:"version"`
	Assets  []Asset `json:"assets"`
}

func ReadManifest(fsys fs.FS, path string) (Manifest, error) {
	f, err := fsys.Open(path)
	if err != nil {
		return Manifest{}, fmt.Errorf("asset: open manifest %s: %w", path, err)
	}
	defer f.Close()
	data, err := io.ReadAll(f)
	if err != nil {
		return Manifest{}, fmt.Errorf("asset: read manifest %s: %w", path, err)
	}
	var m Manifest
	if err := json.Unmarshal(data, &m); err != nil {
		return Manifest{}, fmt.Errorf("asset: parse manifest %s: %w", path, err)
	}
	return m, nil
}

func (m Manifest) BuildRegistry() (Registry, error) {
	r := NewRegistry()
	if err := r.RegisterAll(m.Assets); err != nil {
		return nil, err
	}
	return r, nil
}
