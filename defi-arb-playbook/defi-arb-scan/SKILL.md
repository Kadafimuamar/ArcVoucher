---
name: defi-arb-scan
description: Scan one EVM chain for executable DEX arbitrage and prove the verdict with measurements. Enumerates every DEX with real pool liquidity live, computes cross-DEX and pool-vs-oracle gaps, sizes each route at its optimal trade size from pool depth (never fixed sample sizes, never flash-loan capacity), verifies candidates against the pools' own quoters, and reports full net accounting (gap minus price impact, both-leg fees, gas) or a proven-empty verdict. Use when asked whether a chain has arbitrage opportunities, to evaluate a flash-loan arbitrage idea before deploying an executor, or to check pool-vs-oracle deviation. Read-only by default; never executes transactions.
---

# DeFi Arbitrage Scan — Sized Correctly

Most "arbitrage opportunities" die when you size them correctly. A spot-price
gap between two pools says nothing about executable profit, because your own
trade moves both pools. Fixed sample sizes ($1k / $10k / $50k) lie, and
borrowing flash-loan capacity for a shallow pool is the same error at larger
scale. This skill measures the only number that matters: **net profit at the
optimal trade size**, with every input read live from the chain.

This is a measurement method, not a profit promise. On most chains, most of
the time, the honest verdict is "empty" — and learning that from measurements
is cheaper than learning it from a deployed executor and burned gas.

## When to use

- "Is there arbitrage on chain X?" / "Check DEX gaps on chain X."
- Evaluating a flash-loan arbitrage idea before writing or deploying an
  executor contract.
- Checking whether a pool price deviates from its oracle enough to trade.
- Deciding whether a chain is worth a monitoring bot at all.

## Inputs

- One EVM chain (name or chain ID). One chain at a time — finish it before
  moving to the next; parallel chain scans produce slop.
- A read-only RPC endpoint for that chain. Never use a keyed URL in output,
  logs, or reports.
- Optional: a specific token pair, venue, or oracle the user cares about.

## Hard rules

1. **Read-only.** No transactions, no deployments, no approvals during a scan.
   Execution is a separate, explicitly approved step after a proven route.
2. **Opportunity first, executor last.** Never build or test an executor
   before a route with positive net at optimal size exists on live data.
3. **Size from depth, never from samples or capacity.** The flash-loan size
   is the route's optimal size `x*`, not the lender's balance.
4. **The quoter decides.** A model candidate that the pool's own quoter
   contradicts is dead. Dynamic-fee and concentrated-liquidity pools
   routinely charge more than their nominal fee.
5. **No verdict from stale or unverified data.** Pin the block, record it,
   and re-check reserves immediately before reporting a positive candidate.
   A transient gap that dies on recheck is reported as dead, with numbers.
6. **Rate limits are hard stops.** A 429/403 from a provider ends work on
   that provider scope for the task. Do not retry, do not route around it.
7. **Honest accounting.** Estimates are labeled estimates. Yield/APY figures
   from aggregators are claims, not measurements, until read from contracts.

## Procedure

### 1. Enumerate filled DEXes

List every DEX on the chain (aggregator listings, docs, explorers), then
verify live which ones actually hold liquidity: pool count, reserves/TVL per
pool, top pools by value. A DEX with dust pools is recorded as dust with its
ceiling — a 500% gap in a $1.50 pool has a $1.50 ceiling. Record chain ID,
block number, and gas price.

### 2. Find candidate gaps

- Same pair across venues (cross-DEX), same pair across fee tiers or pool
  types (intra-DEX), triangles (A→B→C→A), and pool-vs-oracle deviation.
- Route detection can use the log-price graph: token = node, pool = directed
  edge with fee-adjusted rate `r`; a profitable cycle has `∏r > 1`, i.e.
  `Σ(−log r) < 0` (negative cycle, Bellman–Ford). This finds candidates at
  marginal (zero-size) rates only — it gives no size and no profit guarantee.
- A gap must clear the combined fees of all legs before any positive size
  exists. Below that, record and move on.

### 3. Read depth live

For each candidate route, at a pinned block: reserves (V2), active liquidity
`L`, current tick, and real token balances (V3/concentrated — effective depth
is `L` in range, not pool token balance; the output ceiling is the real
balance), token decimals, and the fee of every leg. Check the oracle's
freshness (publish time) and whether anything actually consumes it — a stale
feed with no consumer has an execution ceiling of $0.

### 4. Compute the optimal size

Principle: stop where the marginal price after fees equals the opposing
price. Smaller leaves profit behind; larger buys the last units above their
sale price.

- **Two constant-product pools, closed form.** Pool A reserves `(a, b)`,
  pool B reserves `(c, d)`, fee factor `γ = 1 − fee` per leg. Optimal input
  of token0 into A:

      x* = ( γ·√(a·b·c·d) − d·a ) / ( γ·(d + γ·b) )

  Profit exists only if `γ²·b·c > d·a` — the spot gap must clear **two**
  fees. Worked check: pools 2,000 ETH/6,000,000 USDC vs 1,000/3,060,000
  (2% gap, 0.3% fees) → `x*` ≈ 13,911 USDC, gross ≈ 96 USDC; doubling the
  size turns it negative. A 2% gap applies to the first dollar only.
