// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

error ReentrancyDetected();

contract ReentrancyGuard {
    uint256 private constant ENTERED = 1;
    uint256 private constant NON_ENTERED = 2;

    uint256 private s_status = NON_ENTERED;

    modifier nonReentrance() {
        if (s_status == ENTERED) {
            revert ReentrancyDetected();
        }

        s_status = ENTERED;
        _;

        s_status = NON_ENTERED;
    }
}
