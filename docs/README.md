# Building the documentation

```bash
julia --project=docs -e 'using Pkg; Pkg.develop(path="."); Pkg.instantiate()'
julia --project=docs docs/make.jl
```

## Saved results

A page runs its `@example`, `@repl`, `@setup` and `@eval` blocks only if their code has changed
since its last run. Otherwise the build shows the saved results. Nothing is to be written in the
pages for this. The mechanism is in [`saved_results.jl`](saved_results.jl).

- **What makes a page run again**: a change in the code of one of its blocks, hidden lines
  included; a change in `src/` or in [`page_setup.jl`](page_setup.jl) (packages loaded,
  helpers) makes every page run again. The text of the page does not count, nor do the bounds of
  `Project.toml` and the versions installed: after such a change, ask for a full run.
- **The page is the unit**, since its blocks share their variables. Several short pages are
  better than a long one.
- **Pages run in parallel**, each in one of several processes, the longest first. A page must
  load what it uses, and not count on another page having run before it.
- **Never saved**: the pages that describe the build (`versioninfo()`, `Pkg.status()`).
- **GPU**: results computed without a GPU are replaced when a machine with a GPU builds the
  site. A full run on a machine without a GPU runs these pages as a test, and keeps the results
  of the GPU. With a GPU, the pages that use it run one after the other.

The results are in `docs/.results/`, git-ignored, one JSON file per page, and shared through the
branch `docs-results`. That branch has a single commit, replaced at each update. A local build
reads it and never writes to it. The page "About" of the site gives the date, the commit and the
versions of the results of each page.

| Variable | Values |
| :--- | :--- |
| `DOCS_RESULTS` | `auto`: run the pages whose code has changed (default); `all`: run every page; `off`: let Documenter run every page, one by one |
| `DOCS_WORKERS` | number of processes; by default, from the cores and the free memory |
| `DOCS_OFFLINE` | `true`: do not read the branch `docs-results` |

On CI:

| Build | Pages run | Results published |
| :--- | :--- | :--- |
| pull request | those whose code has changed, or all after a change in `src/` | no |
| pull request of a release (branch `release/...`) | all | yes |
| push to `main` | those whose code has changed, or all after a change in `src/` | yes |
| every week, or started by hand on `main` | all | yes |
| tag | those whose code has changed, or all after a change in `src/` | no |
