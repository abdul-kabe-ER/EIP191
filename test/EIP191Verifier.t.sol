// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {EIP191Verifier} from "../src/EIP191Verifier.sol";

/// @notice Minimal Foundry cheatcode interface (forge-std use nahi kiya).
interface Vm {
    function prank(address) external;
    function startPrank(address) external;
    function stopPrank() external;
    function deal(address, uint256) external;
    function expectRevert(bytes4) external;
    function expectRevert(bytes calldata) external;
    function warp(uint256) external;
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
}

contract EIP191VerifierTest {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    EIP191Verifier internal verifier;
    uint256 internal constant SIGNER_PK = 0xA11CE;
    uint256 internal constant OTHER_PK = 0xB0B;
    address internal signer;

    function setUp() public {
        verifier = new EIP191Verifier();
        signer = vm.addr(SIGNER_PK);
    }

    /*//////////////////////////////////////////////////////////////
                                HELPERS
    //////////////////////////////////////////////////////////////*/
    function _signMessage(uint256 pk, string memory message) internal returns (bytes memory) {
        bytes32 ethHash = verifier.getEthSignedMessageHash(verifier.getMessageHash(message));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, ethHash);
        return abi.encodePacked(r, s, v);
    }

    function _assertEq(address a, address b, string memory what) internal pure {
        require(a == b, what);
    }

    function _assertEq(bytes32 a, bytes32 b, string memory what) internal pure {
        require(a == b, what);
    }

    function _assertTrue(bool cond, string memory what) internal pure {
        require(cond, what);
    }

    /*//////////////////////////////////////////////////////////////
                                 TESTS
    //////////////////////////////////////////////////////////////*/
    function testGetMessageHashIsKeccakOfMessage() public view {
        _assertEq(verifier.getMessageHash("hello"), keccak256(abi.encodePacked("hello")), "hash mismatch");
        _assertTrue(verifier.getMessageHash("hello") != verifier.getMessageHash("helloo"), "hashes must differ");
    }

    function testEthSignedMessageHashUsesEip191Prefix() public view {
        bytes32 messageHash = verifier.getMessageHash("hello");
        bytes32 expected = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", messageHash));
        _assertEq(verifier.getEthSignedMessageHash(messageHash), expected, "prefix hash mismatch");
        // Prefix ke baghair wala hash sign karna alag cheez hai.
        _assertTrue(verifier.getEthSignedMessageHash(messageHash) != messageHash, "prefix must change hash");
    }

    function testRecoverSignerReturnsOriginalSigner() public {
        bytes memory signature = _signMessage(SIGNER_PK, "hello");
        bytes32 ethHash = verifier.getEthSignedMessageHash(verifier.getMessageHash("hello"));
        _assertEq(verifier.recoverSigner(ethHash, signature), signer, "recovered signer mismatch");
    }

    function testVerifyReturnsTrueForValidSignature() public {
        bytes memory signature = _signMessage(SIGNER_PK, "Saylani batch");
        _assertTrue(verifier.verify(signer, "Saylani batch", signature), "valid signature must verify");
    }

    function testVerifyReturnsFalseForTamperedMessage() public {
        bytes memory signature = _signMessage(SIGNER_PK, "pay 1 ETH");
        _assertTrue(!verifier.verify(signer, "pay 100 ETH", signature), "tampered message must not verify");
    }

    function testVerifyReturnsFalseForWrongSigner() public {
        bytes memory signature = _signMessage(OTHER_PK, "hello");
        _assertTrue(!verifier.verify(signer, "hello", signature), "wrong signer must not verify");
        _assertTrue(verifier.verify(vm.addr(OTHER_PK), "hello", signature), "actual signer must verify");
    }

    function testSplitSignatureExtractsRsv() public {
        bytes32 ethHash = verifier.getEthSignedMessageHash(verifier.getMessageHash("split me"));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_PK, ethHash);
        (bytes32 r2, bytes32 s2, uint8 v2) = verifier.splitSignature(abi.encodePacked(r, s, v));
        _assertEq(r2, r, "r mismatch");
        _assertEq(s2, s, "s mismatch");
        require(v2 == v, "v mismatch");
        require(v == 27 || v == 28, "v must be 27 or 28");
    }

    function testSplitSignatureRevertsOnWrongLength() public {
        vm.expectRevert(EIP191Verifier.EIP191Verifier__InvalidSignatureLength.selector);
        verifier.splitSignature(hex"1234");
    }

    function testVerifyAndRecordStoresHash() public {
        bytes memory signature = _signMessage(SIGNER_PK, "record me");
        address recovered = verifier.verifyAndRecord("record me", signature);
        _assertEq(recovered, signer, "returned signer mismatch");
        _assertEq(
            verifier.lastVerifiedMessageHash(signer), verifier.getMessageHash("record me"), "stored hash mismatch"
        );
    }
}
