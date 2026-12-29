package handlers

import (
	"net/http/httptest"
	"strings"
	"testing"
)

func TestRequestLang(t *testing.T) {
	cases := []struct {
		name           string
		target         string
		acceptLanguage string
		want           string
	}{
		{name: "default tr", target: "/api/ai/auto-tag", want: "tr"},
		{name: "accept en simple", target: "/api/ai/auto-tag", acceptLanguage: "en", want: "en"},
		{name: "accept en-US weighted", target: "/api/ai/auto-tag", acceptLanguage: "en-US,en;q=0.9,tr;q=0.8", want: "en"},
		{name: "accept tr-TR weighted", target: "/api/ai/auto-tag", acceptLanguage: "tr-TR,tr;q=0.9,en;q=0.8", want: "tr"},
		{name: "query en overrides header tr", target: "/api/ai/auto-tag?lang=en", acceptLanguage: "tr-TR", want: "en"},
		{name: "query tr overrides header en", target: "/api/ai/auto-tag?lang=tr", acceptLanguage: "en-US", want: "tr"},
		{name: "unknown falls back to tr", target: "/api/ai/auto-tag", acceptLanguage: "de-DE,fr;q=0.8", want: "tr"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest("POST", tc.target, nil)
			if tc.acceptLanguage != "" {
				req.Header.Set("Accept-Language", tc.acceptLanguage)
			}
			got := requestLang(req)
			if got != tc.want {
				t.Fatalf("requestLang() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestAIOutputLangRuleAndVoice(t *testing.T) {
	enRule := aiOutputLangRule("en")
	if !strings.Contains(enRule, "ENGLISH") || !strings.Contains(enRule, "Turkish taxonomy") {
		t.Fatalf("unexpected en rule: %s", enRule)
	}
	if trRule := aiOutputLangRule("tr"); trRule != "" {
		t.Fatalf("expected empty tr rule, got: %q", trRule)
	}
	if gardropVoiceFor("en") != gardropVoicePromptEn {
		t.Fatalf("expected English voice prompt")
	}
	if gardropVoiceFor("tr") != gardropVoicePrompt {
		t.Fatalf("expected Turkish voice prompt")
	}
}