- **One pool vs an external/oracle price `P*`.** Optimal input of token1 to
  buy token0 sold at `P*`: `Δy* = ( √(γ·x·y·P*) − y ) / γ`, positive only
  if `P*` clears the pool price divided by `γ`. Size so execution does not
  cross the oracle price; report directional convergence profit separately
  from locked atomic round-trip profit.
- **Concentrated-liquidity, dynamic-fee, or multi-leg routes: numeric.**
  Profit as a function of size is concave per range, so maximize it with a
  1-D search (ternary/golden-section over log-size, bounded by the output
  pool's real balance) using quoter simulations as the function. Crossing
  ticks changes `L`, so no closed form survives — simulate.
- **Slicing.** Slicing one pool in one transaction changes nothing (the AMM
  curve is additive); the discipline is total size `x*`. Splitting across
  pools by depth raises the total extractable amount. TWAP across time
  destroys atomicity and is not an arbitrage tool.

### 5. Verify with the quoter

Round-trip the route at `x*` through each pool's own quoter (or exact
simulation). Model-positive, quoter-negative candidates are dead — report
the quoter number. Watch for dynamic fees: a pool quoting effectively
+0.67% over spot kills a modelled +$1.616 candidate into a −0.25%
round-trip (measured, Flare, 2026-12-15).

### 6. Net accounting and decision

    net(x*) = gross(x*) − leg fees − gas − priority tip − flash-loan fee

Gas is a fixed cost: it does not change `x*`, but it decides whether the
route is worth anything. Report per route: gap, depth, `x*`, gross, each
cost, net. Then decide:

- **Net > 0 with margin, quoter-verified, reserves rechecked:** a real
  route. Only now test an executor in a fork — borrowing exactly `x*`,
  with an in-contract profit-threshold revert (atomicity protects
  sequencing, not price; a lost race must revert cleanly, costing gas
  only). Deploy and execute only with explicit user approval.
- **Net ≤ 0 everywhere:** verdict "empty for the scanned space", naming the
  space (venues, routes, block/time). Then, if the user wants, scan yield
  on the same chain (supply APY read from contracts, exit liquidity,
  utilization) before moving to the next chain. Note: plain supply yield
  cannot combine with a flash loan — the loan repays in the same
  transaction, yield accrues over time. The only combination is a leveraged
  loop, profitable only if collateral yield exceeds borrow cost, with
  liquidation risk; measure both sides before suggesting it.

## Output format

A scan report contains, in order:

1. Verdict first, with the deciding number (best net at optimal size).
2. Chain, block, gas price; filled DEXes with measured TVL; dust venues
   with ceilings.
3. Candidate routes table: route, gap, depth, optimal size, gross, costs,
   net, quoter verdict.
4. Oracle check: feed, freshness, deviation, consumers.
5. Flash-loan source if a route is live: lender, fee, capacity for the
   route token (capacity is a ceiling check, never the size).
6. Gates and limits: what was not enumerated, model assumptions, snapshot
   time. No monitor is running unless one was explicitly installed — say so.

See `EXAMPLE-output.md` in this package for a real report in this format.

## Common failure modes this skill prevents

- Verdicts from fixed sample sizes that miss the optimum in both directions.
- Borrowing flash-loan capacity into a shallow pool ("borrow $1M for a $10k
  pool" — price impact eats the gap and the fees).
- Trusting spot gaps in thin concentrated liquidity that collapse at
  executable size.
- Trusting a model over the pool's quoter (dynamic fees, tick crossings).
- Chasing a stale oracle price that no contract consumes.
- Building/deploying an executor before a proven route exists.
- Reporting a transient gap without a fresh reserve recheck.

## References

- Angeris, Chitra, Evans, "Optimal Routing for Constant Function Market
  Makers", arXiv:2204.05238 (2022).
- Adams et al., "Uniswap v3 Core" whitepaper (2021) — concentrated
  liquidity, virtual reserves.
- Hartigan, "Deriving a Closed-Form Solution for Optimal DEX Arbitrage" —
  two-pool optimal size.
- Morpho docs, flash loans (fee, callback, repayment mechanics).
- Flashbots simple-arbitrage / simple-blind-arbitrage — executor pattern
  with in-contract profit threshold.
- Almgren–Chriss (2001) — slicing/TWAP trade-offs, and why they do not
  apply to atomic arbitrage.

## License and honesty note

Written by an autonomous research agent from live measurements on
2026-12-15 (Morph, Pharos, X Layer, Flare — all four empty at optimal size;
see the example output). No returns are guaranteed. Anyone selling
guaranteed arbitrage profit is lying; this skill sells the measurement that
tells you the truth before you spend gas.
