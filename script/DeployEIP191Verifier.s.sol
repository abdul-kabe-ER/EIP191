// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {EIP191Verifier} from "../src/EIP191Verifier.sol";

/// @notice Minimal Foundry cheatcode interface (forge-std use nahi kiya).
interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
}

/// @notice Deploy: forge script script/DeployEIP191Verifier.s.sol --rpc-url <RPC> --broadcast
contract DeployEIP191Verifier {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external returns (EIP191Verifier verifier) {
        vm.startBroadcast();
        verifier = new EIP191Verifier();
        vm.stopBroadcast();
    }
}
