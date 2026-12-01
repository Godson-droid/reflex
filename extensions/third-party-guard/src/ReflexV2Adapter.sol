// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { IERC20Minimal } from "./interfaces/IERC20Minimal.sol";
import { IReflexPair } from "./interfaces/IReflexPair.sol";

/// @notice The slice of a canonical Uniswap V2 pair that the adapter needs. Note the
///         two differences from IReflexPair: `getReserves` returns a third value
///         (the block timestamp), and `swap` takes a fourth `data` argument.
interface IUniswapV2PairCanonical {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;
}

/// @title ReflexV2Adapter
/// @notice Lets the submitted, unmodified ReflexCallback trade on a canonical
///         Uniswap V2 pair. The callback speaks IReflexPair (2-value reserves,
///         3-argument swap); a canonical V2 pair speaks 3-value reserves and a
///         4-argument swap. This adapter translates between the two:
///         - reads pass through, truncating the reserves timestamp;
///         - on `swap`, the sold tokens the callback pulled into this adapter are
///           forwarded to the real pair first, then the canonical swap settles
///           with the proceeds addressed exactly where the callback directed.
/// @dev The guardian side needs no adapter: ReflexGuardian only reads `Sync`
///      events, whose signature is identical on a canonical V2 pair, so the
///      guardian watches the real pair directly while the callback trades
///      through this adapter.
contract ReflexV2Adapter is IReflexPair {
    /// @notice The canonical V2 pair this adapter fronts.
    IUniswapV2PairCanonical public immutable realPair;

    constructor(address realPair_) {
        require(realPair_ != address(0), "ReflexV2Adapter: zero pair");
        realPair = IUniswapV2PairCanonical(realPair_);
    }

    /// @inheritdoc IReflexPair
    function token0() external view returns (address) {
        return realPair.token0();
    }

    /// @inheritdoc IReflexPair
    function token1() external view returns (address) {
        return realPair.token1();
    }

    /// @inheritdoc IReflexPair
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1) {
        (reserve0, reserve1,) = realPair.getReserves();
    }

    /// @inheritdoc IReflexPair
    /// @dev ReflexCallback pulls the sold tokens into `address(pair)` — this
    ///      adapter — and then calls this function. The input token is the one
    ///      whose output amount is zero; forward this adapter's full balance of
    ///      it to the real pair, then settle through the canonical swap.
    function swap(uint256 amount0Out, uint256 amount1Out, address to) external {
        address inputToken = amount0Out == 0 ? realPair.token0() : realPair.token1();
        uint256 inputBalance = IERC20Minimal(inputToken).balanceOf(address(this));
        require(inputBalance > 0, "ReflexV2Adapter: no input forwarded");
        require(
            IERC20Minimal(inputToken).transfer(address(realPair), inputBalance), "ReflexV2Adapter: forward failed"
        );
        realPair.swap(amount0Out, amount1Out, to, "");
    }
}
