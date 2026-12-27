This is a Blood package (`package.blood` + `.blood` files).
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk).

## Build approach

Tracer Bullet (mulai dari satu sesi IPv4 yang menampilkan video dan mengembalikan input, lalu perluas jalur yang sama).

## Incremental graph updates

- Before finishing any task that changes source, configuration, or documentation, use the Graphify skill in incremental mode (`/graphify . --update`) from the repository root. Run it once after the final edits, before committing if a commit was requested.
- Compare against `graphify-out/manifest.json` and Git status, including new files. Re-extract only added or modified inputs, prune deleted paths, and treat renames as removal plus addition. Skip the update when no inputs changed. Never use generated `graphify-out/` files as inputs.
- Check `.blood` files explicitly because Graphify can miss them. Use `blood map --sig` and the changed source to update affected symbols and relationships. Preserve unrelated graph data and leave concurrent work outside the task pending.
- Merge into `graphify-out/graph.json`, refresh `graph.html` and `GRAPH_REPORT.md`, and verify the affected entries. Advance the manifest only for processed inputs. If the graph or baseline is missing or the update fails, report it and preserve the last good outputs. Do not run a full rebuild unless explicitly requested.
