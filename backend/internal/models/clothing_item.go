package models

// ClothingItem represents a clothing item stored in the database.
type ClothingItem struct {
	ID           int      `json:"id"`
	UID          string   `json:"uid"`
	Name         string   `json:"name"`
	ImagePath    string   `json:"imagePath"`
	Category     string   `json:"category"`
	SubCategory  *string  `json:"subCategory"`
	Colors       string   `json:"colors"`       // "name:hex|name:hex"
	Pattern      string   `json:"pattern"`      // comma-separated
	Brand        *string  `json:"brand"`
	Season       string   `json:"season"`       // comma-separated
	Occasion     string   `json:"occasion"`     // comma-separated
	Price        *float64 `json:"price"`
	PurchaseDate *string  `json:"purchaseDate"` // ISO 8601
	Notes        *string  `json:"notes"`
	IsFavorite   int      `json:"isFavorite"`   // 0 or 1
	IsArchived   int      `json:"isArchived"`   // 0 or 1
	TimesWorn    int      `json:"timesWorn"`
	CreatedAt    string   `json:"createdAt"`    // ISO 8601
	UpdatedAt    string   `json:"updatedAt"`    // ISO 8601
}
