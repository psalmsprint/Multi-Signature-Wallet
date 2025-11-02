// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

contract BadReceiver {
    fallback() external payable {
        revert();
    }

    receive() external payable {
        revert();
    }
}
