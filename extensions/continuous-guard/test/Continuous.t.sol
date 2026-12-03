// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";

import { IReactive } from "@reactive/src/interfaces/IReactive.sol";
import { IPayable } from "@reactive/src/interfaces/IPayable.sol";

import { MockERC20 } from "../src/MockERC20.sol";
import { ReflexPair } from "../src/ReflexPair.sol";
import { PriceMath } from "../src/PriceMath.sol";
import { ReflexGuardianContinuous } from "../src/ReflexGuardianContinuous.sol";
import { ReflexCallbackContinuous } from "../src/ReflexCallbackContinuous.sol";
import { ReflexPositionVault } from "../src/ReflexPositionVault.sol";

import { MockSystemContract } from "./mocks/MockSystemContract.sol";
import { MockCallbackProxy } from "./mocks/MockCallbackProxy.sol";

/// @notice Shared fixtures, mirroring the submitted suite's ReflexTestBase: a
///         mock system contract etched onto the real system address, and a
///         seeded ReflexPair.
abstract contract ContinuousTestBase is Test {
    uint256 internal constant SYNC_TOPIC_0 = 0x1c411e9a96e071241c2f21f7726b17ae89e3cab4c78be50e062b03a9fffbbad1;
    address internal constant SYSTEM_ADDR = 0x8888888888888888888888888888888888888888;
    uint256 internal constant BASE_SEPOLIA = 84532;

    MockSystemContract internal system;
    MockERC20 internal token0;
    MockERC20 internal token1;
    ReflexPair internal pair;

    function _etchSystem() internal {
        MockSystemContract mock = new MockSystemContract();
        vm.etch(SYSTEM_ADDR, address(mock).code);
        system = MockSystemContract(payable(SYSTEM_ADDR));
    }

    function _deployPairWithLiquidity(uint256 amount0_, uint256 amount1_) internal {
        MockERC20 tokenA = new MockERC20("Token A", "TKA");
        MockERC20 tokenB = new MockERC20("Token B", "TKB");
        pair = new ReflexPair(address(tokenA), address(tokenB));
        token0 = MockERC20(pair.token0());
        token1 = MockERC20(pair.token1());
        token0.mint(address(this), 1_000_000 ether);
        token1.mint(address(this), 1_000_000 ether);
        token0.transfer(address(pair), amount0_);
        token1.transfer(address(pair), amount1_);
        pair.mint(address(this));
    }

    function _syncLog(uint256 reserve0_, uint256 reserve1_) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: BASE_SEPOLIA,
            contractAddress: address(pair),
            topic0: SYNC_TOPIC_0,
            topic1: 0,
            topic2: 0,
            topic3: 0,
            data: abi.encode(reserve0_, reserve1_),
            blockNumber: 1,
            opCode: 1,
            blockHash: 0,
            txHash: 0x1234,
            logIndex: 0
        });
    }

    /// @dev A Sync log carrying the pair's ACTUAL current reserves, so guardian
    ///      and callback sides of an end-to-end test always agree on the price.
    function _realSyncLog() internal view returns (IReactive.LogRecord memory) {
        (uint112 r0, uint112 r1) = pair.getReserves();
        return _syncLog(r0, r1);
    }

    function _react() internal {
        IReactive.LogRecord memory log = _realSyncLog();
        vm.prank(SYSTEM_ADDR);
        guardianRef().react(log);
    }

    function guardianRef() internal view virtual returns (ReflexGuardianContinuous);
}

