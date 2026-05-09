# jmeter-performance-suite

> Compact Apache JMeter performance suite — smoke + load profiles against a public REST API, parameterized via JMeter properties, gated by an automated threshold check, runnable on GitHub Actions and GitLab CI.

[![Performance](https://github.com/vladimirTarasencoo/jmeter-performance-suite/actions/workflows/perf.yml/badge.svg)](https://github.com/vladimirTarasencoo/jmeter-performance-suite/actions/workflows/perf.yml)
[![JMeter 5.6](https://img.shields.io/badge/JMeter-5.6-blue.svg)](https://jmeter.apache.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

## Why this exists

Most JMeter repos in the wild are a single `.jmx` checked into git with no thresholds, no CI, no parameterization, no idea how to run them in 2026. This is the opposite — a small, opinionated baseline that demonstrates how a pure-JMeter perf suite is actually wired into a delivery pipeline:

- **Two profiles only** — `smoke` (1 user × 60s, sanity gate) and `load` (10 users × 5min by default, parameterized for heavier runs). No stress/soak ceremony — those are environment-specific and should live next to the system under test, not in a portfolio template.
- **Threshold gating in CI** — `statistics.json` from the JMeter HTML dashboard is parsed by `scripts/check-thresholds.sh` and the pipeline fails if `p95`, `p99`, error rate, or throughput cross their gates.
- **Two CI providers, one pipeline** — GitHub Actions is the primary workflow; an equivalent `.gitlab-ci.yml` runs against a GitLab Runner using the official JMeter Docker image, demonstrating the same pipeline migrates without rewriting.

## Architecture

```mermaid
flowchart LR
  J[tests/*.jmx] -->|run.sh| R[results-*.jtl]
  D[data/*.csv] -.parameterizes.-> J
  R -->|jmeter -e -o| H[report-*/<br/>HTML dashboard]
  H -->|statistics.json| C[check-thresholds.sh]
  T[thresholds.json] -.gates.-> C
  C -->|exit 0/1| CI[GitHub Actions / GitLab CI]
```

## Tech stack

- **Apache JMeter 5.6.3** — pure, no plugins, no Taurus
- **Java 21** (Temurin in CI, OpenJDK 21 locally — required by JMeter)
- **bash + jq** for the threshold gate
- **CSV Data Set Config** for data-driven parameterization (search terms)
- **Target:** `https://api.practicesoftwaretesting.com` (public demo REST API)
- **CI:** GitHub Actions (matrix-ready) + `.gitlab-ci.yml` bonus

## Project structure

```
jmeter-performance-suite/
├── tests/
│   ├── smoke.jmx              # 1 user × 60s — sanity check
│   └── load.jmx               # 10 users × 5min (default) — load profile
├── data/
│   └── search-terms.csv       # parameterizes the search endpoint in load.jmx
├── scripts/
│   ├── run.sh                 # headless JMeter wrapper, generates HTML dashboard
│   └── check-thresholds.sh    # parses statistics.json, exits 1 on threshold breach
├── thresholds.json            # p95 / p99 / error_rate / throughput gates
├── .github/workflows/perf.yml # PR + nightly + workflow_dispatch
├── .gitlab-ci.yml             # equivalent pipeline for GitLab Runners
├── README.md
└── LICENSE
```

## Endpoints under test

Both profiles hit three read-path endpoints on `api.practicesoftwaretesting.com`:

| Path | Notes |
|---|---|
| `GET /products` | List endpoint — most common read |
| `GET /categories` | Taxonomy — usually cache-friendly |
| `GET /products/search?q=…` | Search — data-driven from `data/search-terms.csv` in `load.jmx` |

Each request asserts HTTP 200 (and smoke also asserts response time < 5s as a hard ceiling).

## Getting started

Local prerequisites:

- Java 21+ (`java --version`)
- Apache JMeter 5.6+ on `PATH` (`jmeter --version`) — or set `JMETER_HOME=/path/to/apache-jmeter` and the wrapper will find it
- `jq`

```bash
# Sanity check the suite (1 user, 60s)
scripts/run.sh smoke

# Run the load profile (10 users × 5min by default)
scripts/run.sh load

# Short variant for fast local iteration
scripts/run.sh load -Jthreads=3 -Jduration=30

# Gate on thresholds
scripts/check-thresholds.sh report-load
```

The HTML dashboard lands in `report-<plan>/index.html` — open it in any browser.

## Thresholds

`thresholds.json`:

```json
{
  "p95_ms": 1500,
  "p99_ms": 3000,
  "error_rate_pct": 1.0,
  "throughput_rps_min": 10
}
```

The check script reads the **`Total`** aggregate from the dashboard's `statistics.json` and compares each gate. CI applies the gate to the **load report only** — smoke is gated by per-sampler assertions inside the `.jmx` (status 200, response time < 5s) and intentionally has too few requests to be meaningfully throughput-gated.

Tighten thresholds **after** running a baseline against your real target — the defaults here are conservative for the public demo API.

## Distributed mode (real load testing)

For scenarios that exceed a single host's CPU/network, JMeter supports controller/worker mode:

```bash
# On each worker:
jmeter-server -Djava.rmi.server.hostname=<worker-ip>

# On the controller:
jmeter -n -t tests/load.jmx -l results.jtl -e -o report-load \
       -R worker1.lan,worker2.lan,worker3.lan \
       -Jthreads=200 -Jduration=900
```

Distributed runs are intentionally not exercised by CI in this template — they require dedicated infrastructure outside an ephemeral GitHub-hosted runner.

## Best practices applied

- **JMeter properties for everything tunable.** `${__P(threads,10)}`, `${__P(duration,300)}`, etc. — same `.jmx` runs for smoke / dev / staging / distributed without edits.
- **CSV Data Set Config for parameterization.** The search endpoint in `load.jmx` cycles through `data/search-terms.csv`, so 10 users don't all hit the same query.
- **Per-sampler assertions.** Status 200 on every request; response time < 5s on smoke. Failures are first-class results, not "samples that took too long".
- **Headless only.** GUI mode is documented but never used — JMeter GUI in CI is a known footgun (memory bloat, no batch reports).
- **Threshold gate is its own script.** `check-thresholds.sh` is portable bash + `jq`, runs identically on Linux runners, macOS dev machines, and the GitLab Docker image.
- **Two CI configs, one source of truth.** `.github/workflows/perf.yml` and `.gitlab-ci.yml` invoke the same `scripts/*.sh` — moving providers is a config change, not a rewrite.
- **Reports archived per run.** GitHub Actions artifacts and GitLab CI artifacts both keep the HTML dashboard for 14 days — failures are inspectable after the fact.
- **No Taurus, no plugins.** Pure Apache JMeter, so the suite ports cleanly to any JMeter 5.x environment without dependency management.

## License

MIT — see [LICENSE](LICENSE).
