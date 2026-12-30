// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title EIP191Verifier
/// @notice EIP-191 "personal sign" style signed messages ko on-chain verify karta hai.
/// @dev Flow: message -> keccak256 hash -> "\x19Ethereum Signed Message:\n32" prefix
///      ke saath dobara hash -> wallet usi hash ko sign karta hai -> ecrecover se
///      signer ka address wapas nikalta hai. Prefix is liye hai taake signed message
///      kabhi ek valid Ethereum transaction na ban sake.
contract EIP191Verifier {
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/
    error EIP191Verifier__InvalidSignatureLength();
    error EIP191Verifier__InvalidSigner();

    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/
    event MessageVerified(address indexed signer, bytes32 indexed messageHash);

    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/
    /// @notice Har signer ka aakhri verified message hash (demo record ke liye).
    mapping(address signer => bytes32 messageHash) public lastVerifiedMessageHash;

    /*//////////////////////////////////////////////////////////////
                            HASHING FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Plain message ka keccak256 hash banata hai.
    /// @param _message Wo string jo sign karni hai, masalan "hello".
    /// @return Hash jo aage prefix ke saath sign hoga.
    function getMessageHash(string memory _message) public pure returns (bytes32) {
        return keccak256(abi.encodePacked(_message));
    }

    /// @notice EIP-191 prefix lagata hai: "\x19Ethereum Signed Message:\n" + length.
    /// @dev Yahan data 32 bytes ka hash hai, is liye length "32" hai. Wallet
    ///      (MetaMask personal_sign) bilkul yahi prefix khud lagata hai.
    /// @param _messageHash getMessageHash se mila hua hash.
    /// @return Wo final hash jis par asal signature banta hai.
    function getEthSignedMessageHash(bytes32 _messageHash) public pure returns (bytes32) {
        return keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", _messageHash));
    }

    /*//////////////////////////////////////////////////////////////
                           SIGNATURE FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice 65-byte signature ko r, s, v mein torta hai.
    /// @dev Signature layout: r = bytes 0..31, s = bytes 32..63, v = byte 64.
    /// @param _signature Wallet se mili hui signature.
    /// @return r Signature ka pehla hissa.
    /// @return s Signature ka dusra hissa.
    /// @return v Recovery id (27 ya 28).
    function splitSignature(bytes memory _signature) public pure returns (bytes32 r, bytes32 s, uint8 v) {
        if (_signature.length != 65) {
            revert EIP191Verifier__InvalidSignatureLength();
        }
        assembly {
            // bytes memory mein pehle 32 bytes length hoti hai, data us ke baad.
            r := mload(add(_signature, 32))
            s := mload(add(_signature, 64))
            v := byte(0, mload(add(_signature, 96)))
        }
    }

    /// @notice Signature se signer ka address recover karta hai.
    /// @param _ethSignedMessageHash Prefix wala hash (getEthSignedMessageHash ka result).
    /// @param _signature 65-byte signature.
    /// @return Signer ka address, ya galat signature par address(0).
    function recoverSigner(bytes32 _ethSignedMessageHash, bytes memory _signature) public pure returns (address) {
        (bytes32 r, bytes32 s, uint8 v) = splitSignature(_signature);
        return ecrecover(_ethSignedMessageHash, v, r, s);
    }

    /// @notice Check karta hai ke signature waqai _signer ne _message par ki thi.
    /// @param _signer Expected signer ka address.
    /// @param _message Original plain message.
    /// @param _signature Wallet signature.
    /// @return True agar recovered signer expected signer se match kare.
    function verify(address _signer, string memory _message, bytes memory _signature) public pure returns (bool) {
        bytes32 messageHash = getMessageHash(_message);
        bytes32 ethSignedMessageHash = getEthSignedMessageHash(messageHash);
        return recoverSigner(ethSignedMessageHash, _signature) == _signer;
    }

    /// @notice Verify karke result on-chain record bhi kar deta hai (event ke saath).
    /// @param _message Original plain message.
    /// @param _signature Wallet signature.
    /// @return signer Recovered signer ka address.
    function verifyAndRecord(string memory _message, bytes memory _signature) external returns (address signer) {
        bytes32 messageHash = getMessageHash(_message);
        signer = recoverSigner(getEthSignedMessageHash(messageHash), _signature);
        if (signer == address(0)) {
            revert EIP191Verifier__InvalidSigner();
        }
        lastVerifiedMessageHash[signer] = messageHash;
        emit MessageVerified(signer, messageHash);
    }
}