contract ReflexGuardianContinuousTest is ContinuousTestBase {
    ReflexGuardianContinuous internal guardian;
    address internal callbackAddr = makeAddr("callback");

    function guardianRef() internal view override returns (ReflexGuardianContinuous) {
        return guardian;
    }

    function setUp() public {
        _etchSystem();
        _deployPairWithLiquidity(100 ether, 100 ether);
        guardian = new ReflexGuardianContinuous(BASE_SEPOLIA, address(pair), BASE_SEPOLIA);
        guardian.setCallback(callbackAddr);
        guardian.configure(true, 0.8 ether, 1.2 ether);
    }

    function _reactRaw(uint256 r0_, uint256 r1_) internal {
        vm.prank(SYSTEM_ADDR);
        guardian.react(_syncLog(r0_, r1_));
    }

    function test_constructor_subscribesToPairSync() public view {
        assertEq(system.subscriptionCount(), 1);
        assertEq(system.subChainId(), BASE_SEPOLIA);
        assertEq(system.subContract(), address(pair));
        assertEq(system.subTopic0(), SYNC_TOPIC_0);
    }

    function test_startsWatching_afterConfigure() public view {
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Watching));
    }

    function test_insideBand_noFire() public {
        _reactRaw(100 ether, 100 ether);
        assertEq(system.callbackCount(), 0);
        assertEq(guardian.lastPrice(), 1 ether);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Watching));
        assertEq(guardian.fireCount(), 0);
    }

    function test_fireOnBandExit_stopLoss() public {
        _reactRaw(100 ether, 70 ether);
        assertEq(system.callbackCount(), 1);
        assertEq(system.lastCallbackChainId(), BASE_SEPOLIA);
        assertEq(system.lastCallbackRecipient(), callbackAddr);
        assertEq(system.lastCallbackGasLimit(), 1_000_000);
        bytes memory expected =
            abi.encodeWithSignature("executeGuard(address,uint256,uint8)", address(0), 0.7 ether, uint8(1));
        assertEq(system.lastCallbackPayload(), expected);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Fired));
        assertEq(guardian.lastTriggerPrice(), 0.7 ether);
        assertEq(guardian.lastTriggerKind(), 1);
        assertEq(guardian.fireCount(), 1);
    }

    function test_fireOnBandExit_takeProfit() public {
        _reactRaw(100 ether, 125 ether);
        assertEq(system.callbackCount(), 1);
        bytes memory expected =
            abi.encodeWithSignature("executeGuard(address,uint256,uint8)", address(0), 1.25 ether, uint8(2));
        assertEq(system.lastCallbackPayload(), expected);
        assertEq(guardian.lastTriggerKind(), 2);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Fired));
    }

    function test_noSecondFire_whilePriceRemainsOutside() public {
        _reactRaw(100 ether, 70 ether); // fires (0.7)
        _reactRaw(100 ether, 60 ether); // deeper outside: priced, no fire
        _reactRaw(100 ether, 55 ether); // deeper still: priced, no fire
        assertEq(system.callbackCount(), 1);
        assertEq(guardian.fireCount(), 1);
        assertEq(guardian.lastPrice(), 0.55 ether); // still tracking while Fired
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Fired));
    }

    function test_noFire_whenExcursionCrossesToOtherSide() public {
        _reactRaw(100 ether, 70 ether); // stop-loss fire
        _reactRaw(100 ether, 130 ether); // overshoots to take-profit side: still an excursion, no re-arm, no fire
        assertEq(system.callbackCount(), 1);
        assertEq(guardian.autoRearmCount(), 0);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Fired));
    }

    function test_autoRearm_onReentry() public {
        _reactRaw(100 ether, 70 ether);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Fired));

        vm.expectEmit(false, false, false, true, address(guardian));
        emit ReflexGuardianContinuous.AutoRearmed(0.9 ether);
        _reactRaw(100 ether, 90 ether); // 0.9 is back inside [0.8, 1.2]

        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Watching));
        assertEq(guardian.autoRearmCount(), 1);
        assertEq(system.callbackCount(), 1); // re-entry itself requests no callback
    }

    function test_secondFire_onNextExit_afterAutoRearm() public {
        _reactRaw(100 ether, 70 ether); // fire 1 (stop-loss)
        _reactRaw(100 ether, 100 ether); // re-entry: auto re-arm
        _reactRaw(100 ether, 130 ether); // exit 2 (take-profit): fires again
        assertEq(system.callbackCount(), 2);
        assertEq(guardian.fireCount(), 2);
        assertEq(guardian.autoRearmCount(), 1);
        assertEq(guardian.lastTriggerKind(), 2);
        bytes memory expected =
            abi.encodeWithSignature("executeGuard(address,uint256,uint8)", address(0), 1.3 ether, uint8(2));
        assertEq(system.lastCallbackPayload(), expected);
    }

    function test_inBandWhileWatching_noAutoRearm() public {
        _reactRaw(100 ether, 110 ether);
        _reactRaw(100 ether, 90 ether);
        assertEq(guardian.autoRearmCount(), 0);
        assertEq(system.callbackCount(), 0);
    }

    function test_manualRearm_overrideStillWorks() public {
        _reactRaw(100 ether, 70 ether);
        guardian.rearm();
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Watching));
        _reactRaw(100 ether, 60 ether); // still outside, but manually re-armed: fires
        assertEq(system.callbackCount(), 2);
    }

    function test_rearm_revertsWhenNotFired() public {
        vm.expectRevert();
        guardian.rearm();
    }

    function test_disarm_stopsWatching() public {
        guardian.disarm();
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Unconfigured));
        _reactRaw(100 ether, 10 ether);
        assertEq(system.callbackCount(), 0);
    }

    function test_react_onlySystem() public {
        vm.expectRevert();
        guardian.react(_syncLog(100 ether, 70 ether));
    }

    function test_react_ignoresForeignContract() public {
        IReactive.LogRecord memory log = _syncLog(100 ether, 10 ether);
        log.contractAddress = makeAddr("someOtherPair");
        vm.prank(SYSTEM_ADDR);
        guardian.react(log);
        assertEq(system.callbackCount(), 0);
        assertEq(guardian.lastPrice(), 0);
    }

    function test_configure_validatesBand() public {
        vm.expectRevert();
        guardian.configure(true, 1.2 ether, 1.2 ether);
        vm.expectRevert();
        guardian.configure(true, 0, 1.2 ether);
    }

    function test_configure_onlyOwner() public {
        vm.prank(makeAddr("intruder"));
        vm.expectRevert();
        guardian.configure(true, 0.5 ether, 2 ether);
    }
}

