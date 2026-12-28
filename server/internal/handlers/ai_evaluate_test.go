package handlers

import (
	"slices"
	"strings"
	"testing"
)

func TestSimplifyColorString(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{"empty", "", ""},
		{"weighted 4-part", "Lacivert:26324A:85:primary|Beyaz:F5F5F5:15:secondary", "Lacivert(%85), Beyaz(%15)"},
		{"legacy 2-part", "Siyah:111111|Bej:D4C4A8", "Siyah, Bej"},
		{"plain comma names", "Kırmızı, Krem", "Kırmızı, Krem"},
		{"mixed 3-part", "Bordo:7A1F2D:70|Siyah:111111", "Bordo(%70), Siyah"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := simplifyColorString(tc.in); got != tc.want {
				t.Fatalf("simplifyColorString(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestBuildCompactWardrobeCatalog(t *testing.T) {
	owned := []ClothingItem{
		{
			UID:      "550e8400-e29b-41d4-a716-446655440000",
			Name:     "Lacivert Yün Blazer",
			Category: "Dış Giyim",
			Colors:   "Lacivert:26324A:85:primary|Beyaz:F5F5F5:15:secondary",
			Pattern:  "Düz",
			Season:   "Sonbahar,Kış",
			Occasion: "İş",
		},
		{
			UID:      "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
			Name:     "Siyah Pantolon",
			Category: "Alt Giyim",
			Colors:   "Siyah:111111:100:primary",
			Pattern:  "Düz",
			Season:   "Tüm Mevsimler",
			Occasion: "İş,Günlük",
		},
	}

	lines, idToUID, uidToID, ownedMap := buildCompactWardrobeCatalog(owned)
	if len(lines) != 2 {
		t.Fatalf("expected 2 lines, got %d", len(lines))
	}
	if idToUID[1] != owned[0].UID || idToUID[2] != owned[1].UID {
		t.Fatalf("unexpected idToUID mapping: %v", idToUID)
	}
	if uidToID[owned[0].UID] != 1 || uidToID[owned[1].UID] != 2 {
		t.Fatalf("unexpected uidToID mapping: %v", uidToID)
	}
	if len(ownedMap) != 2 {
		t.Fatalf("expected 2 items in ownedMap, got %d", len(ownedMap))
	}
	for _, line := range lines {
		if strings.Contains(line, owned[0].UID) || strings.Contains(line, owned[1].UID) {
			t.Fatalf("UUID leaked into compact line: %s", line)
		}
		if strings.Contains(line, "26324A") || strings.Contains(line, "F5F5F5") {
			t.Fatalf("hex code leaked into compact line: %s", line)
		}
	}
	if !strings.Contains(lines[0], "Lacivert(%85), Beyaz(%15)") {
		t.Fatalf("expected simplified weighted colors in line, got %s", lines[0])
	}
}

func TestEnforceAdditionOutfitConstraints_CandidateTop(t *testing.T) {
	owned, ownedMap := testWardrobe()
	// Drops duplicate top-1, keeps bottom-1, auto-adds shoes and scarf in hijabi mode.
	uids, ok := enforceAdditionOutfitConstraints(
		"Üst Giyim",
		"",
		[]string{"top-1", "bottom-1"},
		owned, ownedMap, true, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit for candidate top + bottom")
	}
	if slices.Contains(uids, "top-1") {
		t.Fatalf("expected duplicate owned top-1 to be dropped, got %v", uids)
	}
	if !slices.Contains(uids, "bottom-1") {
		t.Fatalf("expected bottom-1 to remain, got %v", uids)
	}
	if !slices.Contains(uids, "shoe-1") && !slices.Contains(uids, "shoe-2") {
		t.Fatalf("expected shoes to be auto-added, got %v", uids)
	}
	if !slices.Contains(uids, "scarf-1") && !slices.Contains(uids, "scarf-2") {
		t.Fatalf("expected scarf to be auto-added in hijabi mode, got %v", uids)
	}

	// Rejects if bottom is missing.
	if bad, ok := enforceAdditionOutfitConstraints(
		"Üst Giyim",
		"",
		[]string{"shoe-1", "bag-1"},
		owned, ownedMap, false, "Kış",
	); ok {
		t.Fatalf("expected incomplete outfit without bottom to be rejected, got %v", bad)
	}
}

func TestEnforceAdditionOutfitConstraints_CandidateDress(t *testing.T) {
	owned, ownedMap := testWardrobe()
	uids, ok := enforceAdditionOutfitConstraints(
		"Elbise",
		"",
		[]string{"dress-1", "top-1", "bottom-1", "bag-1"},
		owned, ownedMap, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit for candidate dress")
	}
	if slices.Contains(uids, "dress-1") || slices.Contains(uids, "top-1") || slices.Contains(uids, "bottom-1") {
		t.Fatalf("expected owned dress/top/bottom to be dropped, got %v", uids)
	}
	if !slices.Contains(uids, "bag-1") {
		t.Fatalf("expected bag-1 to remain, got %v", uids)
	}
	if !slices.Contains(uids, "shoe-1") && !slices.Contains(uids, "shoe-2") {
		t.Fatalf("expected shoes to be auto-added, got %v", uids)
	}
}

func TestEnforceAdditionOutfitConstraints_CandidateShoesAndScarf(t *testing.T) {
	owned, ownedMap := testWardrobe()

	// Candidate shoes must NOT add a second shoe.
	shoeUids, ok := enforceAdditionOutfitConstraints(
		"Ayakkabı",
		"",
		[]string{"top-1", "bottom-1", "shoe-1"},
		owned, ownedMap, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit for candidate shoes")
	}
	if slices.Contains(shoeUids, "shoe-1") || slices.Contains(shoeUids, "shoe-2") {
		t.Fatalf("expected no owned shoes to be kept or added, got %v", shoeUids)
	}

	// Candidate scarf in hijabi mode must NOT add a second scarf.
	scarfUids, ok := enforceAdditionOutfitConstraints(
		"Eşarp",
		"",
		[]string{"top-1", "bottom-1", "scarf-1"},
		owned, ownedMap, true, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit for candidate scarf")
	}
	if slices.Contains(scarfUids, "scarf-1") || slices.Contains(scarfUids, "scarf-2") {
		t.Fatalf("expected no owned scarf to be kept or added, got %v", scarfUids)
	}
}

func TestEnforceAdditionOutfitConstraints_CandidateOuterwear(t *testing.T) {
	owned, ownedMap := testWardrobe()

	// Rejects incomplete base.
	if bad, ok := enforceAdditionOutfitConstraints(
		"Dış Giyim",
		"",
		[]string{"top-1", "coat-1"},
		owned, ownedMap, false, "Kış",
	); ok {
		t.Fatalf("expected incomplete outfit to be rejected, got %v", bad)
	}

	// Accepts top+bottom, drops duplicate coat-1.
	uids, ok := enforceAdditionOutfitConstraints(
		"Dış Giyim",
		"",
		[]string{"coat-1", "top-1", "bottom-1"},
		owned, ownedMap, false, "Kış",
	)
	if !ok || slices.Contains(uids, "coat-1") || !slices.Contains(uids, "top-1") || !slices.Contains(uids, "bottom-1") {
		t.Fatalf("unexpected outerwear top+bottom result ok=%v uids=%v", ok, uids)
	}

	// Accepts dress, drops duplicate coat-1.
	dressUids, ok := enforceAdditionOutfitConstraints(
		"Dış Giyim",
		"",
		[]string{"coat-1", "dress-1"},
		owned, ownedMap, false, "Kış",
	)
	if !ok || slices.Contains(dressUids, "coat-1") || !slices.Contains(dressUids, "dress-1") {
		t.Fatalf("unexpected outerwear dress result ok=%v uids=%v", ok, dressUids)
	}
}

func TestEnforceAdditionOutfitConstraints_Accessories(t *testing.T) {
	owned, ownedMap := testWardrobe()
	sub := func(s string) *string { return &s }
	accs := []ClothingItem{
		{UID: "acc-neck", Name: "Altın Kolye", Category: "Aksesuar", SubCategory: sub("Kolye"), Colors: "Altın", Season: "Tüm Mevsimler"},
		{UID: "acc-neck-2", Name: "Gümüş Kolye", Category: "Aksesuar", SubCategory: sub("Kolye"), Colors: "Gümüş", Season: "Tüm Mevsimler"},
		{UID: "acc-watch", Name: "Deri Saat", Category: "Aksesuar", SubCategory: sub("Saat"), Colors: "Kahverengi", Season: "Tüm Mevsimler"},
		{UID: "acc-belt", Name: "Siyah Kemer", Category: "Aksesuar", SubCategory: sub("Kemer"), Colors: "Siyah", Season: "Tüm Mevsimler"},
	}
	for _, a := range accs {
		owned = append(owned, a)
		ownedMap[a.UID] = a
	}

	// Candidate accessory (Kolye): drops owned Kolye, keeps at most 1 extra distinct accessory.
	candAccUids, ok := enforceAdditionOutfitConstraints(
		"Aksesuar",
		"Kolye",
		[]string{"top-1", "bottom-1", "shoe-1", "acc-neck", "acc-watch", "acc-belt"},
		owned, ownedMap, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit for candidate accessory")
	}
	if slices.Contains(candAccUids, "acc-neck") {
		t.Fatalf("expected owned Kolye to be dropped when candidate is Kolye, got %v", candAccUids)
	}
	if !slices.Contains(candAccUids, "acc-watch") || slices.Contains(candAccUids, "acc-belt") {
		t.Fatalf("expected only acc-watch as the 1 extra accessory, got %v", candAccUids)
	}

	// Candidate non-accessory (Üst Giyim): keeps up to 2 distinct accessory subcategories.
	candTopUids, ok := enforceAdditionOutfitConstraints(
		"Üst Giyim",
		"",
		[]string{"bottom-1", "shoe-1", "acc-neck", "acc-neck-2", "acc-watch", "acc-belt"},
		owned, ownedMap, false, "Kış",
	)
	if !ok {
		t.Fatal("expected valid outfit for candidate top with accessories")
	}
	if !slices.Contains(candTopUids, "acc-neck") || !slices.Contains(candTopUids, "acc-watch") {
		t.Fatalf("expected acc-neck and acc-watch to remain, got %v", candTopUids)
	}
	if slices.Contains(candTopUids, "acc-neck-2") || slices.Contains(candTopUids, "acc-belt") {
		t.Fatalf("expected duplicate/extra accessories to be dropped, got %v", candTopUids)
	}
}

func TestDedupeOutfitKey(t *testing.T) {
	k1 := dedupeOutfitKey([]string{"b", "a", "c"})
	k2 := dedupeOutfitKey([]string{"c", "b", "a"})
	if k1 != k2 || k1 != "a,b,c" {
		t.Fatalf("expected identical sorted keys, got %q and %q", k1, k2)
	}
}
