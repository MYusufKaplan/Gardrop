package billing

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"
)

func makeFakeJWS(payload any) string {
	hdr, _ := json.Marshal(map[string]string{"alg": "ES256"})
	pl, _ := json.Marshal(payload)
	return base64.RawURLEncoding.EncodeToString(hdr) + "." +
		base64.RawURLEncoding.EncodeToString(pl) + ".sig"
}

func TestDirectGooglePlaySubscriptionsConsumablesAndRTDN(t *testing.T) {
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	db := newTestDB(t)

	var mu sync.Mutex
	subState := "SUBSCRIPTION_STATE_ACTIVE"
	subOrder := "GPA.1000-1"
	subExpiry := now.AddDate(0, 1, 0)
	subAcked := false
	ackCalls := 0
	consumeCalls := 0
	packState := "PURCHASED"
	packConsumed := false

	playSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		defer mu.Unlock()
		switch {
		case r.Method == http.MethodGet && strings.Contains(r.URL.Path, "/purchases/subscriptionsv2/tokens/sub-tok-1"):
			ack := "ACKNOWLEDGEMENT_STATE_PENDING"
			if subAcked {
				ack = "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED"
			}
			json.NewEncoder(w).Encode(map[string]any{
				"startTime":            now.Format(time.RFC3339),
				"subscriptionState":    subState,
				"acknowledgementState": ack,
				"latestOrderId":        subOrder,
				"externalAccountIdentifiers": map[string]any{
					"obfuscatedExternalAccountId": BillingAccountTokenForOwner("p1"),
				},
				"lineItems": []map[string]any{
					{
						"productId":               "ruella_plus_monthly:monthly",
						"expiryTime":              subExpiry.Format(time.RFC3339),
						"latestSuccessfulOrderId": subOrder,
						"autoRenewingPlan":        map[string]any{"autoRenewEnabled": true},
						"offerDetails":            map[string]any{"basePlanId": "monthly"},
					},
				},
			})
		case r.Method == http.MethodPost && strings.HasSuffix(r.URL.Path, ":acknowledge"):
			ackCalls++
			subAcked = true
			w.WriteHeader(http.StatusOK)
		case r.Method == http.MethodGet && strings.Contains(r.URL.Path, "/purchases/productsv2/tokens/pack-tok-1"):
			cons := "CONSUMPTION_STATE_YET_TO_BE_CONSUMED"
			if packConsumed {
				cons = "CONSUMPTION_STATE_CONSUMED"
			}
			json.NewEncoder(w).Encode(map[string]any{
				"orderId":                     "GPA.PACK-1",
				"obfuscatedExternalAccountId": BillingAccountTokenForOwner("p1"),
				"purchaseStateContext":        map[string]any{"purchaseState": packState},
				"productLineItem": []map[string]any{
					{
						"productId":           "ruella_credits_20",
						"productOfferDetails": map[string]any{"consumptionState": cons},
					},
				},
			})
		case r.Method == http.MethodPost && strings.HasSuffix(r.URL.Path, ":consume"):
			consumeCalls++
			packConsumed = true
			w.WriteHeader(http.StatusOK)
		default:
			http.NotFound(w, r)
		}
	}))
	defer playSrv.Close()

	eng := NewEngineWithConfig(db, Config{
		Mode:        ModeOn,
		RolloverCap: 10,
		Now:         func() time.Time { return now },
	})
	eng.SetStoreClients(NewPlayClientForBaseURL("app.ruella.mobile", playSrv.URL, playSrv.Client()), nil)
	ctx := context.Background()

	// 1. Verify Play subscription (colon-format product ID) grants Plus + 30 monthly credits and acknowledges
	res, err := eng.VerifyPlayPurchase(ctx, "p1", "", "ruella_plus_monthly:monthly", "sub-tok-1")
	if err != nil {
		t.Fatalf("VerifyPlayPurchase sub failed: %v", err)
	}
	if res.Status != "applied" || res.CreditsGranted != 30 || res.BillingStatus.Plan != PlanPlus || res.BillingStatus.MonthlyCredits != 30 {
		t.Fatalf("unexpected sub verify result: %+v", res)
	}
	if ackCalls != 1 {
		t.Fatalf("expected 1 ack call, got %d", ackCalls)
	}

	// 2. Duplicate verify is idempotent
	res2, err := eng.VerifyPlayPurchase(ctx, "p1", "", "ruella_plus_monthly", "sub-tok-1")
	if err != nil || res2.Status != "already_applied" || res2.BillingStatus.MonthlyCredits != 30 {
		t.Fatalf("expected already_applied, got %+v err=%v", res2, err)
	}

	// 3. Burn 5 credits (25 monthly remaining), then RTDN renewal rolls over max 10 -> 40 monthly
	rsv, err := eng.ReserveCredits(ctx, "p1", "", 5, "touch_up", "use-5")
	if err != nil {
		t.Fatal(err)
	}
	_ = eng.CommitReservation(ctx, rsv)

	mu.Lock()
	subOrder = "GPA.1000-2"
	subExpiry = now.AddDate(0, 2, 0)
	mu.Unlock()
	rtdnSub, _ := json.Marshal(map[string]any{
		"packageName": "app.ruella.mobile",
		"subscriptionNotification": map[string]any{
			"notificationType": 2, // RENEWED
			"purchaseToken":    "sub-tok-1",
			"subscriptionId":   "ruella_plus_monthly",
		},
	})
	env, _ := json.Marshal(map[string]any{
		"message": map[string]any{
			"messageId": "m-renew",
			"data":      base64.StdEncoding.EncodeToString(rtdnSub),
		},
	})
	if err := eng.HandlePlayRTDN(ctx, env); err != nil {
		t.Fatalf("RTDN renew failed: %v", err)
	}
	st, _ := eng.GetStatus(ctx, "p1", "")
	if st.MonthlyCredits != 40 {
		t.Fatalf("expected rollover cap 40 monthly, got %d", st.MonthlyCredits)
	}

	// 4. Play consumable verify grants +20 pack credits and consumes token
	pRes, err := eng.VerifyPlayPurchase(ctx, "p1", "", "ruella_credits_20", "pack-tok-1")
	if err != nil {
		t.Fatalf("VerifyPlayPurchase pack failed: %v", err)
	}
	if pRes.Status != "applied" || pRes.CreditsGranted != 20 || pRes.BillingStatus.PackCredits != 22 {
		t.Fatalf("unexpected pack verify: %+v", pRes)
	}
	if consumeCalls != 1 {
		t.Fatalf("expected 1 consume call, got %d", consumeCalls)
	}

	// Duplicate pack verify never double-grants
	pRes2, err := eng.VerifyPlayPurchase(ctx, "p1", "", "ruella_credits_20", "pack-tok-1")
	if err != nil || pRes2.Status != "already_applied" || pRes2.BillingStatus.PackCredits != 22 {
		t.Fatalf("expected pack already_applied, got %+v err=%v", pRes2, err)
	}

	// 5. Voided purchase RTDN claws back 20 pack credits
	rtdnVoid, _ := json.Marshal(map[string]any{
		"packageName": "app.ruella.mobile",
		"voidedPurchaseNotification": map[string]any{
			"purchaseToken": "pack-tok-1",
			"orderId":       "GPA.PACK-1",
		},
	})
	envVoid, _ := json.Marshal(map[string]any{
		"message": map[string]any{
			"messageId": "m-void",
			"data":      base64.StdEncoding.EncodeToString(rtdnVoid),
		},
	})
	if err := eng.HandlePlayRTDN(ctx, envVoid); err != nil {
		t.Fatalf("RTDN void failed: %v", err)
	}
	st, _ = eng.GetStatus(ctx, "p1", "")
	if st.PackCredits != 2 {
		t.Fatalf("expected pack credits clawed back to 2 (welcome), got %d", st.PackCredits)
	}

	// 6. Daily sync refreshes active Play subscription
	mu.Lock()
	subState = "SUBSCRIPTION_STATE_EXPIRED"
	mu.Unlock()
	synced, err := eng.SyncActiveSubscriptions(ctx)
	if err != nil || synced != 1 {
		t.Fatalf("expected synced=1, got %d err=%v", synced, err)
	}
	st, _ = eng.GetStatus(ctx, "p1", "")
	if st.Plan != PlanFree || st.MonthlyCredits != 0 {
		t.Fatalf("expected free / 0 monthly after sync expiration, got %+v", st)
	}
}

