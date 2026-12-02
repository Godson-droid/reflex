// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";

import { MockERC20 } from "../src/MockERC20.sol";
import { PriceMath } from "../src/PriceMath.sol";
import { ReflexV2Adapter } from "../src/ReflexV2Adapter.sol";
import { MockV2Pair } from "./mocks/MockV2Pair.sol";

/// @title ReflexV2AdapterDustTest
/// @notice Documents, end to end, the adapter behaviour called out in the
///         extension README: the adapter swap entry point is callable by any
///         address, and it forwards the adapter's entire balance of the input
///         token into the trade. Tokens stranded on the adapter outside the
///         callback flow can therefore be drained by an unrelated third party,
///         with the trade output landing at a destination of that caller's
///         choosing. This is accepted and documented behaviour for the
///         demonstration adapter, which is built to hold no balance between
///         calls; it is also why the adapter must never be treated as a store
///         of value, and why a production deployment should restrict swap to
///         the paired callback contract. No callback is deployed in this file:
///         the call below happens entirely outside the callback flow.
contract ReflexV2AdapterDustTest is Test {
    MockERC20 internal token0; // WETH side
    MockERC20 internal token1; // NAPE side
    MockV2Pair internal pair;
    ReflexV2Adapter internal adapter;

    address internal carelessSender = makeAddr("carelessSender");
    address internal unrelatedCaller = makeAddr("unrelatedCaller");
    address internal chosenDestination = makeAddr("chosenDestination");

    uint256 internal constant DUST = 500 ether; // token1 stranded on the adapter

    function setUp() public {
        token0 = new MockERC20("Wrapped Ether", "WETH");
        token1 = new MockERC20("Nape", "NAPE");
        pair = new MockV2Pair(address(token0), address(token1));
        token0.mint(address(pair), 100 ether);
        token1.mint(address(pair), 100_000 ether);
        pair.sync();

        adapter = new ReflexV2Adapter(address(pair));

        // The careless sender holds token1 it is about to strand on the adapter.
        token1.mint(carelessSender, DUST);
    }

    function testPublicSwapDrainsStrandedTokens_documentedBehaviour() public {
        // Step 1: tokens reach the adapter outside any callback flow, a plain
        // transfer with no trade intended. They sit stranded on the adapter.
        vm.prank(carelessSender);
        token1.transfer(address(adapter), DUST);
        assertEq(token1.balanceOf(address(adapter)), DUST, "dust sits stranded on the adapter");

        // Step 2: an unrelated third party, neither the sender nor any
        // callback, calls swap and names its own destination for the output.
        uint256 expectedOut = PriceMath.swapAmountOut(DUST, 100_000 ether, 100 ether);
        vm.prank(unrelatedCaller);
        adapter.swap(expectedOut, 0, chosenDestination);

        // Step 3: the documented outcome. The call succeeded, the adapter was
        // drained of the stranded token into the trade, and the output reached
        // exactly the destination the caller chose.
        assertEq(token1.balanceOf(address(adapter)), 0, "adapter drained of the stranded token");
        assertEq(token0.balanceOf(chosenDestination), expectedOut, "output reached the caller chosen destination");
        (uint112 r0, uint112 r1,) = pair.getReserves();
        assertEq(uint256(r1), 100_000 ether + DUST, "pair took the stranded token in");
        assertEq(uint256(r0), 100 ether - expectedOut, "pair paid the output out");
    }
}