contract ReflexPositionVaultTest is ContinuousTestBase {
    ReflexPositionVault internal vault;
    MockERC20 internal token;
    address internal callbackAddr = makeAddr("callback");
    address internal callback2 = makeAddr("callback2");
    uint256 internal constant TRANCHE = 10 ether;

    function guardianRef() internal view override returns (ReflexGuardianContinuous) {
        return ReflexGuardianContinuous(payable(address(0)));
    }

    function setUp() public {
        token = new MockERC20("Position", "POS");
        token.mint(address(this), 1_000 ether);
        vault = new ReflexPositionVault(address(token));
    }

    function _fundVault(uint256 amount_) internal {
        token.approve(address(vault), amount_);
        vault.deposit(amount_);
    }

    function test_deposit_andBalance() public {
        _fundVault(100 ether);
        assertEq(vault.balance(), 100 ether);
        assertEq(token.balanceOf(address(vault)), 100 ether);
    }

    function test_standingApproval_grantedAtTranche() public {
        vault.setTranche(TRANCHE);
        vault.setCallback(callbackAddr);
        assertEq(token.allowance(address(vault), callbackAddr), TRANCHE);
        assertEq(vault.standingAllowance(), TRANCHE);
    }

    function test_refreshAllowance_restoresAfterDrawdown() public {
        _fundVault(100 ether);
        vault.setTranche(TRANCHE);
        vault.setCallback(callbackAddr);
        // The callback draws its tranche.
        vm.prank(callbackAddr);
        token.transferFrom(address(vault), address(this), TRANCHE);
        assertEq(token.allowance(address(vault), callbackAddr), 0);
        // Anyone can refresh; it restores exactly one tranche, never more.
        vm.prank(makeAddr("passerby"));
        vault.refreshAllowance();
        assertEq(token.allowance(address(vault), callbackAddr), TRANCHE);
        // Refreshing again is a no-op: the approval never stacks.
        vault.refreshAllowance();
        assertEq(token.allowance(address(vault), callbackAddr), TRANCHE);
    }

    function test_setTranche_resetsAllowanceExactly() public {
        vault.setTranche(TRANCHE);
        vault.setCallback(callbackAddr);
        vault.setTranche(4 ether);
        assertEq(token.allowance(address(vault), callbackAddr), 4 ether);
        vault.setTranche(25 ether);
        assertEq(token.allowance(address(vault), callbackAddr), 25 ether);
    }

    function test_setCallback_revokesPrevious() public {
        vault.setTranche(TRANCHE);
        vault.setCallback(callbackAddr);
        vault.setCallback(callback2);
        assertEq(token.allowance(address(vault), callbackAddr), 0);
        assertEq(token.allowance(address(vault), callback2), TRANCHE);
    }

    function test_trancheAccounting_acrossDrawdowns() public {
        _fundVault(35 ether);
        vault.setTranche(TRANCHE);
        vault.setCallback(callbackAddr);
        for (uint256 i = 0; i < 3; i++) {
            vm.prank(callbackAddr);
            token.transferFrom(address(vault), address(this), TRANCHE);
            vault.refreshAllowance();
            assertEq(token.allowance(address(vault), callbackAddr), TRANCHE);
        }
        assertEq(vault.balance(), 5 ether); // 35 - 3*10: exactly three tranches released
    }

    function test_withdraw_byOwner() public {
        _fundVault(50 ether);
        uint256 before = token.balanceOf(address(this));
        vault.withdraw(address(token), 20 ether);
        assertEq(token.balanceOf(address(this)), before + 20 ether);
        assertEq(vault.balance(), 30 ether);
    }

    function test_withdraw_onlyOwner() public {
        _fundVault(50 ether);
        vm.prank(makeAddr("intruder"));
        vm.expectRevert();
        vault.withdraw(address(token), 1 ether);
    }

    function test_admin_onlyOwner() public {
        vm.prank(makeAddr("intruder"));
        vm.expectRevert();
        vault.setTranche(1 ether);
        vm.prank(makeAddr("intruder"));
        vm.expectRevert();
        vault.setCallback(callbackAddr);
        vm.prank(makeAddr("intruder"));
        vm.expectRevert();
        vault.deposit(1 ether);
    }
}

