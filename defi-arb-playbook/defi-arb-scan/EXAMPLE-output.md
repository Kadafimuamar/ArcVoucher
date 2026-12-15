# Example output — four chains scanned with defi-arb-scan (2026-12-15)

Real measurements, condensed from the full scan reports. This is what the
skill produces: a verdict with the deciding number first, then the evidence.
All four chains came back empty — that is the normal result, and reporting it
honestly is the point.

## Summary

| Chain | Filled DEXes (measured live) | Best candidate at optimal size | Verdict |
|---|---|---|---|
| Morph (2818) | BulbaSwap only, TVL $7,350,026.94; MorFi ~$6.2k, AbstraDEX $1.50, rest dust/empty | AbstraDEX route: gross +$0.000545 at optimal size, net **−$0.00063** after gas | Empty |
| Pharos (1672) | Faroswap only (112 V2 pairs, 24 V3 pools with liquidity > 0) | WPROS/DLP ~509× spot gap, optimal size 0.00000565 WPROS, net **+$0.00020** once | Dust, not economic |
| X Layer | Uniswap V3 majors $16.92M, V4 ~$4.28M, Curve $600,772, PotatoSwap V2 $571,038 | Transient +$0.16 candidate died on fresh reserve recheck; oracle deviation −0.33%…+0.18%, inside fee band | Empty |
| Flare (14) | SparkDEX V4-Algebra $7,518,027, Enosys V3 $3,084,294, SparkDEX V3.1 $2,971,548, BlazeSwap $442,807 (261 pools) | Model +$1.616 at $852 optimal size; quoter round-trip **−0.25%** (dynamic fee effectively +0.67% over spot) | Empty |

## How the deciding numbers were produced

**Morph.** Cross-DEX gap WETH/USDT (MorFi vs BulbaSwap) was −0.044%, below
the 0.15% combined fees — no positive size exists. The only gross-positive
route sat in a $1.50 pool; optimal sizing put its gross at +$0.000545 and
gas (250k at the measured price ≈ $0.00118) buried it. The Pyth ETH/USD
feed on Morph was stale by ~462 days ($4,342.78 vs pool spot $1,370.30) with
no consumer contract — execution ceiling $0. Morpho flash loans on Morph:
0% fee, capacity 1,458,042 USDCa — recorded as a ceiling check, never as a
size. Yield fallback measured from contracts: Morpho USDC supply ≈ 2.58%
estimated APY, exit liquidity 1,458,042 USDC.

**Pharos.** A ~509× price gap between Faroswap V2 and V3 WPROS/DLP pools was
real in production — and worthless: the V3 pool held ~0.0028 WPROS, so the
optimal trade was 0.00000565 WPROS and the one-time net was +$0.00020 before
any deployment cost. Percentage gaps without depth are marketing, not
opportunities. Morpho flash fee 0%; supply yield ≈ 7.02% estimated on USDC.

**X Layer.** Deep venues, tight prices. Stable routes lost at every size
(e.g. Uniswap↔Curve at $10k: gross −$3.46); a transient +$0.16 candidate
died when reserves were rechecked fresh — the recheck rule exists for
exactly this. Pool-vs-oracle deviation sat inside the fee band, so
convergence trades were negative at optimal size.

**Flare.** The best model candidate (FXRP→USDT0→FXRP across SparkDEX
V3.1/V4) showed +$1.616 at an $852 optimal size. The pools' own quoter
returned 100 FXRP → 73.629 USDT0 → 99.748 FXRP: −0.25%. The Algebra pool's
dynamic fee charged effectively +0.67% over spot, which the fixed-fee model
could not see. Model proposes, quoter disposes. FTSO oracle was fresh
(0–1 s); liquid-pool deviation −0.16%…−0.64% did not clear fees cleanly.

## Verdict format

Each chain report ends with: the scanned space (venues, routes, block),
the best net number, what was not covered, and whether anything is
monitoring (in these scans: nothing — snapshots only, no monitor installed).
No executor was deployed on any chain, because no route survived sizing,
quoter verification, and gas. That sequence — opportunity first, executor
last — is the skill.
