package store

import (
	"context"
	"strings"
	"testing"
)

// docs/SPEC.md, "Wire protocol", GET /models: the models an account used come
// from an index, never from a scan of request.
func TestSeenModelsReadsAnIndex(t *testing.T) {
	s := open(t)
	rows, err := s.rdb.Query(`EXPLAIN QUERY PLAN ` + seenModelsQuery)
	if err != nil {
		t.Fatal(err)
	}
	defer rows.Close()
	var plan []string
	for rows.Next() {
		var id, parent, unused int
		var detail string
		rows.Scan(&id, &parent, &unused, &detail)
		plan = append(plan, detail)
	}
	if got := strings.Join(plan, "; "); !strings.Contains(got, "COVERING INDEX request_model") {
		t.Fatalf("plan %q does not use request_model", got)
	}
}

// A caller's deadline ends the query.
func TestSeenModelsStopsAtTheDeadline(t *testing.T) {
	s := open(t)
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	if _, err := s.SeenModels(ctx); err == nil {
		t.Fatal("a cancelled context must end SeenModels with an error")
	}
}
