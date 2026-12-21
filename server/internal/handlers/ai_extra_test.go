package handlers

import (
	"slices"
	"testing"
)

func testWardrobe() ([]ClothingItem, map[string]ClothingItem) {
	items := []ClothingItem{
		{UID: "top-1", Name: "Beyaz Gömlek", Category: "Üst Giyim", Colors: "Beyaz", Season: "Tüm Mevsimler"},
		{UID: "bottom-1", Name: "Siyah Pantolon", Category: "Alt Giyim", Colors: "Siyah", Season: "Tüm Mevsimler"},
		{UID: "dress-1", Name: "Siyah Elbise", Category: "Elbise", Colors: "Siyah", Season: "Kış"},
		{UID: "shoe-1", Name: "Siyah Mary Jane", Category: "Ayakkabı", Colors: "Siyah", Season: "Tüm Mevsimler"},
		{UID: "shoe-2", Name: "Beyaz Sneaker", Category: "Ayakkabı", Colors: "Beyaz", Season: "Yaz"},
		{UID: "coat-1", Name: "Kaşe Kaban", Category: "Dış Giyim", Colors: "Bej", Season: "Kış"},
		{UID: "scarf-1", Name: "Krem Şal", Category: "Eşarp", Colors: "Krem", Season: "Tüm Mevsimler"},
		{UID: "scarf-2", Name: "Bordo Şal", Category: "Eşarp", Colors: "Bordo", Season: "Kış"},
		{UID: "bag-1", Name: "Siyah Çanta", Category: "Çanta", Colors: "Siyah", Season: "Tüm Mevsimler"},
	}
	m := make(map[string]ClothingItem, len(items))
	for _, it := range items {
		m[it.UID] = it
	}
	return items, m
}

func TestEnforceVoiceOutfitConstraints_MaxOneScarfAndSlotCaps(t *testing.T) {
	owned, ownedMap := testWardrobe()
	uids, ok := enforceVoiceOutfitConstraints(
		[]string{"top-1", "bottom-1", "shoe-1", "scarf-1", "scarf-2"},
		owned, ownedMap, map[string]bool{}, false, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit")
	}
	if !slices.Contains(uids, "scarf-1") || slices.Contains(uids, "scarf-2") {
		t.Fatalf("expected only scarf-1 to remain, got %v", uids)
	}
}

func TestEnforceVoiceOutfitConstraints_AutoAddsShoes(t *testing.T) {
	owned, ownedMap := testWardrobe()
	uids, ok := enforceVoiceOutfitConstraints(
		[]string{"top-1", "bottom-1"},
		owned, ownedMap, map[string]bool{}, false, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit")
	}
	hasShoe := slices.Contains(uids, "shoe-1") || slices.Contains(uids, "shoe-2")
	if !hasShoe {
		t.Fatalf("expected shoes to be auto-added, got %v", uids)
	}
}

func TestEnforceVoiceOutfitConstraints_ColdRequiresOuterwearOnlyWhenRequired(t *testing.T) {
	owned, ownedMap := testWardrobe()

	coldUids, ok := enforceVoiceOutfitConstraints(
		[]string{"top-1", "bottom-1", "shoe-1"},
		owned, ownedMap, map[string]bool{}, false, true, "Kış",
	)
	if !ok || !slices.Contains(coldUids, "coat-1") {
		t.Fatalf("expected outerwear coat-1 when requireOuterwear=true, got ok=%v uids=%v", ok, coldUids)
	}

	mildUids, ok := enforceVoiceOutfitConstraints(
		[]string{"top-1", "bottom-1", "shoe-2"},
		owned, ownedMap, map[string]bool{}, false, false, "Yaz",
	)
	if !ok || slices.Contains(mildUids, "coat-1") {
		t.Fatalf("did not expect outerwear when requireOuterwear=false, got ok=%v uids=%v", ok, mildUids)
	}
}

func TestEnforceVoiceOutfitConstraints_DressDropsTopAndBottom(t *testing.T) {
	owned, ownedMap := testWardrobe()
	uids, ok := enforceVoiceOutfitConstraints(
		[]string{"dress-1", "top-1", "bottom-1", "shoe-1"},
		owned, ownedMap, map[string]bool{}, false, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid dress outfit")
	}
	if !slices.Contains(uids, "dress-1") || slices.Contains(uids, "top-1") || slices.Contains(uids, "bottom-1") {
		t.Fatalf("expected dress-1 only without top/bottom, got %v", uids)
	}
}

func TestEnforceVoiceOutfitConstraints_RejectsIncompleteBodyBase(t *testing.T) {
	owned, ownedMap := testWardrobe()
	if uids, ok := enforceVoiceOutfitConstraints(
		[]string{"shoe-1", "bag-1"},
		owned, ownedMap, map[string]bool{}, false, false, "Kış",
	); ok {
		t.Fatalf("expected incomplete outfit to be rejected, got %v", uids)
	}
}

func TestEnforceVoiceOutfitConstraints_HijabiRequiresScarf(t *testing.T) {
	owned, ownedMap := testWardrobe()
	uids, ok := enforceVoiceOutfitConstraints(
		[]string{"top-1", "bottom-1", "shoe-1"},
		owned, ownedMap, map[string]bool{}, true, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid hijabi outfit")
	}
	scarfCount := 0
	for _, u := range uids {
		if ownedMap[u].Category == "Eşarp" {
			scarfCount++
		}
	}
	if scarfCount != 1 {
		t.Fatalf("expected exactly 1 scarf when hijabiMode=true, got %d (%v)", scarfCount, uids)
	}
}
