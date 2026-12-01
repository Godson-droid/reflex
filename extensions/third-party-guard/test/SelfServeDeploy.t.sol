// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";

import { MockERC20 } from "../src/MockERC20.sol";
import { ReflexPair } from "../src/ReflexPair.sol";
import { ReflexGuardian } from "../src/ReflexGuardian.sol";
import { ReflexCallback } from "../src/ReflexCallback.sol";
import { PriceMath } from "../src/PriceMath.sol";

import { ReflexTestBase } from "./Reflex.t.sol";
import { MockCallbackProxy } from "./mocks/MockCallbackProxy.sol";

/// @notice Proves the self serve arming sequence exactly as the demo site's
///         "Arm your own guardian" flow performs it: a fresh wallet deploys the
///         contracts directly from its own address (no factory — ReflexGuardian
///         takes ownership from its deployer and offers no transfer, so a
///         factory would permanently own every visitor's guardian), in the
///         proven fleet order:
///           1. deploy ReflexGuardian on the reactive chain (with lREACT value),
///           2. deploy ReflexCallback on the origin chain (with a little ETH),
///           3. guardian.setCallback(callback),
///           4. guardian.configure(sellToken0, stopLoss, takeProfit) — arms it,
///           5. owner approve(callback, amount) for the sell token,
///         and then a band breach runs the whole loop: pair Sync -> guardian
///         react() -> recorded callback request -> delivery through the proxy
///         -> protective sale settled to the visitor.
contract SelfServeDeployTest is ReflexTestBase {
    address internal visitor = makeAddr("visitor");
    MockCallbackProxy internal proxy;

    uint256 internal constant AMOUNT = 10 ether;
    uint256 internal constant SL = 0.8 ether;
    uint256 internal constant TP = 1.2 ether;

    function setUp() public {
        _etchSystem();
        _deployPairWithLiquidity(100 ether, 100 ether); // price 1.0, inside the band
        proxy = new MockCallbackProxy();
        // The visitor holds sell-token funds of their own, as a site visitor would.
        token0.mint(visitor, 100 ether);
        vm.deal(visitor, 10 ether);
    }

    /// @dev The five steps, in site order, all from the visitor's address.
    function _armAsVisitor(ReflexPair pair_)
        internal
        returns (ReflexGuardian guardian, ReflexCallback callback)
    {
        vm.startPrank(visitor);
        // Step 1: guardian first — the callback must name it immutably.
        guardian = new ReflexGuardian{ value: 0.05 ether }(BASE_SEPOLIA, address(pair_), BASE_SEPOLIA);
        // Step 2: callback, funded with a little native token for delivery fees.
        callback = new ReflexCallback{ value: 0.00005 ether }(
            IPayable(payable(address(proxy))), address(guardian), address(pair_), visitor, true, AMOUNT, SL, TP
        );
        // Step 3 + 4: point the guardian at the callback, then set the band (arms it).
        guardian.setCallback(address(callback));
        guardian.configure(true, SL, TP);
        // Step 5: let the callback pull the protected amount when it fires.
        MockERC20(pair_.token0()).approve(address(callback), AMOUNT);
        vm.stopPrank();
    }

    function test_selfServe_sequence_armsBothContracts() public {
        (ReflexGuardian guardian, ReflexCallback callback) = _armAsVisitor(pair);

        // The visitor owns both halves directly — no intermediary anywhere.
        assertEq(guardian.owner(), visitor);
        assertEq(callback.owner(), visitor);
        // Guardian armed and watching this pair; callback armed.
        assertEq(uint256(guardian.state()), uint256(ReflexGuardian.GuardState.Armed));
        assertEq(guardian.callbackContract(), address(callback));
        assertEq(guardian.pair(), address(pair));
        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Armed));
        assertEq(callback.amount(), AMOUNT);
        // The step-5 allowance is exactly the protected amount.
        assertEq(token0.allowance(visitor, address(callback)), AMOUNT);
        // The guardian subscribed to the pair's Sync in its constructor.
        assertEq(system.subContract(), address(pair));
        assertEq(system.subTopic0(), SYNC_TOPIC_0);
    }

    function test_selfServe_armedGuardian_executesOnBandBreach() public {
        (ReflexGuardian guardian, ReflexCallback callback) = _armAsVisitor(pair);

        // The market moves: dump token0 into the pair so the price falls to ~0.59,
        // through the visitor's 0.8 stop-loss floor. The pair prints Sync.
        token0.transfer(address(pair), 30 ether);
        uint256 out = PriceMath.swapAmountOut(30 ether, 100 ether, 100 ether);
        pair.swap(0, out, address(this));
        (uint112 r0, uint112 r1) = pair.getReserves();

        // The network delivers the Sync log to the guardian.
        vm.prank(SYSTEM_ADDR);
        guardian.react(_syncLog(r0, r1));

        assertEq(uint256(guardian.state()), uint256(ReflexGuardian.GuardState.Triggered));
        assertEq(system.callbackCount(), 1);
        assertEq(system.lastCallbackRecipient(), address(callback));
        assertEq(system.lastCallbackChainId(), BASE_SEPOLIA);

        // Simulate delivery: the network overwrites the payload's first argument
        // with the guardian's address and the proxy is the caller.
        bytes memory payload = system.lastCallbackPayload();
        (,, uint8 kind) = abi.decode(_payloadArgs(payload), (address, uint256, uint8));
        uint256 observedPrice = PriceMath.spotPrice(true, r0, r1);
        uint256 expectedOut = PriceMath.swapAmountOut(AMOUNT, r0, r1);
        uint256 visitorToken1Before = token1.balanceOf(visitor);

        vm.prank(address(proxy));
        callback.executeGuard(address(guardian), observedPrice, kind);

        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Executed));
        assertEq(token1.balanceOf(visitor), visitorToken1Before + expectedOut);
        (uint8 execKind,,,, uint256 amountOut,) = callback.lastExecution();
        assertEq(execKind, 1); // stop loss
        assertEq(amountOut, expectedOut);
    }

    function test_selfServe_freshPairBranch_arms() public {
        // The site's other branch: the visitor deploys their own ReflexPair for
        // two token addresses they supply, seeds it, then arms on it.
        MockERC20 tokenA = new MockERC20("Visitor A", "VSA");
        MockERC20 tokenB = new MockERC20("Visitor B", "VSB");
        tokenA.mint(visitor, 1_000 ether);
        tokenB.mint(visitor, 1_000 ether);

        vm.startPrank(visitor);
        ReflexPair ownPair = new ReflexPair(address(tokenA), address(tokenB));
        MockERC20 ot0 = MockERC20(ownPair.token0());
        MockERC20 ot1 = MockERC20(ownPair.token1());
        ot0.transfer(address(ownPair), 100 ether);
        ot1.transfer(address(ownPair), 100 ether);
        ownPair.mint(visitor);
        vm.stopPrank();

        (ReflexGuardian guardian, ReflexCallback callback) = _armAsVisitor(ownPair);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardian.GuardState.Armed));
        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Armed));
        assertEq(guardian.pair(), address(ownPair));
        assertEq(system.subContract(), address(ownPair));
    }

    /// @dev Strip the 4-byte selector from a recorded callback payload.
    function _payloadArgs(bytes memory payload_) internal pure returns (bytes memory args) {
        args = new bytes(payload_.length - 4);
        for (uint256 i = 0; i < args.length; i++) {
            args[i] = payload_[i + 4];
        }
    }
}
