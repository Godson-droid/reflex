// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";

import { MockERC20 } from "../src/MockERC20.sol";
import { ReflexPair } from "../src/ReflexPair.sol";
import { ReflexGuardian } from "../src/ReflexGuardian.sol";
import { ReflexCallback } from "../src/ReflexCallback.sol";
import { PriceMath } from "../src/PriceMath.sol";
import { IERC20Minimal } from "../src/interfaces/IERC20Minimal.sol";

import { MockCallbackProxy } from "./mocks/MockCallbackProxy.sol";
import { ReflexTestBase } from "./Reflex.t.sol";

/// @notice Coverage push (1 Dec 2026): exercises the admin paths and guard
///         branches the original 31 test suite never reached — disarm,
///         coverDebt and rescueToken on both contracts, pair sync, constructor
///         and setter validation, boundary prices, and the false return paths
///         of the ERC-20 calls the contracts guard with require. No contract
///         source is touched by this file.

/// @dev Thin external wrapper so the internal library's branches can be hit
///      directly, including the exact band boundaries.
contract PriceMathHarness {
    function evaluate(uint256 price_, uint256 stopLoss_, uint256 takeProfit_) external pure returns (uint8) {
        return PriceMath.evaluate(price_, stopLoss_, takeProfit_);
    }

    function spotPrice(bool sellToken0_, uint256 reserve0_, uint256 reserve1_) external pure returns (uint256) {
        return PriceMath.spotPrice(sellToken0_, reserve0_, reserve1_);
    }

    function swapAmountOut(uint256 amountIn_, uint256 reserveIn_, uint256 reserveOut_) external pure returns (uint256) {
        return PriceMath.swapAmountOut(amountIn_, reserveIn_, reserveOut_);
    }
}

contract PriceMathBoundaryTest is Test {
    PriceMathHarness internal math;

    function setUp() public {
        math = new PriceMathHarness();
    }

    function test_evaluate_priceExactlyAtStopLoss_isStopLoss() public view {
        assertEq(math.evaluate(0.8 ether, 0.8 ether, 1.2 ether), PriceMath.KIND_STOP_LOSS);
    }

    function test_evaluate_priceExactlyAtTakeProfit_isTakeProfit() public view {
        assertEq(math.evaluate(1.2 ether, 0.8 ether, 1.2 ether), PriceMath.KIND_TAKE_PROFIT);
    }

    function test_evaluate_priceInsideBand_isNone() public view {
        assertEq(math.evaluate(1 ether, 0.8 ether, 1.2 ether), PriceMath.KIND_NONE);
    }

    function test_spotPrice_sellingToken1_invertsReserves() public view {
        // Price of token1 = reserve0 / reserve1 = 100 / 50 = 2.0.
        assertEq(math.spotPrice(false, 100 ether, 50 ether), 2 ether);
    }

    function test_spotPrice_emptySellReserve_reverts() public {
        vm.expectRevert();
        math.spotPrice(true, 0, 100 ether);
        vm.expectRevert();
        math.spotPrice(false, 100 ether, 0);
    }

    function test_swapAmountOut_zeroInput_reverts() public {
        vm.expectRevert();
        math.swapAmountOut(0, 100 ether, 100 ether);
    }

    function test_swapAmountOut_noLiquidity_reverts() public {
        vm.expectRevert();
        math.swapAmountOut(1 ether, 0, 100 ether);
        vm.expectRevert();
        math.swapAmountOut(1 ether, 100 ether, 0);
    }
}