contract ReflexCallbackContinuousTest is ContinuousTestBase {
    MockCallbackProxy internal proxy;
    ReflexPositionVault internal vault;
    ReflexCallbackContinuous internal callback;
    address internal guardianAddr = makeAddr("guardian");
    uint256 internal constant AMOUNT = 10 ether;

    function guardianRef() internal view override returns (ReflexGuardianContinuous) {
        return ReflexGuardianContinuous(payable(address(0)));
    }

    function setUp() public {
        _deployPairWithLiquidity(100 ether, 100 ether);
        proxy = new MockCallbackProxy();
        vault = new ReflexPositionVault(address(token0));
        callback = new ReflexCallbackContinuous(
            IPayable(payable(address(proxy))),
            guardianAddr,
            address(pair),
            address(vault),
            true,
            AMOUNT,
            0.8 ether,
            1.2 ether
        );
        vault.setTranche(AMOUNT);
        vault.setCallback(address(callback));
        token0.approve(address(vault), 100 ether);
        vault.deposit(50 ether);
    }

    /// @dev Dump token0 into the pair so its price falls below the floor.
    function _movePriceDown() internal returns (uint112 r0, uint112 r1) {
        token0.transfer(address(pair), 30 ether);
        uint256 out = PriceMath.swapAmountOut(30 ether, 100 ether, 100 ether);
        pair.swap(0, out, address(this));
        return pair.getReserves();
    }

    /// @dev Pump token0's price above the ceiling by dumping token1.
    function _movePriceUp() internal returns (uint112 r0, uint112 r1) {
        token1.transfer(address(pair), 30 ether);
        uint256 out = PriceMath.swapAmountOut(30 ether, 100 ether, 100 ether);
        pair.swap(out, 0, address(this));
        return pair.getReserves();
    }

    function test_execute_stopLoss_swapsResetsAndRestoresAllowance() public {
        (uint112 r0, uint112 r1) = _movePriceDown();
        uint256 expectedPrice = PriceMath.spotPrice(true, r0, r1);
        uint256 expectedOut = PriceMath.swapAmountOut(AMOUNT, r0, r1);

        vm.expectEmit(true, false, false, true, address(callback));
        emit ReflexCallbackContinuous.Executed(1, 0.7 ether, expectedPrice, AMOUNT, expectedOut);
        vm.expectEmit(false, false, false, true, address(callback));
        emit ReflexCallbackContinuous.SelfReset(1);

        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.7 ether, 1);

        // Proceeds went to the vault; one tranche of the position was sold.
        assertEq(token1.balanceOf(address(vault)), expectedOut);
        assertEq(vault.balance(), 50 ether - AMOUNT);
        // Self-reset: armed again immediately, no owner transaction involved.
        assertEq(uint256(callback.status()), uint256(ReflexCallbackContinuous.GuardStatus.Armed));
        assertEq(callback.executionCount(), 1);
        // Standing approval whole again at rest.
        assertEq(vault.standingAllowance(), AMOUNT);

        (uint8 kind, uint256 observed, uint256 executedPrice, uint256 amountIn, uint256 amountOut,) =
            callback.lastExecution();
        assertEq(kind, 1);
        assertEq(observed, 0.7 ether);
        assertEq(executedPrice, expectedPrice);
        assertEq(amountIn, AMOUNT);
        assertEq(amountOut, expectedOut);
    }

    function test_execute_secondFiring_noOwnerTransactionBetween() public {
        _movePriceDown();
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
        assertEq(callback.executionCount(), 1);

        // Bring the price back inside the band by buying token0 back.
        (uint112 r0, uint112 r1) = pair.getReserves();
        uint256 inAmt = 30 ether;
        token1.transfer(address(pair), inAmt);
        uint256 outBack = PriceMath.swapAmountOut(inAmt, r1, r0);
        pair.swap(outBack, 0, address(this));
        (uint112 m0, uint112 m1) = pair.getReserves();
        uint256 midPrice = PriceMath.spotPrice(true, m0, m1);
        assertGe(midPrice, 0.8 ether);
        assertLe(midPrice, 1.2 ether);

        // Push it out again and execute a second time. Nobody re-armed the
        // callback or topped up the vault in between.
        token0.transfer(address(pair), 40 ether);
        (uint112 c0, uint112 c1) = pair.getReserves();
        uint256 out2 = PriceMath.swapAmountOut(40 ether, c0, c1);
        pair.swap(0, out2, address(this));
        (uint112 d0, uint112 d1) = pair.getReserves();
        assertLt(PriceMath.spotPrice(true, d0, d1), 0.8 ether);

        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.6 ether, 1);

        assertEq(callback.executionCount(), 2);
        assertEq(uint256(callback.status()), uint256(ReflexCallbackContinuous.GuardStatus.Armed));
        assertEq(vault.balance(), 50 ether - 2 * AMOUNT); // exactly two tranches sold
        assertEq(vault.standingAllowance(), AMOUNT);
    }

    function test_execute_takeProfit() public {
        (uint112 r0, uint112 r1) = _movePriceUp();
        uint256 expectedOut = PriceMath.swapAmountOut(AMOUNT, r0, r1);
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 1.5 ether, 2);
        assertEq(token1.balanceOf(address(vault)), expectedOut);
        (uint8 kind,,,,,) = callback.lastExecution();
        assertEq(kind, 2);
        assertEq(uint256(callback.status()), uint256(ReflexCallbackContinuous.GuardStatus.Armed));
    }

    function test_abort_whenPriceBackInsideBand() public {
        uint256 vaultToken0Before = vault.balance();
        uint256 vaultToken1Before = token1.balanceOf(address(vault));
        vm.expectEmit(true, false, false, true, address(callback));
        emit ReflexCallbackContinuous.ExecutionAborted(1, 1 ether, "price back inside the band");
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.79 ether, 1);
        // Preserved abort behaviour: still armed, nothing pulled, no execution counted.
        assertEq(uint256(callback.status()), uint256(ReflexCallbackContinuous.GuardStatus.Armed));
        assertEq(callback.executionCount(), 0);
        assertEq(vault.balance(), vaultToken0Before);
        assertEq(token1.balanceOf(address(vault)), vaultToken1Before);
    }

    function test_abort_whenTriggerKindChanged() public {
        (uint112 r0, uint112 r1) = _movePriceUp(); // price is in take-profit territory now
        vm.expectEmit(true, false, false, true, address(callback));
        emit ReflexCallbackContinuous.ExecutionAborted(1, PriceMath.spotPrice(true, r0, r1), "trigger kind changed");
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
        assertEq(callback.executionCount(), 0);
        assertEq(vault.balance(), 50 ether);
    }

    function test_wrongGuardian_reverts() public {
        _movePriceDown();
        vm.prank(address(proxy));
        vm.expectRevert();
        callback.executeGuard(makeAddr("impostor"), 0.7 ether, 1);
    }

    function test_notThroughProxy_reverts() public {
        _movePriceDown();
        vm.prank(makeAddr("attacker"));
        vm.expectRevert();
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
    }

    function test_skipsWhenDisarmed() public {
        callback.disarm(); // test contract is the vault owner, so it may administer
        _movePriceDown();
        vm.prank(address(proxy));
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
        assertEq(callback.executionCount(), 0);
        assertEq(vault.balance(), 50 ether);
        assertEq(uint256(callback.status()), uint256(ReflexCallbackContinuous.GuardStatus.Disarmed));
    }

    function test_pullReverts_whenVaultUnderfunded() public {
        // Drain the vault below one tranche; the next execution must fail loudly.
        vault.withdraw(address(token0), 45 ether);
        assertEq(vault.balance(), 5 ether);
        _movePriceDown();
        vm.prank(address(proxy));
        vm.expectRevert();
        callback.executeGuard(guardianAddr, 0.7 ether, 1);
        assertEq(callback.executionCount(), 0);
    }
}

