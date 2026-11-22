package api

import (
	"context"
	"net/http"
	"time"

	"github.com/vizkid/burns/internal/catalog"
)

// modelsLimit bounds GET /models, so spawn gets an error instead of a hang
// (docs/SPEC.md, GET /models). Spawn's own client gives up after 5 seconds.
var modelsLimit = 3 * time.Second

// models answers what each account can run on this host. It reads the CLIs'
// own files and runs nothing.
func (s *Server) models(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), modelsLimit)
	defer cancel()
	seen, err := s.Store.SeenModels(ctx)
	if err != nil {
		http.Error(w, "read models: "+err.Error(), http.StatusServiceUnavailable)
		return
	}
	entries := []catalog.Entry{}
	for _, a := range s.Config.Accounts {
		home := s.Config.HomeDir(a)
		over := catalog.Override{}
		if a.Launch != nil {
			over = catalog.Override{Model: a.Launch.Model, Effort: a.Launch.Effort}
		}
		if a.Provider == "claude" {
			m := seen[[2]string{a.Provider, a.Name}]
			entries = append(entries, catalog.Claude(home, a.Name, m.Models, m.Thread, over))
		} else {
			entries = append(entries, catalog.Codex(home, a.Name, over))
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"host": s.Host, "accounts": entries})
}
