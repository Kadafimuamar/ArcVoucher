#!/usr/bin/env python3
"""Two-pool constant-product arbitrage sizing, stdlib only.

Pool A and Pool B both hold token X and token Y. You spend Y in pool A
to buy X, then sell that X in pool B for Y. The script finds the input
size that maximises profit by ternary-style search over a bracket, and
prints a size table so the price-impact curve is visible.

Run: python3 amm_sizing.py
"""

GAMMA = 0.997  # 0.3% swap fee kept in the pool


def amount_out(amount_in: float, reserve_in: float, reserve_out: float,
               gamma: float = GAMMA) -> float:
    """Constant-product output for a given input, fee applied to input."""
    effective = gamma * amount_in
    return reserve_out * effective / (reserve_in + effective)


def round_trip(y_in: float, pool_a: tuple, pool_b: tuple) -> tuple:
    """Spend y_in of Y in pool A, sell the X received in pool B.

    pool_a / pool_b are (reserve_x, reserve_y). Returns (x_bought,
    y_received, profit)."""
    ax, ay = pool_a
    bx, by = pool_b
    x_bought = amount_out(y_in, ay, ax)
    y_received = amount_out(x_bought, bx, by)
    return x_bought, y_received, y_received - y_in


def optimal_input(pool_a: tuple, pool_b: tuple, hi: float) -> tuple:
    """Golden-section search for the profit-maximising input in [0, hi]."""
    lo = 0.0
    inv_phi = (5 ** 0.5 - 1) / 2
    c = hi - inv_phi * (hi - lo)
    d = lo + inv_phi * (hi - lo)
    for _ in range(200):
        if round_trip(c, pool_a, pool_b)[2] < round_trip(d, pool_a, pool_b)[2]:
            lo = c
        else:
            hi = d
        c = hi - inv_phi * (hi - lo)
        d = lo + inv_phi * (hi - lo)
    y_star = (lo + hi) / 2
    return y_star, round_trip(y_star, pool_a, pool_b)[2]


def main() -> None:
    # Pool A prices X at 1.00 Y. Pool B prices X at 1.02 Y: a 2% gap.
    pool_a = (100_000.0, 100_000.0)
    pool_b = (100_000.0, 102_000.0)

    print(f"{'Y in':>10} {'X bought':>12} {'Y received':>12} {'profit':>10}")
    for y_in in (100, 350, 500, 1_000, 2_000, 5_000, 10_000):
        x, y, p = round_trip(y_in, pool_a, pool_b)
        print(f"{y_in:>10,.0f} {x:>12,.4f} {y:>12,.4f} {p:>10,.4f}")

    y_star, p_star = optimal_input(pool_a, pool_b, hi=20_000.0)
    print(f"\nOptimal input: {y_star:,.2f} Y -> profit {p_star:,.4f} Y")
    print("Note: profit turns negative well before the gap is 'used up'.")
    print("Subtract gas (paid in RBTC on Rootstock) before trading.")


if __name__ == "__main__":
    main()
