package models

// CalendarEntry represents a calendar entry stored in the database.
type CalendarEntry struct {
	ID        int     `json:"id"`
	UID       string  `json:"uid"`
	Date      string  `json:"date"`
	OutfitUid string  `json:"outfitUid"`
	Notes     *string `json:"notes"`
	CreatedAt string  `json:"createdAt"`
}
