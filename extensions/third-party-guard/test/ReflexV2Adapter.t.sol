// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IPayable } from "@reactive/src/interfaces/IPayable.sol";

import { MockERC20 } from "../src/MockERC20.sol";
import { PriceMath } from "../src/PriceMath.sol";
import { ReflexCallback } from "../src/ReflexCallback.sol";
import { ReflexV2Adapter } from "../src/ReflexV2Adapter.sol";
import { MockCallbackProxy } from "./mocks/MockCallbackProxy.sol";
import { MockV2Pair } from "./mocks/MockV2Pair.sol";

/// @title ReflexV2AdapterTest
/// @notice Proves the adapter against a canonical-convention V2 pair (MockV2Pair:
///         3-value reserves, 4-argument swap, fee invariant enforced), and proves
///         the unmodified ReflexCallback executes end to end through it.
contract ReflexV2AdapterTest is Test {
    MockERC20 internal token0; // WETH side
    MockERC20 internal token1; // NAPE side
    MockV2Pair internal pair;
    ReflexV2Adapter internal adapter;
    MockCallbackProxy internal proxy;
    ReflexCallback internal callback;
    address internal guardianAddr = makeAddr("guardian");

    uint256 internal constant AMOUNT = 1000 ether; // token1 sold by the callback
    uint256 internal constant SL = 0.0008 ether; // spot is 0.001: 20% below
    uint256 internal constant TP = 0.0012 ether; // 20% above

    function setUp() public {
        token0 = new MockERC20("Wrapped Ether", "WETH");
        token1 = new MockERC20("Nape", "NAPE");
        pair = new MockV2Pair(address(token0), address(token1));
        token0.mint(address(pair), 100 ether);
        token1.mint(address(pair), 100_000 ether);
        pair.sync();

        adapter = new ReflexV2Adapter(address(pair));
        proxy = new MockCallbackProxy();
        callback = new ReflexCallback(
            IPayable(payable(address(proxy))), guardianAddr, address(adapter), address(this), false, AMOUNT, SL, TP
        );

        // The test contract is the position owner: it holds the protected token1
        // and the ammunition for moving the mock pair's price.
        token1.mint(address(this), 100_000 ether);
        token0.mint(address(this), 100 ether);
        token1.approve(address(callback), AMOUNT);
    }

    function test_readsPassThrough_truncatingTimestamp() public view {
        assertEq(adapter.token0(), address(token0));
        assertEq(adapter.token1(), address(token1));
        (uint112 r0, uint112 r1) = adapter.getReserves();
        assertEq(uint256(r0), 100 ether);
        assertEq(uint256(r1), 100_000 ether);
    }

    function test_adapterSwap_forwardsInputAndSettles() public {
        uint256 amountIn = 1000 ether;
        uint256 expectedOut = PriceMath.swapAmountOut(amountIn, 100_000 ether, 100 ether);
        token1.transfer(address(adapter), amountIn);
        uint256 ownerToken0Before = token0.balanceOf(address(this));

        adapter.swap(expectedOut, 0, address(this));

        assertEq(token0.balanceOf(address(this)), ownerToken0Before + expectedOut);
        assertEq(token1.balanceOf(address(adapter)), 0, "adapter must forward everything");
        (uint112 r0, uint112 r1,) = pair.getReserves();
        assertEq(uint256(r1), 100_000 ether + amountIn);
        assertEq(uint256(r0), 100 ether - expectedOut);
    }

    function test_adapterSwap_noInput_reverts() public {
        vm.expectRevert("ReflexV2Adapter: no input forwarded");
        adapter.swap(1, 0, address(this));
    }

    /// @dev An external trader dumps token1 into the canonical pair; its price
    ///      (token0 per token1) falls to ~0.000592, through the 0.0008 floor.
    function _crashPrice() internal returns (uint112 r0, uint112 r1) {
        token1.transfer(address(pair), 30_000 ether);
        uint256 out = PriceMath.swapAmountOut(30_000 ether, 100_000 ether, 100 ether);
        pair.swap(out, 0, address(this), "");
        (r0, r1,) = pair.getReserves();
    }

    /// @dev An external trader dumps token0 into the canonical pair; token1's
    ///      price rises to ~0.00169, through the 0.0012 ceiling.
    function _pumpPrice() internal returns (uint112 r0, uint112 r1) {
        token0.transfer(address(pair), 30 ether);
        uint256 out = PriceMath.swapAmountOut(30 ether, 100 ether, 100_000 ether);
        pair.swap(0, out, address(this), "");
        (r0, r1,) = pair.getReserves();
    }

    function test_callback_stopLoss_executesThroughAdapter() public {
        (uint112 r0, uint112 r1) = _crashPrice();
        uint256 price = PriceMath.spotPrice(false, r0, r1);
        assertLt(price, SL, "price must be through the floor");
        uint256 expectedOut = PriceMath.swapAmountOut(AMOUNT, r1, r0);
        uint256 ownerToken0Before = token0.balanceOf(address(this));
        uint256 ownerToken1Before = token1.balanceOf(address(this));

        vm.expectEmit(true, false, false, true, address(callback));
        emit ReflexCallback.Executed(1, price, price, AMOUNT, expectedOut);

        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, price, 1);

        // The owner was sold out of token1 into token0 by the real pair, via the adapter.
        assertEq(token1.balanceOf(address(this)), ownerToken1Before - AMOUNT);
        assertEq(token0.balanceOf(address(this)), ownerToken0Before + expectedOut);
        assertEq(token1.balanceOf(address(adapter)), 0, "adapter holds nothing after the flow");
        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Executed));
        (uint8 kind,,,, uint256 amountOut,) = callback.lastExecution();
        assertEq(kind, 1);
        assertEq(amountOut, expectedOut);
    }

    function test_callback_takeProfit_executesThroughAdapter() public {
        (uint112 r0, uint112 r1) = _pumpPrice();
        uint256 price = PriceMath.spotPrice(false, r0, r1);
        assertGt(price, TP, "price must be through the ceiling");
        uint256 expectedOut = PriceMath.swapAmountOut(AMOUNT, r1, r0);
        uint256 ownerToken0Before = token0.balanceOf(address(this));

        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, price, 2);

        assertEq(token0.balanceOf(address(this)), ownerToken0Before + expectedOut);
        assertEq(token1.balanceOf(address(adapter)), 0, "adapter holds nothing after the flow");
        (uint8 kind,,,,,) = callback.lastExecution();
        assertEq(kind, 2);
    }
}
