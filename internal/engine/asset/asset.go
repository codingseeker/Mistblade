package asset

import "fmt"

type ID string

type Asset struct {
	ID      ID       `json:"id"`
	Kind    Kind     `json:"kind"`
	Source  string   `json:"source"`
	AnchorX float64  `json:"anchor_x,omitempty"`
	AnchorY float64  `json:"anchor_y,omitempty"`
	Frames  int      `json:"frames,omitempty"`
	FrameW  int      `json:"frame_w,omitempty"`
	FrameH  int      `json:"frame_h,omitempty"`
	Tags    []string `json:"tags,omitempty"`
}

func (a Asset) Valid() bool {
	return a.ID != "" && a.Kind.Valid() && a.Source != ""
}

func (a Asset) String() string {
	return fmt.Sprintf("%s[%s]", a.ID, a.Kind)
}
