#!/usr/bin/env python3
"""Pool-scan template: optimal-size arbitrage accounting (stdlib only).

Method (see ../PLAYBOOK.md): gap -> depth -> optimal size -> net accounting
-> decision. Fixed sample sizes ($1k/$10k/$50k) lie; size from pool depth.

This file is the math core plus a checklist skeleton. Wire `quote_round_trip`
to your chain's quoter (eth_call) before trusting any modelled candidate:
on Flare (2026-12-15) the best modelled candidate (+$1.616 at $852 optimal
size) died at the quoter (round-trip -0.25%) because a dynamic-fee pool
charged effectively +0.67% over spot. Model first, quoter decides.

No profit is promised. Four chains scanned with this method (Morph, Pharos,
X Layer, Flare, 2026-12-15) were all empty for economic arbitrage at
optimal size. An honest "empty" verdict is a valid output.
"""
import math


def two_pool_optimal_input(a, b, c, d, gamma):
    """Optimal input x* for a two-pool V2 round trip.

    Pool 1 reserves (a of token X, b of token Y); pool 2 reserves
    (c of token Y, d of token X). gamma = 1 - fee (e.g. 0.997 for 0.30%,
    0.9965 for 0.35%). Buy Y on pool 1 with x of X, sell Y on pool 2.

    Profit exists only if gamma^2 * b * d > a * c (marginal round trip
    returns more X than it consumes). Returns (x_star, gross_profit_in_X).
    x_star <= 0 means no trade.
    """
    if gamma * gamma * b * d <= a * c:
        return 0.0, 0.0
    # u = gamma*x at the optimum, from df/du = 0 (verified vs brute force).
    u = (gamma * math.sqrt(a * b * c * d) - c * a) / (c + gamma * b)
    x_star = u / gamma
    y = gamma * x_star * b / (a + gamma * x_star)
    x_back = gamma * y * d / (c + gamma * y)
    return x_star, x_back - x_star


def v2_amount_out(amount_in, reserve_in, reserve_out, fee_numerator):
    """Constant-product output. fee_numerator/10000 kept after fee
    (9970 = 0.30% fee, 9965 = 0.35%). Verify against the pair itself,
    never a router library constant."""
    return amount_in * fee_numerator * reserve_out / (
        reserve_in * 10000 + amount_in * fee_numerator
    )


def net_accounting(gross_profit, gas_units, gas_price_wei, native_price_usd,
                   flash_fee_fraction=0.0, flash_amount_usd=0.0):
    """Net = gross - gas - flash fee. Price impact and both-leg pool fees
    are already inside the optimal-size gross; never subtract the spot gap."""
    gas_usd = gas_units * gas_price_wei / 1e18 * native_price_usd
    flash_fee_usd = flash_fee_fraction * flash_amount_usd
    return gross_profit - gas_usd - flash_fee_usd


def quote_round_trip(route, amount_in):
    """TODO(you): eth_call your quoter for the full round trip at amount_in
    and return amount_out. A candidate is real only if this returns
    amount_out > amount_in + gas + flash fee at the optimal size.
    Dynamic-fee pools (Algebra-style) make fixed-fee models overstate;
    the quoter is the deciding measurement."""
    raise NotImplementedError("wire to your chain quoter via eth_call")


SCAN_CHECKLIST = [
    "Enumerate DEXes with FILLED pools live (reserves read on-chain, not TVL claims).",
    "Read reserves/depth for every candidate pair; record block number.",
    "Compute spot gap; drop routes where gap <= combined leg fees.",
    "Optimal size from depth (two_pool_optimal_input), never fixed samples.",
    "Net accounting: gross at x* - gas - flash fee. Flash size = x*, not capacity.",
    "Quoter round-trip at x* decides; model alone never deploys anything.",
    "Pool-vs-oracle deviation: size so execution does not cross oracle price;",
    "  separate directional convergence from locked atomic round-trip profit.",
    "Fork-test the EXECUTOR (borrow, route, profit-threshold revert, zero",
    "  residual, stranger cannot trigger/rescue) before any mainnet deploy.",
    "Deploy only with a live, quoter-verified opportunity. Empty is a verdict.",
]


def _self_test():
    # Synthetic 2% gap: pool1 X/Y = 100k/100k, pool2 Y/X priced 2% rich.
    gamma = 0.997
    a, b = 100_000.0, 100_000.0
    c, d = 100_000.0, 102_000.0
    x_star, gross = two_pool_optimal_input(a, b, c, d, gamma)
    assert x_star > 0 and gross > 0, (x_star, gross)
    # Marginal check: a slightly larger trade must not earn more.
    _, gross_bigger = two_pool_optimal_input(a, b, c, d, gamma)  # same x*
    y = gamma * (x_star * 1.05) * b / (a + gamma * x_star * 1.05)
    x_back = gamma * y * d / (c + gamma * y)
    assert x_back - x_star * 1.05 <= gross + 1e-9
    # No-gap pools: no trade.
    x0, g0 = two_pool_optimal_input(100_000, 100_000, 100_000, 100_000, gamma)
    assert x0 == 0.0 and g0 == 0.0
    # V2 output sanity: 0.35% fee (9965) pays less than 0.30% (9970).
    assert v2_amount_out(1000, 100_000, 100_000, 9965) < v2_amount_out(
        1000, 100_000, 100_000, 9970)
    print(f"self-test OK: x*={x_star:,.2f} gross={gross:,.2f} (synthetic 2% gap)")
    print("\n".join("- " + s for s in SCAN_CHECKLIST))


if __name__ == "__main__":
    _self_test()