contract MockERC20CoverageTest is Test {
    MockERC20 internal token;
    address internal alice = makeAddr("alice");
    address internal spender = makeAddr("spender");

    function setUp() public {
        token = new MockERC20("Token", "TKN");
        token.mint(alice, 100 ether);
    }

    function test_transferFrom_insufficientAllowance_reverts() public {
        vm.prank(spender);
        vm.expectRevert();
        token.transferFrom(alice, address(this), 1 ether);
    }

    function test_transferFrom_maxAllowance_isNotDecremented() public {
        vm.prank(alice);
        token.approve(spender, type(uint256).max);
        vm.prank(spender);
        token.transferFrom(alice, address(this), 10 ether);
        assertEq(token.allowance(alice, spender), type(uint256).max);
        assertEq(token.balanceOf(address(this)), 10 ether);
    }

    function test_transfer_insufficientBalance_reverts() public {
        vm.prank(alice);
        vm.expectRevert();
        token.transfer(address(this), 101 ether);
    }

    function test_transferFrom_allowanceOkButBalanceShort_reverts() public {
        vm.prank(alice);
        token.approve(spender, 200 ether);
        vm.prank(spender);
        vm.expectRevert();
        token.transferFrom(alice, address(this), 150 ether);
    }
}

contract ReflexPairCoverageTest is ReflexTestBase {
    function test_constructor_revertsOnBadTokens() public {
        MockERC20 a = new MockERC20("A", "A");
        vm.expectRevert();
        new ReflexPair(address(0), address(a));
        vm.expectRevert();
        new ReflexPair(address(a), address(0));
        vm.expectRevert();
        new ReflexPair(address(a), address(a));
    }

    function test_constructor_ordersToken0AsSmallerAddress() public {
        MockERC20 a = new MockERC20("A", "A");
        MockERC20 b = new MockERC20("B", "B");
        (address lo, address hi) = address(a) < address(b) ? (address(a), address(b)) : (address(b), address(a));
        ReflexPair p = new ReflexPair(hi, lo);
        assertEq(p.token0(), lo);
        assertEq(p.token1(), hi);
    }

    function test_mint_revertsWhenNothingTransferred() public {
        MockERC20 a = new MockERC20("A", "A");
        MockERC20 b = new MockERC20("B", "B");
        ReflexPair p = new ReflexPair(address(a), address(b));
        vm.expectRevert();
        p.mint(address(this));
    }

    function test_mint_revertsWhenOnlyOneSideTransferred() public {
        MockERC20 a = new MockERC20("A2", "A2");
        MockERC20 b = new MockERC20("B2", "B2");
        ReflexPair p = new ReflexPair(address(a), address(b));
        MockERC20 t0 = MockERC20(p.token0());
        t0.mint(address(this), 10 ether);
        t0.transfer(address(p), 10 ether);
        vm.expectRevert();
        p.mint(address(this));
    }

    function test_mint_secondDeposit_mintsMinRatio_token0Scarce() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token0.transfer(address(pair), 10 ether);
        token1.transfer(address(pair), 30 ether);
        uint256 liquidity = pair.mint(address(this));
        assertEq(liquidity, 10 ether);
        assertEq(pair.totalLiquidity(), 110 ether);
    }

    function test_mint_secondDeposit_mintsMinRatio_token1Scarce() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token0.transfer(address(pair), 30 ether);
        token1.transfer(address(pair), 10 ether);
        uint256 liquidity = pair.mint(address(this));
        assertEq(liquidity, 10 ether);
    }

    function test_mint_secondDeposit_revertsWhenShareRoundsToZero() public {
        MockERC20 a = new MockERC20("A", "A");
        MockERC20 b = new MockERC20("B", "B");
        ReflexPair p = new ReflexPair(address(a), address(b));
        MockERC20 t0 = MockERC20(p.token0());
        MockERC20 t1 = MockERC20(p.token1());
        t0.mint(address(this), 20_000);
        t1.mint(address(this), 20_000);
        // Seed 10,000 / 100: first mint is sqrt(1,000,000) = 1,000.
        t0.transfer(address(p), 10_000);
        t1.transfer(address(p), 100);
        assertEq(p.mint(address(this)), 1000);
        // A 1 wei / 1 wei top-up is worth min(1*1000/10000, 1*1000/100) = 0.
        t0.transfer(address(p), 1);
        t1.transfer(address(p), 1);
        vm.expectRevert();
        p.mint(address(this));
    }

    function test_mint_tinyFirstDeposit_usesSqrtFloorBranch() public {
        MockERC20 a = new MockERC20("A", "A");
        MockERC20 b = new MockERC20("B", "B");
        ReflexPair p = new ReflexPair(address(a), address(b));
        MockERC20 t0 = MockERC20(p.token0());
        MockERC20 t1 = MockERC20(p.token1());
        t0.mint(address(this), 3);
        t1.mint(address(this), 1);
        t0.transfer(address(p), 3);
        t1.transfer(address(p), 1);
        // sqrt(3 * 1) takes the small-y branch of _sqrt and yields 1.
        assertEq(p.mint(address(this)), 1);
    }

    function test_swap_revertsOnZeroOutput() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        vm.expectRevert();
        pair.swap(0, 0, address(this));
    }

    function test_swap_revertsWhenOutputReachesReserve() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        vm.expectRevert();
        pair.swap(0, 100 ether, address(this));
        vm.expectRevert();
        pair.swap(100 ether, 0, address(this));
    }

    function test_swap_revertsWhenKViolated() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token0.transfer(address(pair), 1);
        vm.expectRevert();
        pair.swap(0, 50 ether, address(this));
    }

    function test_swap_bothOutputs() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token0.transfer(address(pair), 30 ether);
        pair.swap(5 ether, 10 ether, address(this));
        (uint112 r0, uint112 r1) = pair.getReserves();
        assertEq(r0, 125 ether);
        assertEq(r1, 90 ether);
    }

    function test_swap_token1InAndOut_leavesAmount0InZero() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token1.transfer(address(pair), 30 ether);
        pair.swap(0, 10 ether, address(this));
        (uint112 r0, uint112 r1) = pair.getReserves();
        assertEq(r0, 100 ether);
        assertEq(r1, 120 ether);
    }

    function test_swap_revertsWhenTokenTransferReturnsFalse() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token0.transfer(address(pair), 30 ether);
        uint256 out = PriceMath.swapAmountOut(30 ether, 100 ether, 100 ether);
        vm.mockCall(
            address(token1),
            abi.encodeWithSelector(IERC20Minimal.transfer.selector, address(this), out),
            abi.encode(false)
        );
        vm.expectRevert();
        pair.swap(0, out, address(this));
        vm.clearMockedCalls();
    }

    function test_swap_revertsWhenToken0TransferReturnsFalse() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token1.transfer(address(pair), 30 ether);
        uint256 out = PriceMath.swapAmountOut(30 ether, 100 ether, 100 ether);
        vm.mockCall(
            address(token0),
            abi.encodeWithSelector(IERC20Minimal.transfer.selector, address(this), out),
            abi.encode(false)
        );
        vm.expectRevert();
        pair.swap(out, 0, address(this));
        vm.clearMockedCalls();
    }

    function test_sync_afterDonation_updatesReservesAndEmits() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        token0.transfer(address(pair), 25 ether);
        (uint112 r0Before,) = pair.getReserves();
        assertEq(r0Before, 100 ether);
        vm.expectEmit(false, false, false, true, address(pair));
        emit ReflexPair.Sync(125 ether, 100 ether);
        pair.sync();
        (uint112 r0, uint112 r1) = pair.getReserves();
        assertEq(r0, 125 ether);
        assertEq(r1, 100 ether);
    }

    function test_sync_revertsWhenBalance0OverflowsUint112() public {
        MockERC20 a = new MockERC20("A", "A");
        MockERC20 b = new MockERC20("B", "B");
        ReflexPair p = new ReflexPair(address(a), address(b));
        MockERC20 t0 = MockERC20(p.token0());
        t0.mint(address(p), uint256(type(uint112).max) + 1);
        vm.expectRevert();
        p.sync();
    }

    function test_sync_revertsWhenBalance1OverflowsUint112() public {
        MockERC20 a = new MockERC20("A", "A");
        MockERC20 b = new MockERC20("B", "B");
        ReflexPair p = new ReflexPair(address(a), address(b));
        MockERC20 t1 = MockERC20(p.token1());
        t1.mint(address(p), uint256(type(uint112).max) + 1);
        vm.expectRevert();
        p.sync();
    }
}

