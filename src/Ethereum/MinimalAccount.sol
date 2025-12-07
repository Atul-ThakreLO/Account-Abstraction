// SPDX-License-Identifier: MIT

/**
 * @title Account Abstraction
 * @author Atul Thakre(Logers)
 */

pragma solidity ^0.8.19;

import {IAccount} from "lib/account-abstraction/contracts/interfaces/IAccount.sol";
import {PackedUserOperation} from "lib/account-abstraction/contracts/interfaces/PackedUserOperation.sol";
import {Ownable} from "@openzeppelin-contracts/access/Ownable.sol";
import {MessageHashUtils} from "@openzeppelin-contracts/utils/cryptography/MessageHashUtils.sol";
import {ECDSA} from "@openzeppelin-contracts/utils/cryptography/ECDSA.sol";
import {SIG_VALIDATION_FAILED, SIG_VALIDATION_SUCCESS} from "lib/account-abstraction/contracts/core/Helpers.sol";
import {IEntryPoint} from "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";
import {console} from "forge-std/console.sol";

contract MinimalAccount is IAccount, Ownable {
    ////////////////////////////////////////////////////////////
    ////////////////////////// Errors //////////////////////////
    ////////////////////////////////////////////////////////////
    error MinimalAccount__CallNotFromEntryPoint();
    error MinimalAccount__CallNotFromEntryPointOrOwner();
    error MinimalAccount_CallFailed(bytes);

    ////////////////////////////////////////////////////////////
    ///////////////////// State Variables //////////////////////
    ////////////////////////////////////////////////////////////
    IEntryPoint private immutable i_entryPoint;

    ////////////////////////////////////////////////////////////
    ////////////////// Functions || Modifiers //////////////////
    ////////////////////////////////////////////////////////////
    modifier requireFromEntryPoint() {
        _requireFromEntryPoint();
        _;
    }

    modifier requiredFromEntryPointOrOwner() {
        _requireFromEntryPointOrOwner();
        _;
    }

    constructor(address entryPoint) Ownable(msg.sender) {
        i_entryPoint = IEntryPoint(entryPoint);
    }

    receive() external payable {}

    ////////////////////////////////////////////////////////////
    ///////////////////// Public Functions /////////////////////
    ////////////////////////////////////////////////////////////
    function validateUserOp(PackedUserOperation calldata userOp, bytes32 userOpHash, uint256 missingAccountFunds)
        external
        requireFromEntryPoint
        returns (uint256 validationData)
    {
        _validateSignature(userOp, userOpHash);
        /**
         * @dev We also need to verify the nonce, it could be sequential or random data or anything but here we are
         *         not doing it, Because the validation is doen by the EntryPoint.
         * See full info on Docs, EIP-4337 (Semi-abstracted Nonce Support)
         * But it's good practice to have nonce validation, here EntryPoint is doing it.
         */
        _payPreFund(missingAccountFunds);
    }

    function execute(address dest, uint256 value, bytes memory functionData) external requiredFromEntryPointOrOwner {
        /**
         * @notice Here how the call will look like:
         *         let's say we are calling mint function on ERC20 token- mint(account, amount).
         *         Consider USDC dsc, so usdc will be destination here and the account will be this contract as we are
         *         minting token for our wallet. (Check Test for this function)
         */
        (bool success, bytes memory result) = dest.call{value: value}(functionData);
        if (!success) {
            revert MinimalAccount_CallFailed(result);
        }
    }

    ////////////////////////////////////////////////////////////
    //////////////////// Internal Functions ////////////////////
    ////////////////////////////////////////////////////////////
    function _validateSignature(PackedUserOperation calldata userOp, bytes32 userOpHash)
        internal
        view
        returns (uint256 valiadtionData)
    {
        bytes32 ethSignedMessageHash = MessageHashUtils.toEthSignedMessageHash(userOpHash);
        (address signer,,) = ECDSA.tryRecover(ethSignedMessageHash, userOp.signature);
        if (signer != owner()) {
            return SIG_VALIDATION_FAILED;
        }
        return SIG_VALIDATION_SUCCESS;
    }

    function _payPreFund(uint256 missingAccountFunds) internal {
        if (missingAccountFunds != 0) {
            (bool success,) = payable(msg.sender).call{value: missingAccountFunds, gas: type(uint256).max}("");
            (success);
        }
    }

    function _requireFromEntryPoint() internal view {
        if (msg.sender != address(i_entryPoint)) {
            revert MinimalAccount__CallNotFromEntryPoint();
        }
    }

    function _requireFromEntryPointOrOwner() internal view {
        if (msg.sender != address(i_entryPoint) && msg.sender != owner()) {
            revert MinimalAccount__CallNotFromEntryPointOrOwner();
        }
    }
}