/// @notice The whole continuous loop in one place: guardian fires, callback
///         executes and self-resets, guardian ignores the continuing excursion,
///         re-arms itself on re-entry, and fires a second time — with no owner
///         transaction to either contract anywhere in the sequence.
contract ContinuousEndToEndTest is ContinuousTestBase {
    ReflexGuardianContinuous internal guardian;
    MockCallbackProxy internal proxy;
    ReflexPositionVault internal vault;
    ReflexCallbackContinuous internal callback;
    uint256 internal constant AMOUNT = 10 ether;

    function guardianRef() internal view override returns (ReflexGuardianContinuous) {
        return guardian;
    }

    function setUp() public {
        _etchSystem();
        _deployPairWithLiquidity(100 ether, 100 ether);
        proxy = new MockCallbackProxy();
        vault = new ReflexPositionVault(address(token0));
        guardian = new ReflexGuardianContinuous(BASE_SEPOLIA, address(pair), BASE_SEPOLIA);
        callback = new ReflexCallbackContinuous(
            IPayable(payable(address(proxy))),
            address(guardian),
            address(pair),
            address(vault),
            true,
            AMOUNT,
            0.8 ether,
            1.2 ether
        );
        guardian.setCallback(address(callback));
        guardian.configure(true, 0.8 ether, 1.2 ether);
        vault.setTranche(AMOUNT);
        vault.setCallback(address(callback));
        token0.approve(address(vault), 100 ether);
        vault.deposit(50 ether);
    }

    /// @dev Deliver the guardian's most recent firing to the callback, the way
    ///      the network would: the payload the guardian recorded carries the
    ///      trigger price and kind (read back here from the guardian's own
    ///      diagnostic state), and the call arrives through the proxy with the
    ///      guardian's address injected as the authenticated sender.
    function _deliverLastCallback() internal {
        uint256 price = guardian.lastTriggerPrice();
        uint8 kind = guardian.lastTriggerKind();
        vm.prank(address(proxy));
        callback.executeGuard(address(guardian), price, kind);
    }

    function _dump(uint256 amount_) internal {
        token0.transfer(address(pair), amount_);
        (uint112 r0, uint112 r1) = pair.getReserves();
        uint256 out = PriceMath.swapAmountOut(amount_, r0, r1);
        pair.swap(0, out, address(this));
    }

    function test_fullContinuousCycle_twoFiringsNoOwnerTouch() public {
        // (a) Push the price below the floor: the guardian fires once.
        _dump(30 ether);
        _react();
        assertEq(system.callbackCount(), 1);
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Fired));
        _deliverLastCallback();
        assertEq(callback.executionCount(), 1);
        assertEq(uint256(callback.status()), uint256(ReflexCallbackContinuous.GuardStatus.Armed));

        // (b) The price falls further: priced, but no second firing.
        _dump(5 ether);
        _react();
        assertEq(system.callbackCount(), 1);
        assertEq(guardian.fireCount(), 1);

        // (c) Restore the price to exactly 1.0 by balancing the pair and
        // syncing: the guardian re-arms ITSELF on this Sync.
        (uint112 r0, uint112 r1) = pair.getReserves();
        if (r0 > r1) token1.transfer(address(pair), uint256(r0) - uint256(r1));
        else if (r1 > r0) token0.transfer(address(pair), uint256(r1) - uint256(r0));
        pair.sync();
        _react();
        assertEq(uint256(guardian.state()), uint256(ReflexGuardianContinuous.GuardState.Watching));
        assertEq(guardian.autoRearmCount(), 1);
        assertEq(system.callbackCount(), 1);

        // (d) Push the price out again: a second firing, delivered and executed.
        _dump(30 ether);
        _react();
        assertEq(system.callbackCount(), 2);
        assertEq(guardian.fireCount(), 2);
        _deliverLastCallback();
        assertEq(callback.executionCount(), 2);
        assertEq(vault.balance(), 50 ether - 2 * AMOUNT);
        assertEq(vault.standingAllowance(), AMOUNT);
    }
}
