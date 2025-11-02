// SPDX-License-Identifier: MIT

pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import "../src/Multi_Signature_Wallet.sol";
import {DeployMultiSignatureWallet} from "../script/DeployMultiSignatureWallet.s.sol";
import {HelperConfig} from "../script/HelperConfig.s.sol";
import {BadReceiver} from "./Mocks/BadReciever.sol";
import {GoodReceiver} from "./Mocks/GoodReceiver.sol";

contract TestMultiSignatureWallet is Test {
    Multi_Signature_Wallet multi_Signature;
    DeployMultiSignatureWallet deployer;
    HelperConfig helper;
    BadReceiver bad;
    GoodReceiver good;

    address[] private owners;
    uint256 private requestConfirmation = 3;

    uint256 txId;

    address user1 = makeAddr("user1");
    address user2 = makeAddr("user2");
    address user3 = makeAddr("user3");
    address user4 = makeAddr("user4");
    address targetAddress = makeAddr("targetAddress");

    uint256 private constant AMOUNT = 10 ether;
    uint256 private constant STARTING_USER_BALANCE = 1000000000000 ether;

    event TransactionSubmitted(
        address indexed sender, uint256 indexed txId, address indexed targetedAddress, uint256 amount, bytes encodedData
    );
    event TransactionConfirmed(address indexed sender, uint256 transactionId);
    event TransactionExecuted(uint256 indexed transactionId, address indexed targetAddress, uint256 value);
    event TransactionRevoked(address indexed sender, uint256 indexed transactionId);
    event OwnerAdded(address indexed candidate);
    event OwnerRemoved(address indexed candidate);

    function setUp() external {
        deployer = new DeployMultiSignatureWallet();

        owners.push(user1);
        owners.push(user2);
        owners.push(user3);

        (multi_Signature, helper) = deployer.run();

        owners = helper.getOnwer();
        requestConfirmation = helper.getRequireConfirmation();

        bad = new BadReceiver();
        good = new GoodReceiver();

        vm.deal(user1, STARTING_USER_BALANCE);
        vm.deal(user2, STARTING_USER_BALANCE);
        vm.deal(user3, STARTING_USER_BALANCE);
        vm.deal(user4, STARTING_USER_BALANCE);
        vm.deal(address(multi_Signature), STARTING_USER_BALANCE);
    }

    modifier transactionSubmitted() {
        address validOwner = owners[1];

        vm.prank(validOwner);
        multi_Signature.submitTransaction(targetAddress, AMOUNT, "");
        _;
    }

    modifier confimedTrx() {
        address validOwner = owners[2];

        vm.prank(validOwner);
        multi_Signature.confirmation(txId);
        _;
    }

    //________________________
    // CONSTRUCTOR
    //________________________

    function testRevertWhenOwnerIsAddressZero() public {
        address[] memory user = new address[](1);
        user[0] = address(0);

        vm.expectRevert(Multi_Signature_Wallet__InvalidAddr.selector);
        vm.prank(msg.sender);
        new Multi_Signature_Wallet(user, 1);
    }

    function testConstructorRevertIfOwerAlreadyAnOwner() public {
        address john = makeAddr("john");
        address bib = makeAddr("bib");

        address[] memory users = new address[](4);
        users[0] = john;
        users[1] = john;
        users[2] = bib;

        vm.prank(msg.sender);
        vm.expectRevert(Multi_Signature_Wallet__DuplicateNotAllowed.selector);
        new Multi_Signature_Wallet(users, 1);
    }

    function testConstructorRevertWhenConfirmationIsMoreThanOwner() public {
        address mike = makeAddr("mike");

        address[] memory owner = new address[](1);
        owner[0] = mike;

        vm.prank(msg.sender);
        vm.expectRevert(Multi_Signature_Wallet__LimitExceeded.selector);
        new Multi_Signature_Wallet(owner, 4);
    }

    function testRevertWhenRequestConfirmationIsZero() public {
        vm.prank(msg.sender);
        vm.expectRevert(Multi_Signature_Wallet__CantBeZero.selector);
        new Multi_Signature_Wallet(owners, 0);
    }

    //________________________
    // SUBMIT TRANSACTION
    //________________________

    function testRevertWhenTargetedAddrIsZero() public {
        address validOwner = owners[1];

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet__InvalidAddr.selector);
        multi_Signature.submitTransaction(address(0), 1 ether, "");
    }

    function testRevertWhenNonOwnerCallSubmitTransaction() public {
        vm.prank(msg.sender);
        vm.expectRevert(Multi_SignatureWallet__UnAutorised.selector);
        multi_Signature.submitTransaction(targetAddress, AMOUNT, "");
    }

    function testSubmitTransactionEmitEvents() public {
        uint256 transactionId;
        address validOwner = owners[1];

        vm.expectEmit(true, true, true, false);
        emit TransactionSubmitted(validOwner, transactionId, targetAddress, AMOUNT, "");

        vm.prank(validOwner);
        multi_Signature.submitTransaction(targetAddress, AMOUNT, "");
    }

    function testSubmitTransctionPassAndUpdateState() public {
        address validOwner = owners[2];

        vm.prank(validOwner);
        multi_Signature.submitTransaction(targetAddress, AMOUNT, "");

        assertEq(multi_Signature.getAmount(txId), AMOUNT);
        assertEq(multi_Signature.getConfirmationsCount(txId), 0);
        assert(multi_Signature.getExcutionFlag(txId) == false);
    }

    function testSubmitTransactionIncreaseTxId() public transactionSubmitted {
        uint256 transactionId = multi_Signature.getTransactionCount();

        address validOwner = owners[1];

        vm.prank(validOwner);
        multi_Signature.submitTransaction(targetAddress, AMOUNT, "");

        assertEq(transactionId, 1);
    }

    //________________________
    // CONFIRMTION
    //________________________

    function testConfirmationRevertWhneTargetedAddressIsZero() public {
        address validOwner = owners[1];

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet__Invalid.selector);
        multi_Signature.confirmation(0);
    }

    function testRevertWhenNonOwnerCallConfirmation() public {
        vm.prank(msg.sender);
        vm.expectRevert(Multi_SignatureWallet__UnAutorised.selector);
        multi_Signature.confirmation(txId);
    }

    function testConfirmationRevertWhenExcutionFlagIsTrue() public transactionSubmitted {
        address validOwner = owners[1];
        address validOwner1 = owners[0];
        address validOwner2 = owners[2];

        vm.prank(validOwner1);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner2);
        multi_Signature.confirmation(txId);

        vm.startPrank(validOwner);
        multi_Signature.confirmation(txId);

        multi_Signature.excuteTransaction(txId);
        vm.stopPrank();

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet_TransactionIsExcuted.selector);
        multi_Signature.confirmation(txId);
    }

    function testConfirmationRevertWhenOwnerAlreadyConfirm() public transactionSubmitted {
        address validOwner = owners[1];

        vm.startPrank(validOwner);
        multi_Signature.confirmation(txId);

        vm.expectRevert(Multi_Signature_Wallet_AlreadyConfirmed.selector);
        multi_Signature.confirmation(txId);
        vm.stopPrank();
    }

    function testConfirmationEmitEventsAndUpdateState() public transactionSubmitted {
        address validOwner = owners[1];
        address validOwner1 = owners[0];
        address validOwner2 = owners[2];

        vm.prank(validOwner);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner1);
        multi_Signature.confirmation(txId);

        vm.expectEmit(true, false, false, false);
        emit TransactionConfirmed(validOwner2, txId);

        vm.prank(validOwner2);
        multi_Signature.confirmation(txId);

        assert(multi_Signature.getUserConfirmation(validOwner1, txId) == true);
        assertEq(multi_Signature.getTransactionCount(), 1);
    }

    //________________________
    // EXCUTE TRANSACTION
    //________________________

    function testExcutionRevertWhenTargetedAddrIsAddressZero() public {
        address validOwner = owners[0];

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet__InvalidAddr.selector);
        multi_Signature.excuteTransaction(txId);
    }

    function testRevertWhenNonOwnerCallExcuteTransaction() public {
        vm.prank(msg.sender);
        vm.expectRevert(Multi_SignatureWallet__UnAutorised.selector);
        multi_Signature.excuteTransaction(txId);
    }

    function testExcutionRevertWhenAlreadyExcuted() public transactionSubmitted confimedTrx {
        address validOwner1 = owners[1];
        address validOwner2 = owners[0];

        vm.prank(validOwner1);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner2);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner2);
        multi_Signature.excuteTransaction(txId);

        vm.prank(validOwner1);
        vm.expectRevert(Multi_Signature_Wallet_ExcutionFailed.selector);
        multi_Signature.excuteTransaction(txId);
    }

    function testRevertWhenConfirmationIsLessThanRequiredConfirmation() public transactionSubmitted confimedTrx {
        address validOwner = owners[1];

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet_ExcutionFailed.selector);
        multi_Signature.excuteTransaction(txId);
    }

    function testExcuteTransactionRevertWhenSeningETH() public {
        address validOwner1 = owners[1];
        address validOwner2 = owners[0];
        address validOwner = owners[2];

        // vm.assume(amount > 0.05 ether && amount < 0.5 ether);

        vm.prank(validOwner);
        multi_Signature.submitTransaction(address(bad), AMOUNT, "");

        vm.prank(validOwner);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner1);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner2);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet__TransactionExcutionFailed.selector);
        multi_Signature.excuteTransaction(txId);
    }

    function testExcutionPassedUpdateStatesAndEmitEvents() public {
        address validOwner1 = owners[1];
        address validOwner2 = owners[0];
        address validOwner = owners[2];

        // vm.assume(amount > 0.05 ether && amount < 0.5 ether);

        vm.prank(validOwner);
        multi_Signature.submitTransaction(address(good), AMOUNT, "");

        vm.prank(validOwner);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner1);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner2);
        multi_Signature.confirmation(txId);

        vm.expectEmit(true, true, false, false);
        emit TransactionExecuted(txId, address(good), AMOUNT);

        vm.prank(validOwner);
        multi_Signature.excuteTransaction(txId);
    }

    //________________________
    // REVOKE CONFIRMATION
    //________________________

    function testRevokeRevertWhenTargetAddressIsZero() public {
        address validOwner = owners[0];

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet__InvalidAddr.selector);
        multi_Signature.revokeConfirmation(txId);
    }

    function testRevertWhenNonOwnerCallRevokeConfirmation() public {
        vm.prank(msg.sender);
        vm.expectRevert(Multi_SignatureWallet__UnAutorised.selector);
        multi_Signature.revokeConfirmation(txId);
    }

    function testRevokeRevertIfExcutionFlagIsTrue() public transactionSubmitted {
        address validOwner1 = owners[1];
        address validOwner2 = owners[0];
        address validOwner = owners[2];

        vm.prank(validOwner1);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner2);
        multi_Signature.confirmation(txId);

        vm.prank(validOwner2);
        multi_Signature.excuteTransaction(txId);

        vm.prank(validOwner1);
        vm.expectRevert(Multi_Signature_Wallet_TransactionIsExcuted.selector);
        multi_Signature.revokeConfirmation(txId);
    }

    function testRevokeRevertWhenOwerHsNotConfirmedTransaction() public transactionSubmitted {
        address validOwner = owners[0];

        vm.prank(validOwner);
        vm.expectRevert(Multi_Signature_Wallet__TransactionCantBeRevoked.selector);
        multi_Signature.revokeConfirmation(txId);
    }

    function testRevokeTransactionPassedUpateStateAndEmitEvent() public transactionSubmitted {
        address validOwner = owners[0];

        vm.prank(validOwner);
        multi_Signature.confirmation(txId);

        vm.expectEmit(true, true, false, false);
        emit TransactionRevoked(validOwner, txId);

        vm.prank(validOwner);
        multi_Signature.revokeConfirmation(txId);

        assertEq(multi_Signature.getUserConfirmation(validOwner, txId), false);
        assertEq(multi_Signature.getConfirmationsCount(txId), 0);
    }

    //________________________
    // ADD OR REMOVE OWNER
    //________________________

    function testRevertWhenNotContractCallAddOwner() public {
        address validOwner = owners[0];

        vm.prank(validOwner);
        vm.expectRevert(Multi_SignatureWallet__UnAutorised.selector);
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.ADD_OWNER, validOwner);
    }

    function testRevertWhenNotContractTryingToRemoveOwner() public {
        address validOwner = owners[0];

        vm.prank(validOwner);
        vm.expectRevert(Multi_SignatureWallet__UnAutorised.selector);
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.REMOVE_OWNER, validOwner);
    }

    function testRevertWhenCandidateAddrToBeAddedIsZero() public {
        vm.prank(address(multi_Signature));
        vm.expectRevert(Multi_Signature_Wallet__InvalidAddr.selector);
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.ADD_OWNER, address(0));
    }

    function testRevertWhenAddingAnExistingOwner() public {
        address validOwner = owners[0];

        vm.prank(address(multi_Signature));
        vm.expectRevert(Multi_Signature_Wallet__AlreadyAnOwner.selector);
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.ADD_OWNER, validOwner);
    }

    function testRevertWhenRemovingANoNOwner() public {
        vm.prank(address(multi_Signature));
        vm.expectRevert(Multi_Signature_Wallet__NonOwnerCantBeRemoved.selector);
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.REMOVE_OWNER, user4);
    }

    function testRevertWhenOwnersIsLessThanRequiredConfirmation() public {
        address validOwner = owners[2];

        vm.prank(address(multi_Signature));
        vm.expectRevert(Multi_Signature_Wallet__RemovalFailed.selector);
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.REMOVE_OWNER, validOwner);
    }

    function testAddOwnerAddOwnerEmitEventAndUpdateState() public {
        vm.expectEmit(true, false, false, false);
        emit OwnerAdded(user4);

        vm.prank(address(multi_Signature));
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.ADD_OWNER, user4);

        assert(multi_Signature.getOwners(user4) == true);
        assertEq(multi_Signature.getListOwners().length, 4);
    }

    function testRemoveOwnerPassUpdateStateAndEmitEvents() public {
        address validOwner = owners[2];

        vm.prank(address(multi_Signature));
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.ADD_OWNER, user4);

        vm.expectEmit(true, false, false, false);
        emit OwnerRemoved(validOwner);

        vm.prank(address(multi_Signature));
        multi_Signature.addOrRemoveOwner(Multi_Signature_Wallet.Action.REMOVE_OWNER, validOwner);

        assert(multi_Signature.getOwners(validOwner) == false);
        assert(multi_Signature.getListOwners().length == 3);
    }
}
