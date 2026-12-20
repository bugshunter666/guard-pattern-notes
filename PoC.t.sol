// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test, console2} from "forge-std/Test.sol";
import {Updater, IOracleSink} from "./Updater.sol";
import {MockOracle} from "./MockOracle.sol";

contract PoC is Test {
    Updater updater;
    MockOracle oracle;

    address constant BRIDGE = address(0xB21D9E);
    address constant EXPECTED_SENDER = address(0x51E1DE);
    address constant STRANGER = address(0xBAD);
    uint256 constant EXPECTED_CHAIN = 1;

    function setUp() public {
        oracle = new MockOracle();
        updater = new Updater(BRIDGE, EXPECTED_SENDER, EXPECTED_CHAIN, IOracleSink(address(oracle)));
    }

    /// A message claiming the expected chain id is accepted from an address the contract never trusted.
    function test_forgedHeaderFromAnyoneClaimingTheSourceChain() public {
        uint256 forgedNumber = 99_999_999;
        bytes32 forgedHash = keccak256("forged");
        uint256 timestamp = 1_800_000_000;
        bytes memory payload = abi.encode(forgedNumber, forgedHash, timestamp);

        vm.prank(BRIDGE);
        updater.receiveMessage(EXPECTED_CHAIN, STRANGER, payload);

        uint256 epoch = (timestamp / 1 weeks) * 1 weeks;
        (uint256 number, bytes32 hash,) = oracle.headers(epoch);
        console2.log("stored block number", number);
        assertEq(number, forgedNumber, "forged number accepted");
        assertEq(hash, forgedHash, "forged hash accepted");
    }

    /// The same message from another chain is rejected, which shows the guard is doing something.
    function test_sameMessageFromAnotherChainReverts() public {
        bytes memory payload = abi.encode(uint256(99_999_999), keccak256("forged"), uint256(1_800_000_000));
        vm.prank(BRIDGE);
        vm.expectRevert(Updater.WrongSender.selector);
        updater.receiveMessage(42161, STRANGER, payload);
    }
}
