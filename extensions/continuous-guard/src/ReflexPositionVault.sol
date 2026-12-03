// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { IERC20Minimal } from "./interfaces/IERC20Minimal.sol";

/// @title ReflexPositionVault
/// @notice The position holder for the continuous guard. The submitted Reflex
///         design pulls the protected tokens straight from the position
///         owner's wallet under an allowance the owner grants per arming; a
///         continuous guard cannot ask the owner for a fresh approval after
///         every firing, so the position moves into this vault instead:
///           - The owner deposits the sell token once.
///           - The vault grants the paired ReflexCallbackContinuous a STANDING
///             approval of exactly one tranche. `refreshAllowance()` tops the
///             allowance back up to the tranche whenever it has been drawn
///             down; it can never raise it above the tranche, and it can only
///             ever benefit the one configured callback.
///           - The callback pulls one tranche per firing from the vault and
///             sends the swap proceeds back to the vault, so sale proceeds
///             accumulate here alongside the unsold remainder of the position.
///           - The owner can withdraw any token at any time; standing watch
///             never locks the owner out of their own position.
/// @dev The vault is deliberately dumb: it holds tokens and manages one
///      allowance. All trigger logic lives in the guardian, all execution
///      logic in the callback. If the vault's balance falls below one tranche,
///      the callback's pull reverts loudly — the same failure philosophy as
///      the submitted design (never a silent partial protection).
contract ReflexPositionVault {
    event CallbackSet(address indexed callback);
    event TrancheSet(uint256 tranche);
    event AllowanceRefreshed(uint256 allowance);
    event Deposited(address indexed from, uint256 amount);
    event Withdrawn(address indexed token, address indexed to, uint256 amount);

    address public immutable owner;

    /// @notice The sell token this vault holds a position in.
    IERC20Minimal public immutable token;

    /// @notice The one callback allowed to draw tranches from this vault.
    address public callback;

    /// @notice Fixed amount of the sell token released per firing.
    uint256 public tranche;

    modifier onlyOwner() {
        require(msg.sender == owner, "ReflexPositionVault: owner only");
        _;
    }

    constructor(address token_) {
        require(token_ != address(0), "ReflexPositionVault: zero token");
        owner = msg.sender;
        token = IERC20Minimal(token_);
    }

    /// @notice Point the vault at its callback and (re)grant the standing
    ///         approval. Any previous callback's allowance is revoked first.
    function setCallback(address callback_) external onlyOwner {
        require(callback_ != address(0), "ReflexPositionVault: zero callback");
        if (callback != address(0) && callback != callback_) {
            token.approve(callback, 0);
        }
        callback = callback_;
        _refresh();
        emit CallbackSet(callback_);
    }

    /// @notice Set the fixed tranche size and set the standing approval to
    ///         exactly the new size (an admin change is exact, never a top-up).
    function setTranche(uint256 tranche_) external onlyOwner {
        require(tranche_ > 0, "ReflexPositionVault: zero tranche");
        tranche = tranche_;
        if (callback != address(0)) {
            require(token.approve(callback, tranche_), "ReflexPositionVault: approve failed");
        }
        emit TrancheSet(tranche_);
    }

    /// @notice Restore the callback's allowance to exactly one tranche if it
    ///         has been drawn down. Permissionless on purpose: the call can
    ///         only ever set allowance(vault, callback) to the configured
    ///         tranche for the configured callback — no caller can redirect
    ///         it, enlarge it, or spend through it. ReflexCallbackContinuous
    ///         calls this at the start of every execution so a firing never
    ///         depends on an owner transaction to renew the approval.
    function refreshAllowance() external {
        _refresh();
    }

    /// @notice Deposit sell tokens into the vault (the owner must have approved
    ///         the vault for the amount first). A plain transfer to the vault
    ///         address works too; this exists for explicit bookkeeping.
    function deposit(uint256 amount_) external onlyOwner {
        require(amount_ > 0, "ReflexPositionVault: zero deposit");
        require(token.transferFrom(msg.sender, address(this), amount_), "ReflexPositionVault: deposit failed");
        emit Deposited(msg.sender, amount_);
    }

    /// @notice Withdraw any token the vault holds (the remaining position, or
    ///         accumulated proceeds in the pair's other token).
    function withdraw(address token_, uint256 amount_) external onlyOwner {
        require(token_ != address(0) && amount_ > 0, "ReflexPositionVault: bad withdraw");
        require(IERC20Minimal(token_).transfer(owner, amount_), "ReflexPositionVault: withdraw failed");
        emit Withdrawn(token_, owner, amount_);
    }

    /// @notice The vault's current balance of the sell token.
    function balance() external view returns (uint256) {
        return token.balanceOf(address(this));
    }

    /// @notice The callback's current standing allowance.
    function standingAllowance() external view returns (uint256) {
        if (callback == address(0)) return 0;
        return token.allowance(address(this), callback);
    }

    function _refresh() internal {
        if (callback == address(0) || tranche == 0) return;
        if (token.allowance(address(this), callback) < tranche) {
            require(token.approve(callback, tranche), "ReflexPositionVault: approve failed");
            emit AllowanceRefreshed(tranche);
        }
    }
}