func TestDirectAppleSubConsumableRefundAndConsumptionAPI(t *testing.T) {
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	db := newTestDB(t)

	var mu sync.Mutex
	var gotConsumption []AppleConsumptionRequest
	packRevokedMs := int64(0)
	subStatus := appleStatusActive
	subTxID := "a-sub-tx-1"
	subExpiryMs := now.AddDate(0, 1, 0).UnixMilli()

	appleSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		defer mu.Unlock()
		switch {
		case r.Method == http.MethodGet && r.URL.Path == "/inApps/v1/transactions/a-sub-tx-1":
			json.NewEncoder(w).Encode(map[string]any{
				"signedTransactionInfo": makeFakeJWS(map[string]any{
					"transactionId":         "a-sub-tx-1",
					"originalTransactionId": "a-orig-1",
					"bundleId":              "app.ruella.mobile",
					"productId":             "ruella_plus_monthly",
					"type":                  "Auto-Renewable Subscription",
					"purchaseDate":          now.UnixMilli(),
					"expiresDate":           subExpiryMs,
					"appAccountToken":       BillingAccountTokenForOwner("i1"),
					"environment":           "Production",
				}),
			})
		case r.Method == http.MethodGet && r.URL.Path == "/inApps/v1/subscriptions/a-orig-1":
			json.NewEncoder(w).Encode(map[string]any{
				"environment": "Production",
				"bundleId":    "app.ruella.mobile",
				"data": []map[string]any{
					{
						"lastTransactions": []map[string]any{
							{
								"originalTransactionId": "a-orig-1",
								"status":                subStatus,
								"signedTransactionInfo": makeFakeJWS(map[string]any{
									"transactionId":         subTxID,
									"originalTransactionId": "a-orig-1",
									"bundleId":              "app.ruella.mobile",
									"productId":             "ruella_plus_monthly",
									"purchaseDate":          now.UnixMilli(),
									"expiresDate":           subExpiryMs,
									"appAccountToken":       BillingAccountTokenForOwner("i1"),
									"environment":           "Production",
								}),
								"signedRenewalInfo": makeFakeJWS(map[string]any{"autoRenewStatus": 1}),
							},
						},
					},
				},
			})
		case r.Method == http.MethodGet && (r.URL.Path == "/inApps/v1/transactions/a-pack-1" || r.URL.Path == "/inApps/v1/transactions/a-pack-2"):
			txID := strings.TrimPrefix(r.URL.Path, "/inApps/v1/transactions/")
			json.NewEncoder(w).Encode(map[string]any{
				"signedTransactionInfo": makeFakeJWS(map[string]any{
					"transactionId":         txID,
					"originalTransactionId": txID,
					"bundleId":              "app.ruella.mobile",
					"productId":             "ruella_credits_20",
					"type":                  "Consumable",
					"purchaseDate":          now.UnixMilli(),
					"revocationDate":        packRevokedMs,
					"appAccountToken":       BillingAccountTokenForOwner("i1"),
					"environment":           "Production",
				}),
			})
		case r.Method == http.MethodPut && strings.HasPrefix(r.URL.Path, "/inApps/v1/transactions/consumption/"):
			var req AppleConsumptionRequest
			if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
				http.Error(w, err.Error(), http.StatusBadRequest)
				return
			}
			gotConsumption = append(gotConsumption, req)
			w.WriteHeader(http.StatusAccepted)
		default:
			http.NotFound(w, r)
		}
	}))
	defer appleSrv.Close()

	eng := NewEngineWithConfig(db, Config{
		Mode:        ModeOn,
		RolloverCap: 10,
		Now:         func() time.Time { return now },
	})
	eng.SetStoreClients(nil, NewAppleClientForBaseURL("app.ruella.mobile", appleSrv.URL, appleSrv.Client()))
	ctx := context.Background()

	// 1. Apple subscription verify grants Plus + 30 monthly credits
	res, err := eng.VerifyApplePurchase(ctx, "i1", "", "ruella_plus_monthly", "a-sub-tx-1")
	if err != nil || res.Status != "applied" || res.BillingStatus.Plan != PlanPlus || res.BillingStatus.MonthlyCredits != 30 {
		t.Fatalf("apple sub verify failed: res=%+v err=%v", res, err)
	}

	// 2. Apple untouched consumable CONSUMPTION_REQUEST -> status=1 (not consumed), pref=3 (no preference)
	if _, err := eng.VerifyApplePurchase(ctx, "i1", "", "ruella_credits_20", "a-pack-1"); err != nil {
		t.Fatal(err)
	}
	consReq1 := makeFakeJWS(map[string]any{
		"notificationType": "CONSUMPTION_REQUEST",
		"data": map[string]any{
			"bundleId": "app.ruella.mobile",
			"signedTransactionInfo": makeFakeJWS(map[string]any{
				"transactionId":         "a-pack-1",
				"originalTransactionId": "a-pack-1",
				"bundleId":              "app.ruella.mobile",
				"productId":             "ruella_credits_20",
				"type":                  "Consumable",
			}),
		},
	})
	if err := eng.HandleAppleNotification(ctx, consReq1); err != nil {
		t.Fatal(err)
	}
	if len(gotConsumption) != 1 || gotConsumption[0].ConsumptionStatus != 1 || gotConsumption[0].RefundPreference != 3 {
		t.Fatalf("expected untouched consumption (1,3), got %+v", gotConsumption)
	}

	// 3. Burn 20 credits (so spent >= 20), then CONSUMPTION_REQUEST -> status=3 (fully consumed), pref=2 (decline!)
	rsv, err := eng.ReserveCredits(ctx, "i1", "", 20, "mannequin", "burn-20")
	if err != nil {
		t.Fatal(err)
	}
	_ = eng.CommitReservation(ctx, rsv)
	if err := eng.HandleAppleNotification(ctx, consReq1); err != nil {
		t.Fatal(err)
	}
	if len(gotConsumption) != 2 || gotConsumption[1].ConsumptionStatus != 3 || gotConsumption[1].RefundPreference != 2 {
		t.Fatalf("expected fully consumed (3,2), got %+v", gotConsumption)
	}

	// 4. Apple REFUND notification on consumable claws back remaining pack credits
	mu.Lock()
	packRevokedMs = now.Add(time.Minute).UnixMilli()
	mu.Unlock()
	refundNotif := makeFakeJWS(map[string]any{
		"notificationType": "REFUND",
		"data": map[string]any{
			"bundleId": "app.ruella.mobile",
			"signedTransactionInfo": makeFakeJWS(map[string]any{
				"transactionId":         "a-pack-1",
				"originalTransactionId": "a-pack-1",
				"bundleId":              "app.ruella.mobile",
				"productId":             "ruella_credits_20",
				"type":                  "Consumable",
				"revocationDate":        packRevokedMs,
			}),
		},
	})
	if err := eng.HandleAppleNotification(ctx, refundNotif); err != nil {
		t.Fatal(err)
	}
	st, _ := eng.GetStatus(ctx, "i1", "")
	if st.PackCredits != 2 { // only welcome 2 remains
		t.Fatalf("expected pack credits clawed back to 2, got %d", st.PackCredits)
	}
}
