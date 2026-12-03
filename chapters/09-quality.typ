#import "../template.typ": *

= Tests and quality checks <quality>

#table(
  columns: (auto, auto, 1fr),
  [Level], [Where], [What it covers],
  [Unit], [`musicus-api`], [Encoding round trips including coordinate extremes, size of a typical page, rejection of malformed layers, merge cases, `double_option` and roles.],
  [Unit], [`musicus-server`], [Blob store (hashing, deduplication, size limit, cleanup), LRU cache, login limiter, cookie parsing, PDF processing, FTS query building, date validation.],
  [Unit], [`musicus-web`], [On the host, without a browser: the connection state machine (banners, when a reload is safe), error texts, and the order, search and suggestions of lists (picker, tag suggestions, part names, import and library lists) with a comparison the test chooses.],
  [Integration], [`musicus-server/tests/api.rs`], [The full router against a temporary data directory: login, sessions and CSRF; access control and 404s; Range and ETag; upload versioning; annotation revisions, conflicts, privacy and migration; programmes and search; user administration.],
  [End to end], [`e2e/smoke.mjs`], [Playwright drives Chromium against a running server: admin set-up, upload, groups, invites, search, prefetch, rendering, drawing, saving, reload, page turns, privacy, and no browser errors.],
  [End to end], [`e2e/german.mjs`], [The browser asks for German: German texts, part names with German key names, dates, search and sorting with umlauts.],
  [End to end], [`e2e/pseudo.mjs`], [Pseudo-locale run: every visible text comes from the message catalogue, no button text overflows.],
  [End to end], [`e2e/outage.mjs`], [Open clients while the server stops, starts again or the network is lost: pending markings are saved, banners appear and disappear (@updates-clients).],
)

Commands:

```sh
cargo test
cargo clippy --all-targets
cargo clippy -p musicus-web --target wasm32-unknown-unknown
scripts/run-e2e.sh smoke    # also german, pseudo, outage: fresh server, as in CI
```

The integration tests call the router directly (`tower::ServiceExt::oneshot`)
without opening a port, so they run in parallel and need no set-up.

The client's unit tests run on the host, where every call into the browser's
JavaScript fails. Client logic that needs a browser function therefore gets
it as a parameter: functions that sort take the comparison, the client passes
the browser's collator, and a test passes its own. The tests run the code the
browser runs, with no second code path for the host; the browser's
language-specific order itself is checked only by the end-to-end test
`e2e/german.mjs`.

== Continuous integration <quality-ci>

Every pull request, the merge queue and every push to `main` run the
workflow `Tests` (`.github/workflows/tests.yml`). The Rust tests run once,
instrumented for line coverage (cargo-nextest with cargo-llvm-cov); in
parallel a release build of the web client and an instrumented release build
of the server are made, and each browser test runs against them in a job of
its own (Chromium; `smoke` also in Firefox, which does not block). Every
server process started by a browser test writes a coverage profile when it
stops. The job `tests` then collects every result:

- *Report.* `scripts/test-report.py` lists every test with its state, compares
  them with the last successful run on `main` (newly failing, still failing,
  fixed, no longer run, new), and adds line coverage per crate and the
  requirement coverage. A line counts as covered when the Rust tests or the
  server during the required browser tests reached it; the report shows both
  parts and the total. The browser code itself (the WebAssembly client and the
  pdf.js bridge) is not measured. The requirement coverage is the share of
  implemented or verified must/should requirements that name a test
  (`verified_by`), and whether that test passed. Proposed and accepted
  requirements are not counted. The full report is the
  job summary; a short one is a comment on the pull request, updated in place.
- *Merge gate.* The job `tests` is the required check. It fails when a test
  failed, when a test passed only on its retry (flaky), when a doctest failed,
  or when results are missing because a build or job failed.

*History of `main`.* After every push to `main`, the job `history` shows the
last 15 runs in the issue "Tests on main" (label `test-history`, pinned):
key figures, tests per run with the result of each run, the tests that were
not always green, the change of line coverage per run (compared only between
runs that measured it the same way), coverage per crate,
and the requirement coverage per goal (each requirement counted for every
goal it refines, through its feature). The charts are SVG files drawn by
`scripts/test-history.py`. They live on the branch `test-history` together
with the report of each of the 15 runs, so the history does not depend on
workflow artifacts, which GitHub deletes after 90 days. That branch is a
single commit, replaced on every run. Runs on `main` are not cancelled by a
newer push, so every commit has a result. The job only informs: a failure
there does not fail the run.

*Documentation.* The workflow `Agent docs` (`.github/workflows/agent-docs.yml`,
required check `check`) runs `docs/agents/check.py --since <base>` on every
pull request and in the merge queue; the release pipeline runs it too. Besides
the consistency of the agent documentation it checks that the documentation
moves with the change: changed code needs a change under `docs/agents/`
(locally a reason in `AGENT_DOCS_UNCHANGED` turns this error into a warning; CI
does not set it). An added, changed or removed design decision in
`docs/agents/decisions.md` without a new pointer of this document's submodule
(`docs/technical`) gives a reminder, shown as a warning on the pull request, to
check whether this document describes it. It never fails: not every decision
changes what this document says, but each one must be checked. The
optional pre-commit hook (`.githooks/pre-commit`) runs the same checks on the
staged changes.

== Prototypes

`prototypes/` contains the benchmarks that tested the design's
assumptions (burst downloads, access check cost, annotation sizes, Argon2
cost, hayro speed and size, SQLite versus PostgreSQL). They are not built
with the workspace and not part of the product; they are kept so the
numbers quoted in this document can be reproduced.
