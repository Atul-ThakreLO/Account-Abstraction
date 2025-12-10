// SPDX-License-Identifier: MIT

pragma solidity ^0.8.19;

import {Test, console} from "forge-std/Test.sol";
import {MinimalAccount, IEntryPoint, MessageHashUtils, ECDSA} from "src/Ethereum/MinimalAccount.sol";
import {DeployMinimalAccount} from "script/DeployMinimalAccount.s.sol";
import {HelperConfig, EntryPoint} from "script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin-contracts/mocks/token/ERC20Mock.sol";
import {SendPackedUserOps, PackedUserOperation} from "script/SendPackedUserOps.s.sol";

contract MinmalAccountTest is Test {
    using MessageHashUtils for bytes32;

    MinimalAccount minimalAccount;
    HelperConfig helperConfig;
    ERC20Mock usdc;
    SendPackedUserOps sendPackedUserOp;
    uint256 constant AMOUNT = 1e18;
    address randomUser = makeAddr("randomUser");

    function setUp() public {
        DeployMinimalAccount deployer = new DeployMinimalAccount();
        (helperConfig, minimalAccount) = deployer.deployMinimalAccount();
        usdc = new ERC20Mock();
        sendPackedUserOp = new SendPackedUserOps();
    }

    /**
     * @notice So here we are just tetsing that is owner can call the execute and then usdc to mint token.
     *         If this works perfectly then we can say that EntryPoint can call execute and mint token.
     *
     *         Becasue we know how AA works:
     *         ||                           Off Chain                                      ||                      On Chain                                        ||
     *         Signing Transaction -----> Bundeling Them -----> Sending to MemePool ------> EntrPoint --------> OurContract(MinimalAccount) ---------> function Calls
     *                                                                                         |
     *                                                                                         |
     *                                                              Signature Aggrigator (Optional) || PayMaster (Optional)
     *         What we are testing:
     *         Owner --------> Can Call Execute ---------> Call USDC -------> Mint USDC
     */
    function testOwnerCanExecuteCommands() public {
        // Arrange
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(ERC20Mock.mint.selector, address(minimalAccount), AMOUNT);
        // OR
        // bytes memory functionData = abi.encodeWithSignature("mint(address, uint256)", address(minimalAccount), AMOUNT);

        // Act
        vm.prank(minimalAccount.owner());
        minimalAccount.execute(address(usdc), value, functionData);

        // Assert
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT);
    }

    function testNonOwnerCanNotExecuteCommands() public {
        // Arrange
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(ERC20Mock.mint.selector, address(minimalAccount), AMOUNT);
        // OR
        // bytes memory functionData = abi.encodeWithSignature("mint(address, uint256)", address(minimalAccount), AMOUNT);

        // Act
        vm.prank(randomUser);
        vm.expectRevert(MinimalAccount.MinimalAccount__CallNotFromEntryPointOrOwner.selector);
        minimalAccount.execute(address(usdc), value, functionData);
    }

    function testRecoveredSignerIsOwner() public {
        // Arrange
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(ERC20Mock.mint.selector, address(minimalAccount), AMOUNT);

        bytes memory executeFunctionData =
            abi.encodeWithSelector(MinimalAccount.execute.selector, dest, value, functionData);

        PackedUserOperation memory packedUserOp =
            sendPackedUserOp.generateSignedUserOperations(executeFunctionData, helperConfig.getConfig(), address(minimalAccount));

        bytes32 packedUserOpHash = IEntryPoint(helperConfig.getConfig().entryPoint).getUserOpHash(packedUserOp);

        bytes32 digest = packedUserOpHash.toEthSignedMessageHash();

        // Act
        address actualSigner = ECDSA.recover(digest, packedUserOp.signature);

        // Assert
        assertEq(actualSigner, minimalAccount.owner());
    }

    function testValidateUserOp() public {
        // Arrange
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(ERC20Mock.mint.selector, address(minimalAccount), AMOUNT);

        bytes memory executeFunctionData =
            abi.encodeWithSelector(MinimalAccount.execute.selector, dest, value, functionData);

        PackedUserOperation memory packedUserOp =
            sendPackedUserOp.generateSignedUserOperations(executeFunctionData, helperConfig.getConfig(), address(minimalAccount));

        bytes32 packedUserOpHash = IEntryPoint(helperConfig.getConfig().entryPoint).getUserOpHash(packedUserOp);

        bytes32 digest = packedUserOpHash.toEthSignedMessageHash();

        // Act
        uint256 MISSING_ACCOUNT_FUNDS = 1e18;
        vm.deal(address(minimalAccount), 10e18);
        vm.prank(helperConfig.getConfig().entryPoint);
        uint256 validationStatus = minimalAccount.validateUserOp(packedUserOp, packedUserOpHash, MISSING_ACCOUNT_FUNDS);

        // Assert
        assertEq(validationStatus, 0);
    }


    /**
     * @notice This function test the actual flow, from signing transaction to minting token for our account.
     * @dev Flow --> Signing Transaction (PackedUserOps) ---> MemePool(Here @param randomUser as memePool) ---\n
     * --> EntryPoint --> MinimalAccount(Our Contract) --> Token Mint.
     */
    function testEntryPointCanExecuteCommand() public {
        // Arrange
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(ERC20Mock.mint.selector, address(minimalAccount), AMOUNT);

        bytes memory executeFunctionData =
            abi.encodeWithSelector(MinimalAccount.execute.selector, dest, value, functionData);

        PackedUserOperation memory packedUserOp =
            sendPackedUserOp.generateSignedUserOperations(executeFunctionData, helperConfig.getConfig(), address(minimalAccount));
        
        PackedUserOperation[] memory ops = new PackedUserOperation[](1);
        ops[0] = packedUserOp;
        address entryPoint = helperConfig.getConfig().entryPoint;
        vm.deal(address(minimalAccount), AMOUNT);

        // Act
        vm.prank(randomUser, randomUser);
        IEntryPoint(entryPoint).handleOps(ops, payable(randomUser));

        // Assert
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT);
    }

    function testTimePass() public {
        bytes32 b32 = bytes32("hello");
        console.logBytes(abi.encodePacked(b32));
        string memory str = string(abi.encodePacked(b32));
        console.log(str);
    }
}
