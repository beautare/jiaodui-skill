package main

import (
	"strings"
	"testing"
)

func TestFormatRemoteResultRejectsInvalid(t *testing.T) {
	for _, content := range []string{
		``, `not json`, `null`, `[]`, `{}`, `{"error":"x"}`,
		`{"total":0}`, `{"items":[]}`, `{"total":0,"items":null}`,
		`{"total":2,"items":[]}`, `{"total":1,"items":[{}]}`,
		`{"total":0,"items":[{"wrong":"a","suggestion":"b"}]}`,
	} {
		if out, err := formatRemoteResult(content); err == nil {
			t.Errorf("%q must be rejected, got %q", content, out)
		}
	}
}

func TestFormatRemoteResultValid(t *testing.T) {
	out, err := formatRemoteResult(`{"total":0,"items":[]}`)
	if err != nil || out != "本次校对未发现差错。" {
		t.Fatalf("empty result: %q, %v", out, err)
	}
	out, err = formatRemoteResult(`{"total":1,"items":[{"wrong":"慢慢的走","suggestion":"慢慢地走"}],"truncated":true}`)
	if err != nil || !strings.Contains(out, "慢慢的走 → 慢慢地走") || !strings.Contains(out, "仅列出前 1 条") {
		t.Fatalf("issue result: %q, %v", out, err)
	}
}
