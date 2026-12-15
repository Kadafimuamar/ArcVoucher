// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// @title ArbExecutorTemplate
/// @notice Minimal flash-loan arbitrage executor template. Flash-loans from
///         Morpho Blue (0% fee on chains where Morpho Blue is deployed;
///         repayment is pulled via transferFrom after onMorphoFlashLoan),
///         runs a caller-supplied route of V2-pair / V3-pool hops, reverts
///         unless net profit in the flash token reaches minProfit, sends
///         profit to owner, leaves no residual. Owner-only trigger/rescue.
///
///         Provenance (honest): derived from an executor fork-tested 5/5 on
///         Morph (chain 2818, BulbaSwap V2/V3, block pin 31,433,465,
///         2026-12-15) — clean revert on a losing route, exact Morpho
///         repayment and zero residual on a forced-profit route, stranger
///         execute/rescue reverted. This template changes exactly two
///         things vs that proven code: the contract name, and the V2 fee
///         is a per-hop parameter (feeNumerator/10000) instead of the
///         hardcoded BulbaSwap 9965. Re-run your own fork tests on your
///         chain/venues before any mainnet deploy. This is a template,
///         not a profit promise: the four chains scanned with the
///         companion method (Morph, Pharos, X Layer, Flare) were all
///         empty for economic arbitrage at optimal size.
///
///         Venue lessons baked in (measured 2026-12-15):
///         - Never assume a router library's fee constant matches the
///           pair's: BulbaSwap pairs charge 0.35% (9965/10000) while its
///           SwapRouter02 V2 library still uses 997/1000, so every V2
///           swap through it reverts. This contract swaps V2 pairs
///           directly and takes the fee as an explicit per-hop input.
///         - Universal Router residuals are sweepable by strangers: this
///           contract does not use UR and never leaves balances behind.
///         - Size the flash loan from pool depth (optimal size), never
///           from Morpho capacity. See scan/pool_scan_template.py.

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
}

interface IMorpho {
    function flashLoan(address token, uint256 assets, bytes calldata data) external;
}

interface IV2Pair {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;
}

interface IV3Pool {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function swap(
        address recipient,
        bool zeroForOne,
        int256 amountSpecified,
        uint160 sqrtPriceLimitX96,
        bytes calldata data
    ) external returns (int256 amount0, int256 amount1);
}

