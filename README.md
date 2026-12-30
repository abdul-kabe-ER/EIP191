# 11 — EIP-191 Signed Message

## What is the topic?
EIP-191 is the standard for "personal sign" in Ethereum. When a wallet (for
example, MetaMask) signs a plain message, it does not sign the message
directly; instead, it first adds a special prefix to it:

```
"\x19Ethereum Signed Message:\n" + message length
```

This prefix exists so that a signed message can never become a valid Ethereum
transaction — in other words, nobody can get you to sign "hello" and then turn
it into a transaction. A smart contract can then use `ecrecover` to recover the
signer's address from the signature and check who actually signed it, without
seeing the private key.

## How does the contract work?
`src/EIP191Verifier.sol` contains the following functions:

- `getMessageHash(string)` — creates the `keccak256` hash of the message.
- `getEthSignedMessageHash(bytes32)` — adds the
  `"\x19Ethereum Signed Message:\n32"` prefix to the hash and hashes it again
  (32 because the data is a 32-byte hash). The wallet signs exactly this.
- `splitSignature(bytes)` — splits a 65-byte signature into `r`, `s`, and `v`
  (using assembly). On an incorrect length, it reverts with the custom error
  `EIP191Verifier__InvalidSignatureLength`.
- `recoverSigner(bytes32, bytes)` — recovers the signer's address using
  `ecrecover`.
- `verify(address, string, bytes)` — the full flow: hash → prefixed hash →
  recover → compare with the expected signer. It returns `true`/`false`.
- `verifyAndRecord(string, bytes)` — verifies the signature, stores the
  signer's latest message hash on-chain, and emits the `MessageVerified`
  event.

## How to run the tests?
```bash
cd 11-eip191
forge test        # all tests
forge test -vv    # with full detail
```
In the tests, the signature is created with `vm.sign(privateKey, hash)` and the
signer's address with `vm.addr(privateKey)` — exactly the way a wallet does it.
No external library (OpenZeppelin / forge-std) is used; the cheatcode interface
is defined directly in the test file.

Deploy script: `script/DeployEIP191Verifier.s.sol`
```bash
forge script script/DeployEIP191Verifier.s.sol --rpc-url <RPC_URL> --broadcast
```

## Viva / testing questions and answers

**1. Why is the EIP-191 prefix added?**
So that the signed data cannot become a valid transaction. The `\x19` byte
never appears in transaction encoding, so a signed message and a transaction
always remain separate.

**2. What is "32" in the prefix?**
It is the length, in bytes, of the data being signed. Here, a 32-byte hash is
being signed, so the prefix is `"\x19Ethereum Signed Message:\n32"`. If a raw
string were signed, the length of that string would appear instead.

**3. What does `ecrecover` do, and what does it return for an invalid
signature?**
It recovers the signer's address from the hash and `v, r, s`. For an incorrect
or invalid signature, it does not revert; it returns `address(0)` — which is
why checking for `address(0)` is essential.

**4. Why is a signature 65 bytes long?**
`r` (32 bytes) + `s` (32 bytes) + `v` (1 byte, the recovery id, 27 or 28) =
65 bytes.

**5. Why does verification fail if the message is changed?**
Changing the message changes the hash, and the signature was made over the old
hash. `ecrecover` with the new hash will return some other (random) address
that will not match the expected signer. The test
`testVerifyReturnsFalseForTamperedMessage` checks exactly this.
