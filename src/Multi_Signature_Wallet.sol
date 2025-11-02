// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";

//______________________
// ERRORS
//______________________

error Multi_SignatureWallet__UnAutorised();
error Multi_Signature_Wallet__InvalidAddr();
error Multi_Signature_Wallet__CantBeZero();
error Multi_Signature_Wallet__DuplicateNotAllowed();
error Multi_Signature_Wallet__Invalid();
error Multi_Signature_Wallet__LimitExceeded();
error Multi_Signature_Wallet_AlreadyConfirmed();
error Multi_Signature_Wallet_TransactionIsExcuted();
error Multi_Signature_Wallet_ExcutionFailed();
error Multi_Signature_Wallet__TransactionExcutionFailed();
error Multi_Signature_Wallet__TransactionCantBeRevoked();
error Multi_Signature_Wallet__NonOwnerCantBeRemoved();
error Multi_Signature_Wallet__RemovalFailed();
error Multi_Signature_Wallet__AlreadyAnOwner();

/*
* @title Multi-Signature Wallet
* @author 0xNicos
* @notice this contract allow multiple owners to collectively manage funds.
* @dev owners approve transaction over a threshold.
*/

contract Multi_Signature_Wallet is ReentrancyGuard {
    //______________________
    // STRUCT
    //______________________

    struct TransactionData {
        // address where transaction will be executed.
        address targetAddress;
        // amount send with the call.
        uint256 value;
        // the function data to excute.
        bytes encodedData;
        // how many owners have confirmed.
        uint256 confirmationCount;
        // whether the transaction is excuted.
        bool executedFlag;
    }

    //______________________
    // State Variable
    //______________________

    // hold the list of who can initialised transactions.
    address[] private s_owners;

    // immutable threshold ensuring consensus before excution.
    uint256 private immutable i_requestConfirmations;

    // track total transaction for easier indexing.
    uint256 private s_transactionCount;

    // look up to verify owners without looping.
    mapping(address => bool) private s_isOwner;

    // store transaction data for each transaction.
    mapping(uint256 transactionId => TransactionData) private s_info;

    // prevent double confirmation to aviod double signing.
    mapping(address => mapping(uint256 transactionId => bool confirmed)) private s_confirmation;

    //______________________
    // ENUM
    //______________________

    enum Action {
        // when proposing new owner.
        ADD_OWNER,
        // used when proposing owner removal.
        REMOVE_OWNER
    }

    //______________________
    // EVENTS
    //______________________

    event TransactionSubmitted(
        address indexed sender, uint256 indexed txId, address indexed targetedAddress, uint256 amount, bytes encodedData
    );
    event TransactionConfirmed(address indexed sender, uint256 transactionId);
    event TransactionExecuted(uint256 indexed transactionId, address indexed targetAddress, uint256 value);
    event TransactionRevoked(address indexed sender, uint256 indexed transactionId);
    event OwnerAdded(address indexed candidate);
    event OwnerRemoved(address indexed candidate);

    //______________________
    // CONSTRUCTOR
    //______________________

    constructor(address[] memory initialOwners, uint256 requestConfirmations) {
        for (uint256 i = 0; i < initialOwners.length; i++) {
            // prevent deploying with bad input.
            if (initialOwners[i] == address(0)) {
                revert Multi_Signature_Wallet__InvalidAddr();
            }

            if (s_isOwner[initialOwners[i]]) {
                revert Multi_Signature_Wallet__DuplicateNotAllowed();
            }

            // added the initail owner address to the array.
            s_owners.push(initialOwners[i]);

            // enusre the owner is set to be true in the owner mapping.
            s_isOwner[initialOwners[i]] = true;
        }

        // ensure rules for governance safety.
        if (requestConfirmations == 0) {
            revert Multi_Signature_Wallet__CantBeZero();
        }

        // ensure confirmations is realistic.
        if (requestConfirmations > initialOwners.length) {
            revert Multi_Signature_Wallet__LimitExceeded();
        }

        // Store the minimum number of owner approvals required to execute transactions.
        i_requestConfirmations = requestConfirmations;
    }

    /// @notice Restricts function access to registered wallet owners only.
    modifier onlyOwner() {
        if (s_isOwner[msg.sender] != true) {
            revert Multi_SignatureWallet__UnAutorised();
        }
        _;
    }

    // owner propses a transactions.
    // trageted address is the contract or address to be interacted with.
    function submitTransaction(address targetedAddress, uint256 amount, bytes calldata data) external onlyOwner {
        if (targetedAddress == address(0)) {
            revert Multi_Signature_Wallet__InvalidAddr();
        }
        uint256 txId = s_transactionCount;
        s_transactionCount++;

        TransactionData memory transactionData = TransactionData({
            targetAddress: targetedAddress,
            value: amount,
            encodedData: data,
            confirmationCount: 0,
            executedFlag: false
        });

        s_info[txId] = transactionData;

        emit TransactionSubmitted(msg.sender, txId, targetedAddress, amount, data);
    }

    // owners confirm a proposed transactions using it's transaction ID.
    function confirmation(uint256 txId) public onlyOwner {
        TransactionData storage transactionData = s_info[txId];

        if (transactionData.targetAddress == address(0)) {
            revert Multi_Signature_Wallet__Invalid();
        }

        if (transactionData.executedFlag == true) {
            revert Multi_Signature_Wallet_TransactionIsExcuted();
        }

        if (s_confirmation[msg.sender][txId]) {
            revert Multi_Signature_Wallet_AlreadyConfirmed();
        }

        s_confirmation[msg.sender][txId] = true;
        transactionData.confirmationCount++;

        emit TransactionConfirmed(msg.sender, txId);
    }

    // Allow owners to excute transactions whose transactionId has been confirmed.
    function excuteTransaction(uint256 txId) public onlyOwner nonReentrance {
        TransactionData storage transactionData = s_info[txId];

        if (transactionData.targetAddress == address(0)) {
            revert Multi_Signature_Wallet__InvalidAddr();
        }

        if (transactionData.executedFlag == true || transactionData.confirmationCount < i_requestConfirmations) {
            revert Multi_Signature_Wallet_ExcutionFailed();
        }

        transactionData.executedFlag = true;

        (bool success,) =
            (transactionData.targetAddress).call{value: transactionData.value}(transactionData.encodedData);
        {
            if (success) {
                emit TransactionExecuted(txId, transactionData.targetAddress, transactionData.value);
            } else {
                revert Multi_Signature_Wallet__TransactionExcutionFailed();
            }
        }
    }

    // Allows owners to revoke their confirmation for a transaction that has not yet been executed.
    // Gives owners flexibility to change their decision before execution.
    function revokeConfirmation(uint256 txId) public onlyOwner {
        TransactionData storage transactionData = s_info[txId];

        if (transactionData.targetAddress == address(0)) {
            revert Multi_Signature_Wallet__InvalidAddr();
        }

        if (transactionData.executedFlag == true) {
            revert Multi_Signature_Wallet_TransactionIsExcuted();
        }

        if (s_confirmation[msg.sender][txId] == false) {
            revert Multi_Signature_Wallet__TransactionCantBeRevoked();
        }

        s_confirmation[msg.sender][txId] = false;
        transactionData.confirmationCount -= 1;

        emit TransactionRevoked(msg.sender, txId);
    }

    // Allows the addition or removal of owners from the wallet’s owner list.
    function addOrRemoveOwner(Action action, address candidate) external {
        if (msg.sender != address(this)) {
            revert Multi_SignatureWallet__UnAutorised();
        }

        if (candidate == address(0)) {
            revert Multi_Signature_Wallet__InvalidAddr();
        }

        if (action == Action.ADD_OWNER) {
            if (s_isOwner[candidate]) {
                revert Multi_Signature_Wallet__AlreadyAnOwner();
            }

            s_owners.push(candidate);
            s_isOwner[candidate] = true;

            emit OwnerAdded(candidate);
        }

        if (action == Action.REMOVE_OWNER) {
            if (!s_isOwner[candidate]) {
                revert Multi_Signature_Wallet__NonOwnerCantBeRemoved();
            }

            if (s_owners.length < 1 || (s_owners.length - 1) < i_requestConfirmations) {
                revert Multi_Signature_Wallet__RemovalFailed();
            }

            for (uint256 i = 0; i < s_owners.length; i++) {
                if (s_owners[i] == candidate) {
                    uint256 lastIndex = s_owners.length - 1;
                    s_owners[i] = s_owners[lastIndex];
                    s_owners.pop();

                    s_isOwner[candidate] = false;

                    emit OwnerRemoved(candidate);

                    break;
                }
            }
        }
    }

    //______________________
    // Geters
    //______________________

    function getListOwners() external view returns (address[] memory) {
        return s_owners;
    }

    function getOwners(address owner) external view returns (bool) {
        return s_isOwner[owner];
    }

    function getAmount(uint256 txId) external view returns (uint256) {
        TransactionData memory transactionData = s_info[txId];
        return transactionData.value;
    }

    function getExcutionFlag(uint256 txId) external view returns (bool) {
        TransactionData memory transactionData = s_info[txId];
        return transactionData.executedFlag;
    }

    function getConfirmationsCount(uint256 txId) external view returns (uint256) {
        TransactionData memory transactionData = s_info[txId];
        return transactionData.confirmationCount;
    }

    function getTransactionCount() external view returns (uint256) {
        return s_transactionCount;
    }

    function getUserConfirmation(address users, uint256 txId) external view returns (bool) {
        return s_confirmation[users][txId];
    }
}
