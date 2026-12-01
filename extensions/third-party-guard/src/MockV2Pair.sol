// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import { IERC20Minimal } from "../../src/interfaces/IERC20Minimal.sol";

/// @title MockV2Pair
/// @notice A faithful miniature of a canonical Uniswap V2 pair, used to prove the
///         ReflexV2Adapter against the real V2 calling convention: 3-value
///         `getReserves`, 4-argument `swap`, balance-based input accounting and
///         the 0.3% fee invariant check, exactly as UniswapV2Pair performs them.
/// @dev Liquidity is seeded by transferring tokens in and calling `sync()`,
///      mirroring how a pair's reserves track its balances.
contract MockV2Pair {
    event Sync(uint112 reserve0, uint112 reserve1);
    event Swap(
        address indexed sender, uint256 amount0In, uint256 amount1In, uint256 amount0Out, uint256 amount1Out, address indexed to
    );

    address public immutable token0;
    address public immutable token1;

    uint112 private reserve0;
    uint112 private reserve1;
    uint32 private blockTimestampLast;

    constructor(address token0_, address token1_) {
        token0 = token0_;
        token1 = token1_;
    }

    function getReserves() public view returns (uint112, uint112, uint32) {
        return (reserve0, reserve1, blockTimestampLast);
    }

    function sync() external {
        _update(
            IERC20Minimal(token0).balanceOf(address(this)), IERC20Minimal(token1).balanceOf(address(this))
        );
    }

    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata) external {
        require(amount0Out > 0 || amount1Out > 0, "MockV2Pair: INSUFFICIENT_OUTPUT_AMOUNT");
        require(amount0Out < reserve0 && amount1Out < reserve1, "MockV2Pair: INSUFFICIENT_LIQUIDITY");
        require(to != token0 && to != token1, "MockV2Pair: INVALID_TO");

        if (amount0Out > 0) require(IERC20Minimal(token0).transfer(to, amount0Out), "MockV2Pair: transfer failed");
        if (amount1Out > 0) require(IERC20Minimal(token1).transfer(to, amount1Out), "MockV2Pair: transfer failed");

        uint256 balance0 = IERC20Minimal(token0).balanceOf(address(this));
        uint256 balance1 = IERC20Minimal(token1).balanceOf(address(this));
        uint256 amount0In = balance0 > uint256(reserve0) - amount0Out ? balance0 - (uint256(reserve0) - amount0Out) : 0;
        uint256 amount1In = balance1 > uint256(reserve1) - amount1Out ? balance1 - (uint256(reserve1) - amount1Out) : 0;
        require(amount0In > 0 || amount1In > 0, "MockV2Pair: INSUFFICIENT_INPUT_AMOUNT");

        uint256 balance0Adjusted = balance0 * 1000 - amount0In * 3;
        uint256 balance1Adjusted = balance1 * 1000 - amount1In * 3;
        require(
            balance0Adjusted * balance1Adjusted >= uint256(reserve0) * uint256(reserve1) * (1000 ** 2), "MockV2Pair: K"
        );

        _update(balance0, balance1);
        emit Swap(msg.sender, amount0In, amount1In, amount0Out, amount1Out, to);
    }

    function _update(uint256 balance0, uint256 balance1) private {
        reserve0 = uint112(balance0);
        reserve1 = uint112(balance1);
        blockTimestampLast = uint32(block.timestamp % 2 ** 32);
        emit Sync(reserve0, reserve1);
    }
}
