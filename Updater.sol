// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IOracleSink {
    struct Header { uint256 number; bytes32 hash; uint256 timestamp; }
    function insert(uint256 epoch, Header memory header) external;
}

/// @notice Minimal stand-in for a cross-chain oracle updater, written to show one guard pattern.
contract Updater {
    address public immutable BRIDGE;
    address public immutable EXPECTED_SENDER;
    uint256 public immutable EXPECTED_CHAIN;
    IOracleSink public immutable ORACLE;

    error NotBridge();
    error WrongSender();

    constructor(address bridge, address expectedSender, uint256 expectedChain, IOracleSink oracle) {
        BRIDGE = bridge;
        EXPECTED_SENDER = expectedSender;
        EXPECTED_CHAIN = expectedChain;
        ORACLE = oracle;
    }

    modifier onlyBridge() {
        if (msg.sender != BRIDGE) revert NotBridge();
        _;
    }

    /// @dev The guard below is the pattern under discussion: it reverts only when all three
    /// conditions fail at once, so any message claiming the expected chain id is accepted.
    function receiveMessage(uint256 chainId, address sender, bytes memory data) external onlyBridge {
        if (chainId != EXPECTED_CHAIN && sender != EXPECTED_SENDER && sender != address(this)) {
            revert WrongSender();
        }

        (uint256 number, bytes32 hash, uint256 timestamp) = abi.decode(data, (uint256, bytes32, uint256));
        uint256 epoch = (timestamp / 1 weeks) * 1 weeks;
        ORACLE.insert(epoch, IOracleSink.Header({number: number, hash: hash, timestamp: timestamp}));
    }
}