contract ArbExecutorTemplate {
    struct Hop {
        address venue; // V2 pair or V3 pool
        bool isV3;
        address tokenIn;
        address tokenOut;
        uint256 feeNumerator; // V2 only: fee = 1 - feeNumerator/10000 (e.g. 9970 = 0.30%, 9965 = 0.35%)
    }

    address public immutable owner;
    address public immutable morpho;

    // Transient execution state (single in-flight flash loan).
    bool private _inFlash;
    address private _activePool;

    uint160 private constant MIN_SQRT_RATIO_PLUS_ONE = 4295128740;
    uint160 private constant MAX_SQRT_RATIO_MINUS_ONE = 1461446703485210103287273052203988822378723970341;

    event Executed(address indexed flashToken, uint256 flashAmount, uint256 profit);
    event Rescued(address indexed token, uint256 amount);

    error NotOwner();
    error NotMorpho();
    error NotActivePool();
    error BadRoute();
    error InsufficientProfit(uint256 finalBalance, uint256 required);
    error TransferFailed();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(address morpho_) {
        owner = msg.sender;
        morpho = morpho_;
    }

    receive() external payable {}

    /// @notice Trigger one arbitrage. Route must start and end in flashToken.
    /// @param flashToken token borrowed from Morpho (check live Morpho
    ///        balance/capacity for your chain first; capacity is not size)
    /// @param flashAmount amount borrowed; also first hop's amountIn
    /// @param hops ordered hops; hop[i].tokenOut must equal hop[i+1].tokenIn
    /// @param minProfit minimum net profit in flashToken, else revert
    function execute(address flashToken, uint256 flashAmount, Hop[] calldata hops, uint256 minProfit)
        external
        onlyOwner
    {
        if (hops.length < 2) revert BadRoute();
        if (hops[0].tokenIn != flashToken) revert BadRoute();
        if (hops[hops.length - 1].tokenOut != flashToken) revert BadRoute();
        for (uint256 i = 0; i + 1 < hops.length; i++) {
            if (hops[i].tokenOut != hops[i + 1].tokenIn) revert BadRoute();
        }
        _inFlash = true;
        IMorpho(morpho).flashLoan(flashToken, flashAmount, abi.encode(flashToken, flashAmount, hops, minProfit));
        _inFlash = false;
    }

    /// @notice Morpho Blue flash-loan callback. Morpho pulls repayment via
    ///         transferFrom after this returns, so approve exactly flashAmount.
    function onMorphoFlashLoan(uint256 assets, bytes calldata data) external {
        if (msg.sender != morpho || !_inFlash) revert NotMorpho();
        (address flashToken, uint256 flashAmount, Hop[] memory hops, uint256 minProfit) =
            abi.decode(data, (address, uint256, Hop[], uint256));
        if (assets != flashAmount) revert BadRoute();

        uint256 amount = flashAmount;
        for (uint256 i = 0; i < hops.length; i++) {
            amount = hops[i].isV3 ? _swapV3(hops[i], amount) : _swapV2(hops[i], amount);
        }

        uint256 finalBalance = IERC20(flashToken).balanceOf(address(this));
        uint256 required = flashAmount + minProfit;
        if (finalBalance < required) revert InsufficientProfit(finalBalance, required);

        uint256 profit = finalBalance - flashAmount;
        if (profit > 0) {
            if (!IERC20(flashToken).transfer(owner, profit)) revert TransferFailed();
        }
        if (!IERC20(flashToken).approve(morpho, flashAmount)) revert TransferFailed();
        emit Executed(flashToken, flashAmount, profit);
    }

    /// @notice Uniswap V3 swap callback: pay the positive delta to the pool.
    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        if (msg.sender != _activePool) revert NotActivePool();
        if (amount0Delta > 0) {
            if (!IERC20(IV3Pool(msg.sender).token0()).transfer(msg.sender, uint256(amount0Delta))) {
                revert TransferFailed();
            }
        }
        if (amount1Delta > 0) {
            if (!IERC20(IV3Pool(msg.sender).token1()).transfer(msg.sender, uint256(amount1Delta))) {
                revert TransferFailed();
            }
        }
    }

    /// @notice Owner-only sweep of any stuck balance (no stranger rescue).
    function rescue(address token) external onlyOwner {
        uint256 bal = IERC20(token).balanceOf(address(this));
        if (bal > 0) {
            if (!IERC20(token).transfer(owner, bal)) revert TransferFailed();
            emit Rescued(token, bal);
        }
    }

    function _swapV3(Hop memory hop, uint256 amountIn) internal returns (uint256 amountOut) {
        IV3Pool pool = IV3Pool(hop.venue);
        bool zeroForOne = hop.tokenIn == pool.token0();
        if (!zeroForOne && hop.tokenIn != pool.token1()) revert BadRoute();
        uint256 before = IERC20(hop.tokenOut).balanceOf(address(this));
        _activePool = hop.venue;
        pool.swap(
            address(this),
            zeroForOne,
            int256(amountIn),
            zeroForOne ? MIN_SQRT_RATIO_PLUS_ONE : MAX_SQRT_RATIO_MINUS_ONE,
            ""
        );
        _activePool = address(0);
        amountOut = IERC20(hop.tokenOut).balanceOf(address(this)) - before;
    }

    function _swapV2(Hop memory hop, uint256 amountIn) internal returns (uint256 amountOut) {
        IV2Pair pair = IV2Pair(hop.venue);
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        bool inIsToken0 = hop.tokenIn == pair.token0();
        if (!inIsToken0 && hop.tokenIn != pair.token1()) revert BadRoute();
        (uint256 reserveIn, uint256 reserveOut) =
            inIsToken0 ? (uint256(reserve0), uint256(reserve1)) : (uint256(reserve1), uint256(reserve0));
        // Constant-product output with the pair's real fee, supplied per hop.
        // Verify feeNumerator against the pair itself, never a router library.
        uint256 feeNum = hop.feeNumerator;
        if (feeNum == 0 || feeNum >= 10000) revert BadRoute();
        amountOut = (amountIn * feeNum * reserveOut) / (reserveIn * 10000 + amountIn * feeNum);
        uint256 before = IERC20(hop.tokenOut).balanceOf(address(this));
        if (!IERC20(hop.tokenIn).transfer(hop.venue, amountIn)) revert TransferFailed();
        pair.swap(inIsToken0 ? 0 : amountOut, inIsToken0 ? amountOut : 0, address(this), "");
        amountOut = IERC20(hop.tokenOut).balanceOf(address(this)) - before;
    }
}
