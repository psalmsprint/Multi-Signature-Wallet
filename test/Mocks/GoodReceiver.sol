// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

contract GoodReceiver {
    fallback() external payable {}

    receive() external payable {}
}
