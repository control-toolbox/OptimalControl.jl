# Documentation probes

The documentation executes its code when it is built, and checks known values with hidden
`@assert`s. That is the first place to check a claim: an executed block, visible or hidden,
or a `@setup` block.

Some claims cannot be executed by the docs build. The probes in this directory check them:

- errors raised when a package is **not** loaded (the build process loads them all);
- behaviour that needs another environment (for instance, an integrator package the docs
  environment does not have);
- rules about a user session (what must be defined before a `@def` block);
- the absence of output (`display=false`);
- external URLs written in the sources.

A probe can also repeat a claim that the page already checks, when the claim depends on
upstream behaviour that may change between two pull requests: the weekly run then catches it.
`solve_tips.jl` does so for the [Tips](../src/solve/tips.md) page, whose examples show solves
that fail and their fix.

## Running them

```bash
julia --project=docs docs/probes/run.jl          # all probes
julia --project=docs docs/probes/run.jl links    # only the probes whose name contains "links"
```

Each probe runs in a fresh Julia process. Some download packages into a temporary
environment the first time, and `links.jl` needs the network.

## In CI

The probes are not part of `CI.yml` nor of the docs build: they are slow, and a failure does
not mean the site is wrong to build. `DocsProbes.yml` runs them:

- **on request**, from the Actions tab (`workflow_dispatch`) or with the label `run probe` on
  a pull request;
- **every Monday** (04:00 UTC). A failure opens an issue labelled `probe-failure` (none if one
  is already open): an upstream fix has landed, and the page can drop its caveat.

Run them by hand too at the start of a review pass, after a refresh of the docs
`Manifest`/compat, and before a release.

## Writing a probe

- One file per page or section, named after it: `<page>_<topic>.jl`.
- The header names the page, the claim it checks, and, for a known upstream bug, the issue.
- Start with `include("common.jl")`, then check each claim with `check(cond, claim)`, which
  prints the claim, or throws when it does not hold.
- A probe for a known bug checks the **current** behaviour. When the bug is fixed upstream,
  the probe fails: update the page (drop its one-line note) and the probe.
