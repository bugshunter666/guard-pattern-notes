# A chained authorization check that passes when it should fail

A short note on a bug pattern that shows up in oracle updaters and cross-chain message receivers: a guard that is
supposed to require several conditions at once is written with `&&`, so it only rejects when *every* condition is
wrong. One correct-looking field is then enough to walk through the door.

This pattern is common in code that receives messages from a bridge and validates the origin. If you maintain a
contract that checks `(chainId, sender)` pairs, read the guard twice.

## The shape

```solidity
function receiveMessage(uint256 chainId, address sender, bytes memory data) external onlyBridge {
    if (chainId != EXPECTED_CHAIN && sender != EXPECTED_SENDER && sender != address(this)) revert WrongSender();
    _apply(data);
}
```

Read the guard out loud: it reverts only if the chain is wrong **and** the sender is not the expected one **and** the
sender is not the contract itself. To get through, a message needs just one of those three to be acceptable. A message
that claims to come from the expected chain passes no matter who sent it.

The intended check is the OR of the failures:

```solidity
if (chainId != EXPECTED_CHAIN || (sender != EXPECTED_SENDER && sender != address(this))) revert WrongSender();
```

With bridges that anyone can send through, "claims to come from chain X" is not a trust signal by itself. The sender
is the part that carries trust, and the `&&` version drops it.

## Proof of execution

`PoC.t.sol` runs a minimal updater written for this note. It deploys a mock oracle, then delivers a message that
claims chain id 1 from an arbitrary address:

    [PASS] test_forgedHeaderFromAnyoneClaimingTheSourceChain
      stored block number 99999999
    [PASS] test_sameMessageFromAnotherChainReverts

The first message is accepted and its payload is written into the oracle. The second, identical apart from the chain
id, is rejected. That difference is the bug: the sender check never runs when the chain id matches.

Run it with:

    forge test -vv

## How to check your own contracts

1. Find every guard with two or more `!=` or `!` conditions joined by `&&`. Ask whether the intent was "all must
   hold" (which needs `||` across the negations) or "any may hold".
2. For message receivers, list who can deliver a message and what each field proves. A chain id that the sender
   supplies proves nothing about the sender.
3. Write the negative test: same payload, wrong sender, expected chain id. It should revert. If it does not, the guard
   is inverted.
4. Do the same for the mirrored case: right sender, wrong chain id.

## Why it is worth writing down

The failure is silent. The contract compiles, the happy path works, the tests that only check the happy path pass, and
the guard looks like a guard. It only shows up when someone sends a message the protocol never expected, and by then
the payload has already been written to storage that other contracts trust.

A defect of this shape has already been used in production against a cross-chain oracle, where forged block data fed
storage proofs that released campaign rewards. The code fix is one character; the operational fix that followed was to
revoke the updater's authorization, which leaves the defect in the source for the next deployment.

## Files

- `Updater.sol` - a minimal receiver with the defective guard
- `MockOracle.sol` - the storage sink
- `PoC.t.sol` - the two tests above
