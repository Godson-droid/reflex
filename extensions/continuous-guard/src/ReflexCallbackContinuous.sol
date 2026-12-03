// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { AbstractCallback } from "@reactive/src/base/AbstractCallback.sol";

import { IERC20Minimal } from "./interfaces/IERC20Minimal.sol";
import { IReflexPair } from "./interfaces/IReflexPair.sol";
import { PriceMath } from "./PriceMath.sol";
import { ReflexPositionVault } from "./ReflexPositionVault.sol";

/// @title ReflexCallbackContinuous
/// @notice The destination-chain half of the continuous guard (extension; the
///         submitted ReflexCallback is unchanged). Authentication, live
///         re-pricing, and the abort behaviour are IDENTICAL to the submitted
///         callback: the price is re-derived on-chain at delivery, and if the
///         market has recovered into the band (or the trigger kind no longer
///         matches) the execution aborts cleanly and the guard stays armed.
/// @dev Differences from the submitted ReflexCallback, in full:
///        1. SELF-RESETTING: after a successful execution the submitted
///           callback latches into `Executed` until the owner re-arms it. This
///           variant records the execution and returns its status to `Armed`
///           in the same transaction (event `SelfReset`), so the next firing
///           of a continuous guardian can execute with no owner transaction
///           in between. The status enum therefore drops the resting
///           `Executed` state: {Armed, Disarmed}.
///        2. POSITION SOURCE: the submitted callback pulls from the position
///           owner's wallet under a per-arming allowance. This variant pulls
///           from a ReflexPositionVault (the constructor's `owner_` IS the
///           vault, and proceeds are paid to the vault), and calls
///           `vault.refreshAllowance()` before each pull so the standing
///           one-tranche approval is renewed by the execution flow itself.
///           The configured `amount` must equal the vault's tranche; the two
///           are set independently at deployment and must agree, or the pull
///           reverts loudly — the same failure philosophy as the submitted
///           design.
///        3. `executionCount` counts lifetime executions.
///        4. `rearm` is kept as an owner recovery/band-change function; the
///           continuous flow never calls it.
contract ReflexCallbackContinuous is AbstractCallback {
    enum GuardStatus {
        Armed,
        Disarmed
    }

    /// @notice Record of the most recent executed protection.
    struct Execution {
        uint8 kind;
        uint256 observedPrice; // Price the guardian saw on Lasna.
        uint256 executedPrice; // Price re-derived on this chain at execution time.
        uint256 amountIn;
        uint256 amountOut;
        uint256 timestamp;
    }

    event Executed(
        uint8 indexed kind, uint256 observedPrice, uint256 executedPrice, uint256 amountIn, uint256 amountOut
    );
    event ExecutionAborted(uint8 indexed kind, uint256 currentPrice, string reason);
    event ExecutionSkipped(uint8 indexed kind, string reason);
    /// @notice Emitted at the end of every successful execution: the guard has
    ///         reset itself to Armed and is ready for the next firing.
    event SelfReset(uint256 executionCount);
    event Rearmed(uint256 amount, uint256 stopLossPrice, uint256 takeProfitPrice);
    event Disarmed();

    /// @notice The position holder: in this variant the vault contract, which
    ///         is both the source of the sold tokens (via its standing
    ///         allowance) and the recipient of the proceeds.
    address public immutable owner;
    ReflexPositionVault public immutable vault;
    IReflexPair public immutable pair;

    bool public sellToken0;
    uint256 public amount;
    uint256 public stopLossPrice;
    uint256 public takeProfitPrice;
    GuardStatus public status;
    Execution public lastExecution;
    uint256 public executionCount;

    modifier onlyOwner() {
        require(msg.sender == owner || msg.sender == vault.owner(), "ReflexCallbackContinuous: owner only");
        _;
    }

    /// @param callbackProxy_ The destination chain's callback proxy
    ///        (Base Sepolia: 0x476F44b11F5C942c58f4c8E3d0300E5710743585).
    /// @param guardian_ The ReflexGuardianContinuous on Lasna authorized to
    ///        trigger this contract.
    /// @param pair_ The pair to swap on — the same pair the guardian watches.
    /// @param vault_ The ReflexPositionVault holding the position. It is the
    ///        token source and proceeds recipient (the `owner` role of the
    ///        submitted design, held by a contract instead of a wallet).
    constructor(
        IPayable callbackProxy_,
        address guardian_,
        address pair_,
        address vault_,
        bool sellToken0_,
        uint256 amount_,
        uint256 stopLossPrice_,
        uint256 takeProfitPrice_
    )
        payable
        AbstractCallback(callbackProxy_, guardian_)
    {
        require(vault_ != address(0) && pair_ != address(0), "ReflexCallbackContinuous: zero address");
        require(amount_ > 0, "ReflexCallbackContinuous: zero amount");
        require(stopLossPrice_ > 0 && takeProfitPrice_ > stopLossPrice_, "ReflexCallbackContinuous: bad band");
        vault = ReflexPositionVault(vault_);
        owner = vault_;
        pair = IReflexPair(pair_);
        sellToken0 = sellToken0_;
        amount = amount_;
        stopLossPrice = stopLossPrice_;
        takeProfitPrice = takeProfitPrice_;
        status = GuardStatus.Armed;
    }

    /// @notice Executes the protective swap. Called by Reactive Network via the
    ///         callback proxy; `reactive_` is injected by the network (the payload's
    ///         first argument), never trusted from user input.
    /// @param observedPrice_ The price the guardian observed when it fired.
    /// @param kind_ Trigger kind (PriceMath.KIND_STOP_LOSS / KIND_TAKE_PROFIT).
    function executeGuard(address reactive_, uint256 observedPrice_, uint8 kind_)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        if (status != GuardStatus.Armed) {
            emit ExecutionSkipped(kind_, "guard not armed");
            return;
        }

        (uint112 reserve0, uint112 reserve1) = pair.getReserves();
        uint256 price = PriceMath.spotPrice(sellToken0, reserve0, reserve1);
        uint8 kindNow = PriceMath.evaluate(price, stopLossPrice, takeProfitPrice);
        if (kindNow == PriceMath.KIND_NONE) {
            emit ExecutionAborted(kind_, price, "price back inside the band");
            return;
        }
        if (kindNow != kind_) {
            emit ExecutionAborted(kind_, price, "trigger kind changed");
            return;
        }

        address tokenSell = sellToken0 ? pair.token0() : pair.token1();
        (uint256 reserveIn, uint256 reserveOut) =
            sellToken0 ? (uint256(reserve0), uint256(reserve1)) : (uint256(reserve1), uint256(reserve0));
        uint256 amountOut = PriceMath.swapAmountOut(amount, reserveIn, reserveOut);

        // Renew the standing one-tranche approval before pulling. The vault
        // only ever restores allowance(vault, this) to the configured tranche,
        // so this call cannot enlarge the guard's reach; if it fails, the
        // execution fails loudly here rather than partially at the pull.
        vault.refreshAllowance();

        // Record the execution first. If the swap below reverts, the whole
        // transaction reverts with it, so this ordering costs nothing and
        // removes any reentrancy window. The one difference from the submitted
        // callback: the status returns to Armed instead of latching Executed —
        // the self-reset that makes the guard continuous.
        executionCount++;
        lastExecution = Execution({
            kind: kind_,
            observedPrice: observedPrice_,
            executedPrice: price,
            amountIn: amount,
            amountOut: amountOut,
            timestamp: block.timestamp
        });
        status = GuardStatus.Armed;

        // Pull one tranche from the vault directly into the pair, then settle
        // the swap with the proceeds addressed to the vault. If the vault's
        // balance or allowance has shrunk below the tranche this reverts — a
        // loud failure, never a silent partial protection.
        require(
            IERC20Minimal(tokenSell).transferFrom(owner, address(pair), amount),
            "ReflexCallbackContinuous: token pull failed"
        );
        if (sellToken0) {
            pair.swap(0, amountOut, owner);
        } else {
            pair.swap(amountOut, 0, owner);
        }

        // Restore the standing approval to a full tranche so the guard is
        // whole at rest, not only inside the next execution.
        vault.refreshAllowance();

        emit Executed(kind_, observedPrice_, price, amount, amountOut);
        emit SelfReset(executionCount);
    }

    /// @notice Owner recovery: re-set amount and band and force the status to
    ///         Armed (e.g. after a disarm, or to change the band — the guardian
    ///         on Lasna and the vault tranche must be changed to match). Not
    ///         used by the continuous flow.
    function rearm(uint256 amount_, uint256 stopLossPrice_, uint256 takeProfitPrice_) external onlyOwner {
        require(amount_ > 0, "ReflexCallbackContinuous: zero amount");
        require(stopLossPrice_ > 0 && takeProfitPrice_ > stopLossPrice_, "ReflexCallbackContinuous: bad band");
        amount = amount_;
        stopLossPrice = stopLossPrice_;
        takeProfitPrice = takeProfitPrice_;
        status = GuardStatus.Armed;
        emit Rearmed(amount_, stopLossPrice_, takeProfitPrice_);
    }

    /// @notice Stand the guard down; callbacks are acknowledged but never executed.
    function disarm() external onlyOwner {
        status = GuardStatus.Disarmed;
        emit Disarmed();
    }

    /// @notice Recover tokens sent to this contract by mistake. (The swap flow
    ///         never holds tokens: input goes vault -> pair, output pair -> vault.)
    function rescueToken(address token_, uint256 amount_) external onlyOwner {
        require(token_ != address(0), "ReflexCallbackContinuous: zero token");
        require(IERC20Minimal(token_).transfer(vault.owner(), amount_), "ReflexCallbackContinuous: rescue failed");
    }

    /// @notice Settles outstanding callback debt with the proxy from this
    ///         contract's own balance. Permissionless, mirroring the submitted
    ///         callback.
    function coverDebt() external {
        _coverDebt();
    }
}
