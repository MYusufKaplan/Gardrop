package models

// Outfit represents an outfit stored in the database.
type Outfit struct {
	ID               int     `json:"id"`
	UID              string  `json:"uid"`
	Name             string  `json:"name"`
	ClothingItemUids string  `json:"clothingItemUids"` // comma-separated
	Occasion         *string `json:"occasion"`
	Season           *string `json:"season"`
	Notes            *string `json:"notes"`
	Rating           int     `json:"rating"`
	IsFavorite       int     `json:"isFavorite"`
	TimesWorn        int     `json:"timesWorn"`
	CreatedAt        string  `json:"createdAt"`
	UpdatedAt        string  `json:"updatedAt"`
}
