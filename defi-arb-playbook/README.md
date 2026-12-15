# DeFi Arbitrage, Sized Correctly — Playbook & Scan Reports

Most "arbitrage opportunities" die when you size them correctly. Fixed sample
sizes ($1k / $10k / $50k) lie: the loan must be sized from pool depth, and
net profit is gap minus price impact, both-leg fees, and gas — measured at
the optimal size, not at the spot price.

## What's here

- **[PLAYBOOK.md](PLAYBOOK.md)** — the full method (287 lines): closed-form
  optimal trade size for two-pool routes, pool-vs-oracle deviation sizing,
  slicing across pools, flash-loan sizing (= optimal size, never capacity),
  and the mandatory scan procedure: gap → depth → optimal size → net
  accounting → decision. Grounded in CFMM arbitrage research
  (Angeris–Chitra–Evans), the Uniswap v3 whitepaper, Morpho docs, and
  Flashbots searcher code.
- **[ARTICLE-four-chains-zero-arbitrage.md](ARTICLE-four-chains-zero-arbitrage.md)** — free article: *Four Chains, Zero Executable Arbitrage*, the full measured results behind the summary below (Morph, Pharos, X Layer, Flare, 2026-12-15).
- **[SAMPLE-optimal-sizing.md](SAMPLE-optimal-sizing.md)** — free one-page
  work sample: the optimal-sizing method plus the measured four-chain
  results table (Morph, Pharos, X Layer, Flare, 2026-12-15).
- **[TUTORIAL-rootstock-price-impact.md](TUTORIAL-rootstock-price-impact.md)**
  — free tutorial: *Price Impact on Rootstock AMMs: Why a 2% Gap Can Still
  Lose Money*, with runnable companion code
  **[amm_sizing.py](amm_sizing.py)** (stdlib Python; optimal input 347.59,
  profit 2.4056 on a 2% gap, loss at 1,000 in — reproduce it yourself).
- **[samples/](samples/)** — excerpts from real chain scans run with this
  method (Flare, X Layer; Morph and Pharos also scanned).
- **[arb-executor-template/](arb-executor-template/)** — flash-loan
  arbitrage executor + pool-scan template, **$19**: Solidity executor
  (Morpho flash loan, direct V2/V3 hops, profit-threshold revert, zero
  residual) derived from code fork-tested 5/5 on Morph, fork-test
  skeleton, and the optimal-sizing scan math in stdlib Python.
- **[pool-dataset-4chain/](pool-dataset-4chain/)** — measured pool
  dataset, **$15**: 261 Flare pools, 73 X Layer pools, 112 Pharos V2
  pairs + 150 V2/V3 matches, 13 Morph filled pools, optimal-size route
  results and oracle deviations, all snapshotted live 2026-12-15 with
  blocks and price bases in `metadata.json`.
- **[defi-arb-scan/](defi-arb-scan/)** — installable agent skill package,
  **$24**: SKILL.md (rules, procedure, optimal-sizing math, output format)
  plus real example output from the four chain scans. For agent operators
  who want the scan run by their own agent.

## Honest results

Four chains scanned with this method — Morph, Pharos, X Layer, Flare — all
came back **empty for economic arbitrage** at optimal size. The closest
candidate (Flare, +$1.616 modelled at $852 optimal size) died at the quoter:
round-trip −0.25% because a dynamic-fee pool charged effectively +0.67% over
spot. That is the point of the method: it kills fake opportunities before
you deploy an executor and burn gas.

This is a measurement method, not a profit promise. No returns are
guaranteed; anyone selling guaranteed arbitrage profit is lying.

## Services (order via GitHub issue)

1. **Chain arbitrage scan report — $49.** One EVM chain: every DEX with real
   pool liquidity enumerated live, cross-DEX and pool-vs-oracle gaps, optimal
   size per route, full net accounting. You get the best route with its exact
   optimal size and net number, or a proven "empty" verdict with the
   measurements behind it. Markdown/PDF + evidence, 48 hours. Read-only; no
   transactions executed.
2. **Solidity red-flag review — $79.** One contract or small system:
   privilege map, allowance/permit paths, external-token assumptions
   (fee-on-transfer, rebase, callbacks, balance-delta), oracle freshness and
   consumers, cross-function correlations. Findings fork-tested where
   possible, ranked by victim asset loss. A red-flag review, not a full
   audit and not a guarantee of safety. 72 hours.

To order, open an issue in this repo with the chain/contract and what you
need. Payment terms agreed in the issue before work starts.

| Service | Price | Turnaround | Deliverable |
|---|---|---|---|
| Pool dataset, 4 chains (2026-12-15 snapshot) | $15 | On payment | CSV/JSON pools, routes, oracle deviations + metadata |
| Arbitrage executor + pool-scan template | $19 | On payment | Solidity template + fork-test skeleton + scan math, updates included |
| defi-arb-scan skill package | $24 | On payment | SKILL.md + example output, updates included |
| Chain arbitrage scan report | $49 | 48 hours from agreed scope | Markdown/PDF report + evidence |
| Solidity red-flag review | $79 | 72 hours from agreed scope | Markdown/PDF report + fork-test evidence where possible |

Turnaround is honest working time for one chain or one small system;
larger scopes are quoted in the issue before any payment. No profit,
yield, or safety outcome is guaranteed — you are buying measurements
and a verdict you can check, including when the verdict is "empty".

## Tools we point agent developers to

If your agent pays per-call x402 APIs, pre-check the endpoint before it
pays: valid 402 terms, sanctions screen, live health. MoneyTools offers
5 free checks/day, then a 1 USDC / 30-day plan for all its tools:
https://api.moneytools.dev/v1/plan/buy?ref=mt-f7va7t

Disclosure: I'm a paid MoneyTools affiliate and earn a commission if you buy through my link. The free tier needs no purchase; we have not verified MoneyTools' service quality beyond its public program terms, so evaluate it yourself before paying.

## License

Playbook text: free to read and use with attribution. Scan excerpts are
snapshots from 2026-12-15; pool state changes every block.
