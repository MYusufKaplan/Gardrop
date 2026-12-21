package models

// CustomTag represents a user-defined tag stored in the database.
type CustomTag struct {
	ID    int     `json:"id"`
	Type  string  `json:"type"`  // "color", "pattern", "category"
	Name  string  `json:"name"`
	Value *string `json:"value"` // hex for colors
}
