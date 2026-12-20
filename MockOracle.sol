// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IOracleSink} from "./Updater.sol";

contract MockOracle is IOracleSink {
    mapping(uint256 => Header) public headers;

    function insert(uint256 epoch, Header memory header) external {
        headers[epoch] = header;
    }
}