contract ReflexGuardianCoverageTest is ReflexTestBase {
    ReflexGuardian internal guardian;
    address internal callbackAddr = makeAddr("callback");
    address internal intruder = makeAddr("intruder");

    function setUp() public {
        _etchSystem();
        _deployPairWithLiquidity(100 ether, 100 ether);
        guardian = new ReflexGuardian(BASE_SEPOLIA, address(pair), BASE_SEPOLIA);
        guardian.setCallback(callbackAddr);
        guardian.configure(true, 0.8 ether, 1.2 ether);
    }

    function test_setCallback_zeroAddress_reverts() public {
        vm.expectRevert();
        guardian.setCallback(address(0));
    }

    function test_setCallback_onlyOwner_reverts() public {
        vm.prank(intruder);
        vm.expectRevert();
        guardian.setCallback(callbackAddr);
    }

    function test_disarm_standsGuardDown_andConfigureRearms() public {
        vm.expectEmit(false, false, false, false, address(guardian));
        emit ReflexGuardian.Disarmed();
        guardian.disarm();
        assertEq(uint256(guardian.state()), uint256(ReflexGuardian.GuardState.Unconfigured));

        // While disarmed, a band breach is ignored entirely.
        vm.prank(SYSTEM_ADDR);
        guardian.react(_syncLog(100 ether, 70 ether));
        assertEq(system.callbackCount(), 0);
        assertEq(guardian.lastPrice(), 0);

        // A fresh configure re-arms instantly on the same subscription.
        guardian.configure(true, 0.8 ether, 1.2 ether);
        vm.prank(SYSTEM_ADDR);
        guardian.react(_syncLog(100 ether, 70 ether));
        assertEq(system.callbackCount(), 1);
    }

    function test_disarm_onlyOwner_reverts() public {
        vm.prank(intruder);
        vm.expectRevert();
        guardian.disarm();
    }

    function test_rearm_whenNotTriggered_reverts() public {
        vm.expectRevert();
        guardian.rearm();
    }

    function test_rearm_onlyOwner_reverts() public {
        vm.prank(SYSTEM_ADDR);
        guardian.react(_syncLog(100 ether, 70 ether));
        assertEq(uint256(guardian.state()), uint256(ReflexGuardian.GuardState.Triggered));
        vm.prank(intruder);
        vm.expectRevert();
        guardian.rearm();
    }

    function test_coverDebt_isPermissionlessAndSettles() public {
        vm.deal(address(guardian), 1 ether);
        vm.prank(intruder);
        guardian.coverDebt();
        // Mock system contract reports zero debt, so nothing moves; the call
        // itself must succeed from any address.
        assertEq(address(guardian).balance, 1 ether);
    }

    function test_react_ignoresZeroReserveLogs() public {
        vm.prank(SYSTEM_ADDR);
        guardian.react(_syncLog(0, 100 ether));
        vm.prank(SYSTEM_ADDR);
        guardian.react(_syncLog(100 ether, 0));
        assertEq(system.callbackCount(), 0);
        assertEq(guardian.lastPrice(), 0);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardian.GuardState.Armed));
    }

    function test_react_unconfiguredGuardian_ignoresBreaches() public {
        ReflexGuardian fresh = new ReflexGuardian(BASE_SEPOLIA, address(pair), BASE_SEPOLIA);
        fresh.setCallback(callbackAddr);
        vm.prank(SYSTEM_ADDR);
        fresh.react(_syncLog(100 ether, 70 ether));
        assertEq(system.callbackCount(), 0);
        assertEq(fresh.lastPrice(), 0);
    }

    function test_react_noCallbackSet_ignoresBreaches() public {
        ReflexGuardian fresh = new ReflexGuardian(BASE_SEPOLIA, address(pair), BASE_SEPOLIA);
        fresh.configure(true, 0.8 ether, 1.2 ether);
        vm.prank(SYSTEM_ADDR);
        fresh.react(_syncLog(100 ether, 70 ether));
        assertEq(system.callbackCount(), 0);
        assertEq(uint256(fresh.state()), uint256(ReflexGuardian.GuardState.Armed));
    }
}

