// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { ISystemContract } from "@reactive/src/interfaces/ISystemContract.sol";
import { IReactive } from "@reactive/src/interfaces/IReactive.sol";
import { AbstractReactive } from "@reactive/src/base/AbstractReactive.sol";

import { PriceMath } from "./PriceMath.sol";

/// @title ReflexGuardianContinuous
/// @notice The continuous variant of ReflexGuardian (extension; the submitted
///         guardian is unchanged). It lives on Reactive Lasna and watches one
///         Uniswap-V2-style pair on an origin chain, exactly like the submitted
///         guardian — same subscription, same pricing, same callback payload —
///         but where the submitted guardian is one-shot (fires once, then waits
///         for the owner to re-arm it), this variant is EDGE TRIGGERED and
///         re-arms ITSELF:
///           - While Watching, the first `Sync` whose price is outside the band
///             fires exactly one callback and moves the guard to Fired.
///           - While Fired, further `Sync` events outside the band are priced
///             but never fire again — a level-triggered guard would drain the
///             position it protects on every tick of a falling market.
///           - The first `Sync` whose price is back INSIDE the band moves the
///             guard back to Watching with no owner transaction (an
///             `AutoRearmed` event is emitted from inside `react()`), so the
///             next band exit fires again.
/// @dev Differences from the submitted ReflexGuardian, in full:
///        1. GuardState: `Armed` is renamed `Watching` and `Triggered` becomes
///           `Fired`; the enum VALUES are unchanged (Unconfigured 0, Watching 1,
///           Fired 2) so existing tooling that reads `state()` numerically
///           keeps working.
///        2. `react()` keeps processing `Sync` events while Fired (the
///           submitted guardian returns immediately unless Armed) so it can
///           observe the re-entry that re-arms it.
///        3. New event `AutoRearmed(uint256 price)` and new counters
///           `fireCount` / `autoRearmCount`.
///        4. `rearm()` is kept as a manual owner override (Fired -> Watching)
///           for recovery; the continuous flow never needs it.
///      Everything else — subscription, payload format, gas limit, threshold
///      agreement with the callback side — is identical to the submitted
///      guardian, and the two are interchangeable from the callback's side
///      except that this variant must be paired with a callback that resets
///      itself (ReflexCallbackContinuous), or later firings are skipped by a
///      one-shot callback that already executed.
contract ReflexGuardianContinuous is AbstractReactive {
    /// @notice Lifecycle of the guard.
    enum GuardState {
        Unconfigured, // Deployed, no band set (or disarmed). react() ignores everything.
        Watching, // Armed and the last observed price was inside the band (or none yet). The next exit fires.
        Fired // Fired once for the current excursion; quiet until the price re-enters the band.
    }

    /// @notice Emitted when the guard fires. `originTxHash` is the origin-chain
    ///         transaction whose `Sync` event crossed the band.
    event Triggered(uint8 indexed kind, uint256 price, uint256 originTxHash);
    /// @notice Emitted from inside `react()` when the price re-enters the band
    ///         after a firing and the guard re-arms itself. No owner transaction
    ///         is involved in this transition.
    event AutoRearmed(uint256 price);
    event Configured(bool sellToken0, uint256 stopLossPrice, uint256 takeProfitPrice);
    event CallbackSet(address indexed callbackContract);
    event Rearmed();
    event Disarmed();

    /// @notice topic0 of `Sync(uint112,uint112)` — the event this contract subscribes to.
    uint256 private constant SYNC_TOPIC_0 = 0x1c411e9a96e071241c2f21f7726b17ae89e3cab4c78be50e062b03a9fffbbad1;

    /// @notice Gas forwarded to the destination callback. Same value as the
    ///         submitted guardian.
    uint64 private constant CALLBACK_GAS_LIMIT = 1_000_000;

    address public immutable owner;
    uint256 public immutable originChainId;
    uint256 public immutable destinationChainId;
    address public immutable pair;

    /// @notice Destination-chain callback that executes the swap. Set after
    ///         deployment, exactly as in the submitted guardian.
    address public callbackContract;

    bool public sellToken0;
    uint256 public stopLossPrice;
    uint256 public takeProfitPrice;
    GuardState public state;

    /// @notice Diagnostics: the most recent price seen, and the price/kind that fired.
    uint256 public lastPrice;
    uint256 public lastTriggerPrice;
    uint8 public lastTriggerKind;

    /// @notice Lifetime counters: how many times this guard has fired, and how
    ///         many times it has re-armed itself on a band re-entry.
    uint256 public fireCount;
    uint256 public autoRearmCount;

    modifier onlyOwner() {
        require(msg.sender == owner, "ReflexGuardianContinuous: owner only");
        _;
    }

    /// @param originChainId_ Chain the watched pair lives on (Base Sepolia: 84532).
    /// @param pair_ The V2-style pair whose `Sync` events carry the price.
    /// @param destinationChainId_ Chain the callback is delivered to.
    constructor(uint256 originChainId_, address pair_, uint256 destinationChainId_) payable {
        owner = msg.sender;
        originChainId = originChainId_;
        pair = pair_;
        destinationChainId = destinationChainId_;
        state = GuardState.Unconfigured;

        SYSTEM.subscribe(originChainId_, pair_, SYNC_TOPIC_0, REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE);
    }

    /// @notice Point the guardian at its callback contract (step 3 of deployment).
    function setCallback(address callbackContract_) external onlyOwner {
        require(callbackContract_ != address(0), "ReflexGuardianContinuous: zero callback");
        callbackContract = callbackContract_;
        emit CallbackSet(callbackContract_);
    }

    /// @notice Set (or replace) the guard band and start watching. The guard
    ///         starts in Watching regardless of where the price currently sits:
    ///         if the first observed `Sync` is already outside the band, that is
    ///         an exit and it fires — the same arming semantics as the submitted
    ///         guardian's `configure`.
    function configure(bool sellToken0_, uint256 stopLossPrice_, uint256 takeProfitPrice_) external onlyOwner {
        require(stopLossPrice_ > 0, "ReflexGuardianContinuous: stop-loss must be positive");
        require(takeProfitPrice_ > stopLossPrice_, "ReflexGuardianContinuous: ceiling must exceed floor");
        sellToken0 = sellToken0_;
        stopLossPrice = stopLossPrice_;
        takeProfitPrice = takeProfitPrice_;
        state = GuardState.Watching;
        emit Configured(sellToken0_, stopLossPrice_, takeProfitPrice_);
    }

    /// @notice Manual owner override: force a Fired guard back to Watching
    ///         without waiting for a band re-entry. Not used by the continuous
    ///         flow; kept from the submitted guardian's surface for recovery.
    function rearm() external onlyOwner {
        require(state == GuardState.Fired, "ReflexGuardianContinuous: not fired");
        state = GuardState.Watching;
        emit Rearmed();
    }

    /// @notice Stand the guard down. `react()` ignores all events while
    ///         unconfigured; the subscription is left in place.
    function disarm() external onlyOwner {
        state = GuardState.Unconfigured;
        emit Disarmed();
    }

    /// @notice Settles outstanding debt to the system contract from this
    ///         contract's own balance. Permissionless, as in the submitted guardian.
    function coverDebt() external {
        _coverDebt();
    }

    /// @inheritdoc IReactive
    /// @dev Non-matching logs fall through silently — reverting here would still
    ///      be billed by the system contract (see the Reactive docs on `react()`).
    function react(LogRecord calldata log_) external onlySystem {
        if (log_.contractAddress != pair || log_.topic0 != SYNC_TOPIC_0) return;
        if (state == GuardState.Unconfigured || callbackContract == address(0)) return;

        // Sync's two non-indexed parameters arrive ABI-encoded as two words.
        (uint256 reserve0, uint256 reserve1) = abi.decode(log_.data, (uint256, uint256));
        if (reserve0 == 0 || reserve1 == 0) return;

        uint256 price = PriceMath.spotPrice(sellToken0, reserve0, reserve1);
        lastPrice = price;
        uint8 kind = PriceMath.evaluate(price, stopLossPrice, takeProfitPrice);

        if (state == GuardState.Fired) {
            // Edge-trigger bookkeeping: the only transition out of Fired that
            // does not need the owner is a re-entry into the band.
            if (kind == PriceMath.KIND_NONE) {
                state = GuardState.Watching;
                autoRearmCount++;
                emit AutoRearmed(price);
            }
            return;
        }

        // Watching: an in-band price is a non-event; an exit fires once.
        if (kind == PriceMath.KIND_NONE) return;

        // Mark fired before requesting the callback: one firing per excursion,
        // even if the same Sync were somehow delivered twice.
        state = GuardState.Fired;
        lastTriggerPrice = price;
        lastTriggerKind = kind;
        fireCount++;

        // The first payload argument is a placeholder. Reactive Network overwrites
        // the first 160 bits with this contract's address, and the callback
        // contract authenticates the call against exactly that value.
        bytes memory payload = abi.encodeWithSignature("executeGuard(address,uint256,uint8)", address(0), price, kind);

        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: destinationChainId,
                recipient: callbackContract,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );

        emit Triggered(kind, price, log_.txHash);
    }
}
