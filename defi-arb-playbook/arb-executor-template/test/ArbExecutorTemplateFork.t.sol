// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Fork-test template for ArbExecutorTemplate. Fill in your chain's
// addresses, then run: forge test --fork-url <YOUR_RPC> --fork-block-number <PIN>
//
// The original executor this template derives from passed 5/5 fork tests
// on Morph (chain 2818, block pin 31,433,465, 2026-12-15):
//   1. deploy: runtime size, owner and Morpho address match;
//   2. losing real route reverts InsufficientProfit (no principal lost);
//   3. second losing route (stable triangle) reverts the same way;
//   4. forced-profit route: Morpho repaid exactly (balance before == after),
//      profit to owner, zero residual in executor;
//   5. stranger execute() and rescue() both revert.
// Reproduce all five on YOUR chain/venues before any mainnet deploy.
// Test the executor, not the opportunity: deploy only when a live,
// quoter-verified opportunity exists, sized from pool depth.

import {ArbExecutorTemplate} from "../src/ArbExecutorTemplate.sol";

// TODO(you): replace with your chain's Morpho Blue + token/venue addresses.
address constant MORPHO = address(0); // Morpho Blue on your chain
address constant FLASH_TOKEN = address(0); // token with live Morpho capacity

contract ArbExecutorTemplateForkTest {
    ArbExecutorTemplate executor;

    function setUp() public {
        require(MORPHO != address(0), "fill in MORPHO for your chain");
        executor = new ArbExecutorTemplate(MORPHO);
    }

    // TODO(you): build Hop[] for a real route on your chain. feeNumerator
    // per V2 hop must match the pair's real fee (9970 = 0.30%, 9965 = 0.35%);
    // verify against the pair, never a router library constant.
    function testLosingRouteReverts() public {
        // ArbExecutorTemplate.Hop[] memory hops = ...;
        // vm.expectRevert(ArbExecutorTemplate.InsufficientProfit.selector);
        // executor.execute(FLASH_TOKEN, flashAmount, hops, minProfit);
    }

    function testStrangerCannotTriggerOrRescue() public {
        // vm.prank(stranger);
        // vm.expectRevert(ArbExecutorTemplate.NotOwner.selector);
        // executor.rescue(FLASH_TOKEN);
    }
}