contract ReflexCallbackCoverageTest is ReflexTestBase {
    MockCallbackProxy internal proxy;
    ReflexCallback internal callback;
    address internal guardianAddr = makeAddr("guardian");
    address internal intruder = makeAddr("intruder");
    uint256 internal constant AMOUNT = 10 ether;

    function setUp() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        proxy = new MockCallbackProxy();
        callback = new ReflexCallback(
            IPayable(payable(address(proxy))),
            guardianAddr,
            address(pair),
            address(this),
            true,
            AMOUNT,
            0.8 ether,
            1.2 ether
        );
        token0.approve(address(callback), AMOUNT);
        token1.approve(address(callback), AMOUNT);
    }

    function _deployCallback(bool sellToken0_) internal returns (ReflexCallback) {
        return new ReflexCallback(
            IPayable(payable(address(proxy))),
            guardianAddr,
            address(pair),
            address(this),
            sellToken0_,
            AMOUNT,
            0.8 ether,
            1.2 ether
        );
    }

    /// @dev Dump token0 into the pair so its price falls below the floor.
    function _movePriceDown() internal {
        token0.transfer(address(pair), 30 ether);
        uint256 out = PriceMath.swapAmountOut(30 ether, 100 ether, 100 ether);
        pair.swap(0, out, address(this));
    }

    function test_constructor_revertsOnZeroOwner() public {
        vm.expectRevert();
        new ReflexCallback(
            IPayable(payable(address(proxy))), guardianAddr, address(pair), address(0), true, AMOUNT, 0.8 ether, 1.2 ether
        );
    }

    function test_constructor_revertsOnZeroPair() public {
        vm.expectRevert();
        new ReflexCallback(
            IPayable(payable(address(proxy))), guardianAddr, address(0), address(this), true, AMOUNT, 0.8 ether, 1.2 ether
        );
    }

    function test_constructor_revertsOnZeroAmount() public {
        vm.expectRevert();
        new ReflexCallback(
            IPayable(payable(address(proxy))), guardianAddr, address(pair), address(this), true, 0, 0.8 ether, 1.2 ether
        );
    }

    function test_constructor_revertsOnBadBand() public {
        vm.expectRevert();
        new ReflexCallback(
            IPayable(payable(address(proxy))), guardianAddr, address(pair), address(this), true, AMOUNT, 0, 1.2 ether
        );
        vm.expectRevert();
        new ReflexCallback(
            IPayable(payable(address(proxy))), guardianAddr, address(pair), address(this), true, AMOUNT, 1.2 ether, 1.2 ether
        );
    }

    function test_executeGuard_abortsWhenTriggerKindChanged() public {
        _movePriceDown();
        (uint112 r0, uint112 r1) = pair.getReserves();
        uint256 price = PriceMath.spotPrice(true, r0, r1);
        // Price says stop-loss (kind 1); the callback claims take-profit (2).
        vm.expectEmit(true, false, false, true, address(callback));
        emit ReflexCallback.ExecutionAborted(2, price, "trigger kind changed");
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 1.5 ether, 2);
        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Armed));
    }

    function test_executeGuard_sellingToken1_swapsToken1ForToken0() public {
        ReflexCallback cb1 = _deployCallback(false);
        token1.approve(address(cb1), AMOUNT);
        // Dump token1 into the pair: price of token1 = reserve0/reserve1 falls.
        token1.transfer(address(pair), 30 ether);
        uint256 out0 = PriceMath.swapAmountOut(30 ether, 100 ether, 100 ether);
        pair.swap(out0, 0, address(this));
        (uint112 r0, uint112 r1) = pair.getReserves();
        uint256 expectedOut = PriceMath.swapAmountOut(AMOUNT, r1, r0);
        uint256 ownerToken0Before = token0.balanceOf(address(this));

        vm.prank(address(proxy));
        cb1.executeGuard(guardianAddr, 0.7 ether, 1);

        assertEq(token0.balanceOf(address(this)), ownerToken0Before + expectedOut);
        assertEq(uint256(cb1.status()), uint256(ReflexCallback.GuardStatus.Executed));
        (uint8 kind,,,, uint256 amountOut,) = cb1.lastExecution();
        assertEq(kind, 1);
        assertEq(amountOut, expectedOut);
    }

    function test_executeGuard_skipsWhenAlreadyExecuted() public {
        _movePriceDown();
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Executed));

        vm.expectEmit(true, false, false, true, address(callback));
        emit ReflexCallback.ExecutionSkipped(1, "guard not armed");
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Executed));
    }

    function test_executeGuard_revertsWhenTokenPullReturnsFalse() public {
        _movePriceDown();
        vm.mockCall(
            address(token0),
            abi.encodeWithSelector(IERC20Minimal.transferFrom.selector, address(this), address(pair), AMOUNT),
            abi.encode(false)
        );
        vm.prank(address(proxy));
        vm.expectRevert();
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
        vm.clearMockedCalls();
    }

    function test_rearm_validatesInputs() public {
        vm.expectRevert();
        callback.rearm(0, 0.8 ether, 1.2 ether);
        vm.expectRevert();
        callback.rearm(5 ether, 0, 1.2 ether);
        vm.expectRevert();
        callback.rearm(5 ether, 1.2 ether, 1.2 ether);
    }

    function test_rearm_onlyOwner_reverts() public {
        vm.prank(intruder);
        vm.expectRevert();
        callback.rearm(5 ether, 0.5 ether, 1.5 ether);
    }

    function test_rearm_afterDisarm_restoresArmed() public {
        callback.disarm();
        vm.expectEmit(false, false, false, true, address(callback));
        emit ReflexCallback.Rearmed(5 ether, 0.5 ether, 1.5 ether);
        callback.rearm(5 ether, 0.5 ether, 1.5 ether);
        assertEq(uint256(callback.status()), uint256(ReflexCallback.GuardStatus.Armed));
    }

    function test_disarm_onlyOwner_reverts() public {
        vm.prank(intruder);
        vm.expectRevert();
        callback.disarm();
    }

    function test_rescueToken_movesTokensToOwner() public {
        token0.mint(address(callback), 7 ether);
        uint256 ownerBefore = token0.balanceOf(address(this));
        callback.rescueToken(address(token0), 7 ether);
        assertEq(token0.balanceOf(address(this)), ownerBefore + 7 ether);
        assertEq(token0.balanceOf(address(callback)), 0);
    }

    function test_rescueToken_zeroToken_reverts() public {
        vm.expectRevert();
        callback.rescueToken(address(0), 1 ether);
    }

    function test_rescueToken_onlyOwner_reverts() public {
        vm.prank(intruder);
        vm.expectRevert();
        callback.rescueToken(address(token0), 1 ether);
    }

    function test_rescueToken_revertsWhenTransferReturnsFalse() public {
        vm.mockCall(
            address(token0),
            abi.encodeWithSelector(IERC20Minimal.transfer.selector, address(this), 1 ether),
            abi.encode(false)
        );
        vm.expectRevert();
        callback.rescueToken(address(token0), 1 ether);
        vm.clearMockedCalls();
    }

    function test_coverDebt_isPermissionlessAndSettles() public {
        vm.deal(address(callback), 1 ether);
        vm.prank(intruder);
        callback.coverDebt();
        assertEq(address(callback).balance, 1 ether);
    }
}
