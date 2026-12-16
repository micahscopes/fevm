# Ethereum state and blockchain tests

`fevm_tools conformance` ([`native/tools`](../tools/src/conformance.fe)) runs
the Osaka and Amsterdam cases of an
[execution-specs](https://github.com/ethereum/execution-specs) test fixture
release through FeVM's `Evm::transact`, each by its fork's rules. Each case starts a fresh native
`fevm_conformance` process, which reads one binary-encoded case from stdin and
prints the transaction outcome, the logs hash and the complete post-state. Run
it from the repository's root:

```sh
gh release download tests@v21.0.2 -R ethereum/execution-specs -p fixtures.tar.gz
tar -xzf fixtures.tar.gz fixtures/state_tests
native/out/toolchain/bin/fe build . --ingot fevm_tools --backend native -O 2 \
  --emit executable --out-dir native/out/tools
native/out/tools/fevm_tools conformance --fe native/out/toolchain/bin/fe \
  --fixtures fixtures/state_tests --out native/out/conformance-run
```

`--fe` builds the driver; `--executable` reuses an already built one instead.
`--fork` limits the run to the forks or networks named after it (`Osaka`,
`Amsterdam`, a built [Bogota rule set](../../README.md#bogota-proposals),
and for blockchain tests the networks below, such as `BPO1` or
`OsakaToBPO1AtTime15k`).
`--select` limits the run to fixture paths containing any of the substrings
that follow it, `--level` picks the driver's optimization level (default O2),
`--jobs` sets the number of parallel cases (default: two fewer than the host's
processors) and `--timeout` the per-case limit in seconds (default 120). Each
output directory must be new. The runner reads one fixture file at a time, and
`results.json`'s `seconds` covers reading the fixtures as well as running the
cases.

Given `RUNS [TRANSACT]` arguments, the driver repeats the case RUNS times
before the reported run, skipping the transaction when TRANSACT is 0; the
[benchmark runner](../bench/README.md) times the difference.

`--lazy` builds and runs [`fevm_lazy`](lazy/src/lib.fe) instead, which shares
`fevm_conformance`'s case reading and output and runs each state test's
transaction a second time, over a world that starts empty and reads the
pre-state from a `WorldSource` as the transaction needs it. It adds `lazy`,
each way that run disagrees with the complete one: its receipt; an account
or slot the lazy world holds but did not load, or that differs from the
complete post-state (code too, where read, and storage the complete account
has); or an account or slot the complete run changed that the lazy world
did not load, unless the slot's account was loaded and is gone. A case with
any of them, or without `lazy`, fails, and a load the lazy world missed
fails fevm's assertions and crashes the driver. `fevm_conformance` itself
instantiates only the complete world, so the benchmark runner times it
unchanged. Blockchain tests run as without `--lazy`; `--stateless` and
`--paths`, below, run them statelessly or over a store of trie nodes too.

A case passes when the transaction's validity matches `expectException`, the
receipt's logs hash matches, the gas used and success match the fixture's
receipt where it has one (`tests@v21.0.2` on), and every account's balance,
nonce, code and non-zero storage equals the fixture's post-state. Outcomes are:

- `passed`
- `failed`: a validity, logs or state mismatch, listed in `cases.jsonl`
- `host_error`: FeVM stopped with a host status (allocation failure, balance
  overflow) instead of an EVM outcome
- `crash` and `timeout`

The runner encodes the environment, pre-state and the transaction selected by
the case's data/gas/value indexes; it derives the blob base fee from
`currentExcessBlobGas` with the fixture's blob schedule for the fork (BPO2's
update fraction when a fixture has none), the slot number from `slotNumber`, and the transaction type from its fields. As in other
state-test clients, `BLOCKHASH(n)` for the previous 256 blocks is the Keccak-256
hash of `n`'s decimal digits. The driver checks the post-state directly instead
of recomputing the state root.

For frame transactions and cases without a `secretKey`, the driver decodes
the fixture's signed `txbytes`. A decoder rejection must match a listed
exception and preserve the expected state and logs. The driver reports
allocation failures separately. `results.json` counts outcomes by fork or
network (`by_network`) and by fixture group.

The driver prints one JSON object: `invalid` (null, or the validity code's
name), `status` (the status name), `host_failure`, `gas_used`, `logs_hash`
and the post-state accounts. Names come from `ingots/evm/src/status.fe`.

## Blockchain tests

Given a release's `blockchain_tests`, the same command imports each test's
blocks through `fevm_chain`'s `Chain`, one driver process per test:

```sh
tar -xzf fixtures.tar.gz fixtures/blockchain_tests
native/out/tools/fevm_tools conformance --fe native/out/toolchain/bin/fe \
  --fixtures fixtures/blockchain_tests --out native/out/blocks-run
```

A test runs if fevm implements every fork of its `network`: a fork from
genesis, or for `XToYAtTime15k`, X and then Y from timestamp 15,000. Forks
whose names begin with `Amsterdam` have Amsterdam's rules and the others
(`Osaka`, `BPO1`, `BPO2`) Osaka's; a BPO fork after Amsterdam is Amsterdam's
(`AmsterdamToBPOIncreaseAtTime15k` is `Amsterdam`, then
`AmsterdamBPOIncrease`). The BPO forks take their blob schedule from the
fixture's `config.blobSchedule`. Networks with Prague or an earlier fork are
not run.

The driver gets only what a client would: the chain ID, the fork schedule,
the pre-state, the genesis block and each block's `rlp`. It checks that the
pre-state's root is the genesis header's, then imports each block with
`Chain::import`, which decodes it, validates its header against the head,
runs it and compares its roots and values with the header. A test passes
when each block's validity is the fixture's, the reason fevm gives for each
invalid block is one its `expectException` names, the head's hash after the
last block is `lastblockhash`, and the state then equals `postState`.

`native/tools/src/blocks.fe` maps each reason to the execution-spec-tests
exceptions it stands for. Where fevm draws fewer distinctions, a reason
stands for several: its intrinsic gas includes the calldata floor
(`INTRINSIC_GAS_TOO_LOW`, `INTRINSIC_GAS_BELOW_FLOOR_GAS_COST`), one code
covers a nonce above and below the sender's and a blob or set-code creation,
and a block access list is no part of the block, so a wrong, misordered or
repeated one shows only as a wrong hash (`INVALID_BAL_HASH`,
`INVALID_BLOCK_ACCESS_LIST`, `INCORRECT_BLOCK_FORMAT`).

All 44,842 tests of `tests@v21.0.2` pass, every block judged:

| network | tests |
|---|---|
| `Osaka` | 17,441 |
| `Amsterdam` | 26,349 |
| `BPO1`, `BPO2`, `AmsterdamBPOIncrease`, `AmsterdamBPODecrease` | 190 each |
| `OsakaToBPO1AtTime15k`, `BPO1ToBPO2AtTime15k` | 25, 24 |
| `BPO2ToAmsterdamAtTime15k` | 193 |
| `AmsterdamToBPOIncreaseAtTime15k`, `AmsterdamToBPODecreaseAtTime15k` | 26, 24 |

The driver prints `blocks`, each `valid` or with the `reason` it is invalid
(and the index of the `transaction` it concerns), the `head` block's hash and
the final accounts; or `genesis` if the pre-state is not the genesis
header's. A host failure (an allocation failure, a balance overflow) is no
verdict on a block: the driver prints only `host_error`, and the test's
outcome is `host_error`.

### Stateless

`--stateless` builds and runs `fevm_lazy`, and has it validate each block of
a blockchain test statelessly beside the import, with the complete `Chain`
as the oracle. It implies `--lazy`, so state tests in the same run run
lazily. Before importing a block the driver takes the chain's state as a
witness: every node of its trie (`Chain::write_nodes`), every code of its
world, and the headers of the head and the 255 blocks before it, which the
driver keeps itself. After the import, `validate` runs over:

1. the whole witness, and must give the chain's verdict: `Valid` with the
   same block hash, receipts and output (gas used, blob gas used, logs
   bloom, requests and their hash, access list), or `Invalid` with the same
   reason;
2. only what the first run used, and must give the same;
3. that without one used node, without one used code, and without one used
   header, each in its own run, and must give `Verdict::Witness` lacking
   just that item. Each is the one at the position the keccak256 of the
   block's RLP gives, modulo the count used, so a run is reproducible. The
   headers used are the parent's and the ancestors' a BLOCKHASH reached; a
   run with none used, such as for a block whose header is invalid, is
   skipped and counted.

The driver adds `stateless`: the blocks validated, which must be every block
it judged, those that read an ancestor's header, the removal runs made and
skipped, each by kind (node, code, header), and each disagreement, which
fails the test, as does a missing `stateless`. `results.json` sums the
counts in `stateless_runs`. The witnesses come from fevm's own reads, so the
run cannot find a load that asks for more than other clients' witnesses
give; it finds a missed or misplaced load, a trie or chain fault, and a lack
classified as a verdict. All 44,932 tests of `tests@v21.0.3` pass: 56,165
blocks validated, of which 72 read an ancestor's header; 51,602 runs without
a node and as many without a code (4,563 of each skipped), and 56,163
without a header (2 skipped).

### Over a store of trie nodes

`--paths` builds and runs `fevm_lazy` too, and has it validate each block of
a blockchain test as a client that keeps the state trie on disk would, with
the complete `Chain` as the oracle. It excludes `--stateless`. The driver
keeps a store of trie nodes keyed by where each stands (`NodePath`: the
owner account's key for a storage trie, the depth and the path), as a
client's tables hold them. It fills the store with the genesis state's
nodes by a reading of their RLP of its own, from the root by hash, not
`StateTrie`'s. For each block, before the import, it validates the block
through `fevm_chain`'s steps (`decode_block`, `checked_env`, `run`,
`write_changes`, `root`, `mismatch`) as a client does: the block runs over
a state that reads accounts and slots through a partial `StateTrie` whose
source is the store, which checks the hash of each node it gives, and code
and block hashes from the chain's world before the block; the store is
taken back from that state (`Evm::into_parts`, `into_source`), and the
block's changes go into a new partial trie over it. A second run sets the
changes in the trie the block was read through, as `validate` does, from a
copy of the store, and its changed nodes must be the same. The verdict must be
the chain's, with the same block hash, receipts and output if valid. For a
valid block the driver applies `StateTrie::changed_nodes` to the store: the
storage tries cleared, then the deletes, then the puts. It also reads each
account the block's changes name from the trie after the root, by its hashed
key (`account_keyed`), as a client writes it with its new storage root, and
that must be the account a new complete trie of the chain's world holds;
then it takes the store back out of the trie (`into_source`). Each header
that decodes, the genesis's and each block's, must encode back to its RLP
(`Header::encode`). After every block,
valid or not, the store must equal, place by place and byte by byte, the
nodes of a new complete trie of the chain's world as the same reading gives
them, and no node read from it may have had another hash than the one
asked for.

The driver adds `paths`: the blocks validated, which must be every block it
judged, the nodes the store held at the genesis, the nodes read from it,
the puts, deletes and storage tries cleared applied, the headers encoded
again, and each problem, which fails the test, as does a missing `paths`.
`results.json` sums the counts in `paths_runs`. All 44,932 tests of
`tests@v21.0.3` pass: 56,165 blocks; 2,918,619 nodes stored at the
genesis, 1,141,289 read, 662,803 puts, 11,661 deletes and no storage trie
cleared, which no test of these forks does (a storage trie is cleared only
when settlement deletes an empty account with storage, which only a
pre-state can hold); 101,097 headers, every genesis's and block's, encoded
again.

## Blocks from another client's witness

`fevm_tools witness` validates blocks with `validate` from what another
client gives: a block directory of
[fevm-replay](https://github.com/PugarHuda/fevm-replay)'s `fetch-block` and
`fetch-proofs`, such as the two in its `fixtures/proven`:

```sh
mkdir -p native/out/replay && tar -xzf <fevm-replay>/fixtures/proven/0x19335e5.tar.gz -C native/out/replay
native/out/tools/fevm_tools witness --fe native/out/toolchain/bin/fe \
  --replay native/out/replay/0x19335e5 --out native/out/witness-run
```

or a directory of a block and its execution witness, below. `--replay`
takes one or more fevm-replay directories; `--fe` builds `fevm_lazy`, or
`--executable` reuses a built one, `--level` sets its optimization level
and `--jobs` how many blocks run at once (default: two fewer than the
host's processors). For each fevm-replay directory the runner builds a
witness case:

- the block's RLP, rebuilt from `block.json` (`eth_getBlockByNumber` with
  its transactions): the header, each transaction in its block form
  (legacy, and EIP-2930, EIP-1559, blob and EIP-7702 ones as their type
  byte and payload), no ommers and the withdrawals. The header must hash to
  the block's hash and each transaction to its own; `validate` then checks
  the transactions and withdrawals roots;
- the parent's header, rebuilt from `proofs.json`'s `parent` and checked by
  its hash, the only header, as the directory holds no ancestors;
- as trie nodes, every node of the parent's account and storage proofs
  (`pre`, EIP-1186), and the nodes derived from the block's own proofs
  (`post`), below, whose own nodes are left out;
- as codes, the system contracts' code in `proofs.json`, and every code in
  the traces (`prestate.json`) and of the EIP-7702 delegates
  (`delegates.json`);
- the fork schedule of its chain (`chain.json`) from Osaka on. Mainnet's
  is go-ethereum's `params/chainspecs/mainnet.json`: Osaka from
  1,764,798,551 with Prague's blobs (6, 9, 5,007,716), BPO1 from
  1,765,290,071 (10, 15, 8,346,193) and BPO2 from 1,767,747,671 (14, 21,
  11,684,671). Hoodi's (chain 560,048) is reth v2.11.0's: Osaka from
  1,761,677,592, BPO1 from 1,762,365,720 and BPO2 from 1,762,955,544, with
  the same blobs. A chain without a schedule, or a block before its
  chain's Osaka, is refused.

The case (version 9) is the chain ID, the fork schedule as a blockchain
test has it, the parent's hash, the block's RLP, and the nodes, codes and
headers, each a count and then each item with its length. `fevm_lazy` runs
`validate` once on it and prints the verdict: `valid` with the block's
`hash`, `invalid` with its `reason` (and `transaction`), or `witness` with
what it `lacks` (`header`, `node`, `malformed_node`, `code`) and its `hash`;
then `nodes`, `codes` and `headers`, each how many the witness held and how
many the validation read. A host failure prints only `host_error`.
`results.json` lists each block with its verdict, and `totals` the count of
each verdict and, over the valid blocks, how many nodes, codes and headers
their witnesses held and their validation read; the runner fails unless
every block is valid.

With `--paths` the case is version 11, and `fevm_lazy` also puts the
witness's nodes reached from the parent's state root in a store keyed by
where each stands, by the same reading as for blockchain tests, and
validates the block again through `fevm_chain`'s steps over a partial trie
whose source is that store, with the witness's codes and headers. The
verdict must be the witness's, and no node read may have had another hash.
The witness holds only part of the state, so after a valid block the store
cannot be compared with a whole state; instead every node in it, once the
block's changed nodes are applied, must be reached from the block's state
root through nodes it holds, each with the hash its parent names. It adds
`paths` with the counts, and `totals` sums them; any problem fails the run.

`--execution-witness` takes directories of a block on the chain `--chain`
names and its witness as a node gives them: the block's RLP (`raw.json`,
`debug_getRawBlock`), its hash (`block.json`, `eth_getBlockByNumber`) and an
execution witness (`witness.json`, `debug_executionWitness`). The case is
the block as given, its header checked against the hash, the parent's hash
from that header, and the witness's `state` nodes, `codes` and `headers` as
they are. Such a witness carries the nodes a collapse needs, so none are
derived, and one it lacks is a finding:

```sh
native/out/tools/fevm_tools witness --fe native/out/toolchain/bin/fe --chain 560048 \
  --execution-witness native/out/witness-hoodi/* --out native/out/witness-hoodi-run
```

Over 96 consecutive Hoodi blocks, 4,078,315 to 4,078,410, with the
witnesses ethrex v31.0.0 serves through ethpandaops' public endpoint
(`native/out/scripts/fetch_witnesses.py` fetched them; they are not in the
repository), all 96 are valid. Their validation read every node (41,286)
and code (1,119) of their witnesses, and of 245 headers 237: each of the 8
blocks whose BLOCKHASH reaches back holds the header of the oldest block it
asks for, whose hash its child's header already gives. The run found that
`Chain`'s trie updates set the slots in the order the block first changed
them: block 4,078,344 clears three slots under a storage root's branch and
sets a fourth, so the branch keeps two children, but after the three
clearings the trie collapsed the branch onto its last child, which it had
to read, before the fourth slot gave it a second child again; the witness,
minimal for the end state, did not hold that child. `write_changes` now
sets before it removes.

A deletion that leaves a branch with one child moves that child up into
its place, and when the child is a leaf or an extension under keys no
transaction touched, `eth_getProof` cannot name it: the parent's proofs
lack it, and the block's own proof of the deleted key ends at it as it
moved up, its path longer by the nibbles it rose. So from each leaf and
extension of the `post` proofs the runner derives the same node with one up
to all of its path's leading nibbles removed (an extension keeps one), its
path re-encoded with its hex-prefix flag and its value or child unchanged,
and adds those that are no `pre` node; `results.json` counts them as
`derived`. That is sound whatever the derived nodes are: a witness's nodes
are read by their hash, from the parent's state root down, so a string that
is no node of the parent's state is never read. A sibling that is a branch
cannot be derived: it stays where it is, under a new or longer extension,
so the proof of the deleted key stops at that extension and never holds the
branch. The trie must still read it to learn that it is a branch, so such a
block lacks it (`Lack::Node`).

Block `0x19335e5` of fevm-replay's `fixtures/proven` is valid this way, its
hash `0x633b9cae…2ccd6`: of 39,462 nodes (2,969 from `pre`, 36,493
derived) the validation read 2,973, all of `pre` and 4 derived, the
siblings of the block's collapses, such as a USDC storage leaf the block's
clearing of a slot pulls up; and 77 of 83 codes and the parent's header.
Without the derived nodes it lacks that leaf as the changes go into the
trie. Block `0x192f56b` cannot be validated from its directory: its proofs,
fetched before fevm-replay proved the system contracts, hold none of them,
so its first system call lacks the beacon roots contract's account.

## Frame transaction vectors

Run `fevm_tools frame-vectors` from the repository root with the directory
containing the pinned fixtures. Use the `fevm_tools` executable built above.

```sh
vectors=native/out/frame-vectors
ethlib=/path/to/ethereum/EthLib
mkdir -p "$vectors"
for eip in 8141 8250; do
  file="eip${eip}_transaction_hash_vectors.json"
  git -C "$ethlib" show "2878c40c086258d22e72ec65bfec0d5f6913eb09:bindings/python/tests/eth/frame_hashes/$file" \
    > "$vectors/$file"
done
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/ethereum/EIPs/f052d78b3e4ac2a1c7dda044500b3e1630585219/assets/eip-8141/transaction-hash-vectors.json \
  -o "$vectors/pr12930_transaction_hash_vectors.json"
git -C "$ethlib" archive 2878c40c086258d22e72ec65bfec0d5f6913eb09 \
  tests/cryptography/leansphincs/verify \
  tests/cryptography/leansphincs/sign/sign_frame_signature_hash/data.yaml | tar -x -C "$vectors"
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/ethereum/EIPs/3930777c446a076a55a6c792e18e6db9c5dfd8a6/assets/eip-8141/transaction-hash-vectors.json \
  -o "$vectors/pr12931-eip8141.json"
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/ethereum/EIPs/3930777c446a076a55a6c792e18e6db9c5dfd8a6/assets/eip-8250/transaction-hash-vectors.json \
  -o "$vectors/pr12931-eip8250.json"
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/ethereum/EIPs/03f379c364f705432c408e9352f80084d3802e33/assets/eip-8141/transaction-hash-vectors.json \
  -o "$vectors/pr12845-eip8141.json"
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/ethereum/EIPs/03f379c364f705432c408e9352f80084d3802e33/assets/eip-8250/transaction-hash-vectors.json \
  -o "$vectors/pr12845-eip8250.json"
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/ethereum/EIPs/ee55b43689c992616afdf5c4f83bf369ebd63d88/assets/eip-8141/mixed-signatures.json \
  -o "$vectors/mixed-signatures.json"
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/ethereum/lean-sphincs/27c690a43fef4df2077002ab50bbbd0fd5c79f49/evm/test/LeanSphincs.t.sol \
  -o "$vectors/LeanSphincs.t.sol"
native/out/tools/fevm_tools frame-vectors "$vectors" "$vectors/tests/cryptography/leansphincs/verify" "$vectors/LeanSphincs.t.sol"
```

The runner verifies each file's SHA-256, then compares transaction encoding,
signing hashes, proof digests, witness hashes, and transaction hashes using
the production codec. It uses Hegota devnet 0 for the five EIP-8141 vectors,
Bogota provisional rules for the seven EIP-8250 vectors, and the PR #12930
profile for the eight variable-claim revision vectors. The PQ40 profile
checks eleven wide signing hashes under PRs #12931 and #12932 and seven
additional cases with EIP-8250 enabled. The separate
PR #12845 profile checks five SSZ vectors, including the proof roots and
transaction root. With EIP-8250 it checks seven more SSZ vectors, including
the nonce key roots and six rejections under the base SSZ rules. The runner checks that Hegota devnet 0 rejects the six keyed nonce cases and uses a distinct signing
hash wherever the variable-claim revision commits to a proof frame.

The same command runs the 22 EthLib leanSPHINCS verification fixtures against
the 36-byte verifier used by the PR #12930 profile. It checks the digest of
the corpus in path order and reports valid signatures, invalid signatures
with well-formed inputs, and malformed inputs separately.
It also verifies the signature and public key from the pinned signing
fixture against its input message. This checks verification only.
A synthetic proof frame carries the same key and signature with the first
32 message bytes. The verifier restores four zero bytes. PR #12930 accepts
the proof at 21,300 gas, including 100 gas for warm access, and rejects it
at 21,299 gas. The 40-byte profile rejects it even at 23,600 gas. The
fixture supplies a signature over its own message, independent of the
synthetic transaction hash.
The optional final argument supplies the generated Solidity tests for the
40-byte verifier. The runner checks the source digest and extracts the
10 valid and 27 invalid signatures for native verification. This covers
the named signature inputs. The Solidity loops that mutate calldata and
the digit sum test are outside this replay.
Append `--mutations` after the Solidity file to exercise every bit of the
raw key and message, one bit of every signature byte and every counter bit.
This adds 7,508 verification calls per valid signature.

The mixed-signatures case checks both signing hashes and the expected claim
bytes, then runs the signed transaction with the compiled
[`mixed_signatures_account.yul`](mixed_signatures_account.yul) account.
Its VERIFY frame requires both claims before approval. For each claim it
also sends the verifier word and resolved claim to a Sonatina contract at
`0x123456`, a [Classic Solidity contract](claims/classic/ClaimQuery.sol)
at `0x123458` and a [Core Solidity contract](claims/core/ClaimQuery.sol)
at `0x123459`. Each contract must return one for a match and zero
after changing the last message byte or setting bit 160 of the verifier.
The sender also calls an Fe contract at `0x123457`. Its `run()` entry point
constructs the secp256k1 claim from the fixture key and the signing hash
returned by `TXPARAM(8)`. It must return one.
The command checks that the transaction is rejected with PQ40 disabled.
It then flips the last bit of each proof separately and checks that both
transactions fail with an invalid claim.

The five runtime byte strings in `native/tools/src/mixed_signatures.fe`
come from the commands below. Run them from the FEVM root with
`$fe` and `$sonatina` pointing to the respective frame proposal checkouts.
Set `$classic` to the experimental Classic Solidity compiler and `$core` to
the Core Solidity checkout. The wrapper uses Solidity 0.8.33. The Fe contract requires a compiler with
the variable-claim extension. The pinned FEVM build compiler is only used
to build the runner.

```sh
solc --strict-assembly --optimize --evm-version osaka --bin \
  native/conformance/mixed_signatures_account.yul
"$fe/target/debug/fe" build --evm-version bogota+12930+12931+12932 \
  --emit runtime-bytecode,metadata --out-dir native/out/fe-query \
  "$fe/crates/fe/tests/fixtures/cli_output/frame_tx/mixed_claim.fe"
"$sonatina/target/debug/sonatina" build -O 2 --emit-geas \
  "$sonatina/crates/codegen/tests/fixtures/variable_claim_query.sntn"
"$classic" --experimental --evm-version bogota+12930+12931+12932 \
  --optimize --no-cbor-metadata --bin-runtime native/conformance/claims/classic/ClaimQuery.sol
"$core/target/debug/solcore" --std-root "$core/std" --evm-version bogota+12930+12931+12932 \
  --emit-sonatina=native/out/core-query.sntn native/conformance/claims/core/ClaimQuery.sol
"$sonatina/target/debug/sonatina" build -O 2 native/out/core-query.sntn
```

The Core Solidity build emits creation code. In the recorded 150-byte build
the constructor copies 95 bytes starting at byte 55 and returns them.
Use the returned runtime for the fixture. Recheck the constructor when
changing compiler revisions.

## Code adoption across compilers

The local EIP-8298 check calls four contracts that adopt code from address
`0x1234`. The first call must return zero because the source is missing.
After a counter is installed at the source, the call must return one.
The next call must increment storage at the adopting account.

The four lines of `adoption/runtime.txt` are Classic Solidity, Core Solidity,
Fe and Sonatina runtime bytecode in that order. Core Solidity emits deployment
code, so the check runs the constructor to obtain its runtime. The Fe input
is the compiler's `setcodefrom.fe` fixture. All four builds select
`bogota-7851+8298`. These are local tests of the
[draft](https://github.com/ethereum/EIPs/blob/43032fdb1a08b3b2dadafeb96402a3ff0b879d39/EIPS/eip-8298.md).

From the repository root, set `FEVM_BIN` to the absolute path of the native
executable. The session test uses the checked-in bytecode. To check the
compiler outputs as well, point `CLASSIC` at the experimental solc binary
and `CORE`, `FE` and `SONATINA` at checkouts with debug builds.

```sh
native/conformance/adoption/check native/out/adoption
cargo test --manifest-path native/client/Cargo.toml --test session compiled_code_adoption
```

## Recovery across a transient write

The [recovery contract](recovery/Recovery.sol) reads the same Solidity
constant before and after storing a voucher for its signature. Amsterdam
returns the signer twice. Under Hegotá devnet-0 and v0.1.0 the first
recovery returns zero and the second returns the signer. The test repeats
the transaction to check that the voucher expires.

Set `FEVM_BIN` as above. The session test uses the runtime bytecode from
both optimized Classic Solidity pipelines. To reproduce the two lines with
the experimental compiler at `7ff586f21`, run the following in Bash.

```bash
src=native/conformance/recovery
for pipeline in legacy ir; do
    flags=()
    if [[ $pipeline == ir ]]; then flags+=(--via-ir); fi
    "$CLASSIC" --experimental --evm-version bogota --optimize --no-cbor-metadata \
        "${flags[@]}" --bin-runtime "$src/Recovery.sol" | tail -n 1
done | diff -u "$src/runtime.txt" -
cargo test --manifest-path native/client/Cargo.toml --test session compiled_recovery_across_transient_write
```

## Raw transaction vectors

The EthLib copy of the execution-specs transaction tests contains vectors
for earlier forks as well as Osaka and Amsterdam. The native runner checks
the 94 cases for each supported fork. For an accepted envelope it compares
the sender, transaction hash and intrinsic gas, then checks admission on
chain 1 with a funded sender. Rejections use the decoder's error categories
and the execution engine's admission status. In these pinned suites the
invalid EIP-7702 authority signatures have an oversized parity, r or s.
FEVM rejects those fields as malformed when decoding the envelope. These
cases do not test recovery of a signature whose fields fit their types.

```sh
git -C "$ethlib" archive 2878c40c086258d22e72ec65bfec0d5f6913eb09 \
  tests/execution/transactions | tar -x -C "$vectors"
native/out/tools/fevm_tools transaction-vectors "$vectors/tests/execution/transactions"
```

## Hegotá v0.1.0 fixtures

The release uses a different protocol verifier from the frozen devnet-0
target. Select the release explicitly for both transaction and execution
tests. The following commands use the tools built above and a fresh
directory for each run.

```sh
gh release download tests-hegota-devnet@v0.1.0 -R ethereum/execution-specs \
  -p fixtures_hegota-devnet.tar.gz
echo '481361a8c4e6accde005a3bf47bd14576a31c9dc331aa5d7bc9533c41a6e1f39  fixtures_hegota-devnet.tar.gz' | sha256sum -c -
mkdir -p native/out/hegota
tar -xzf fixtures_hegota-devnet.tar.gz -C native/out/hegota --wildcards \
  'fixtures/.meta/index.json' 'fixtures/*_tests/for_*bogota*/*'
tests=native/out/hegota/fixtures
tools=native/out/tools/fevm_tools
"$tools" transaction-vectors --hegota-v0.1.0 "$tests/transaction_tests"
for suite in state_tests blockchain_tests; do
  "$tools" conformance --hegota-v0.1.0 --fe native/out/toolchain/bin/fe \
    --fixtures "$tests/$suite" --out "native/out/hegota-$suite"
done
```

With the native driver built at `-O 0` on Linux, the two EIP-8483
`excess_below_pre_fork` block fixtures terminated with signal 11 on an 8 MiB stack. Both
completed with a 32 MiB stack. For that build, set `ulimit -s 32768` in
the shell running the block tests.

For a frame state test the driver decodes the complete typed transaction
from `txbytes`. The runner compares the encoded receipt with the fixture's
`rlp`, including the payer, each frame's status and both gas charges.
Ordinary receipts use a single status. The transaction-only suite checks
decoding and static validity separately from execution.

### Frame-only Bogota fixtures

The [execution-specs Bogota branch at 0e5e8db2](https://github.com/ethereum/execution-specs/tree/0e5e8db25af8371453444d6c8778966a47d219b0)
uses Amsterdam plus EIP-8141. Its blocks omit the Hegotá registration
contracts. The fixture label is `Bogota` in both suites. Select
`--bogota-frames` for the frame-only suite and `--hegota-v0.1.0` for the
release above. Combining the switches is an error.

To reproduce the fee product tests, set `specs` to the pinned checkout and
`fixtures` to a fresh absolute output path. Run the following from the FeVM
root with the previously built tools and driver.

```sh
(cd "$specs" && uv run --locked --no-default-groups --group test fill \
  --fork Bogota --output="$fixtures" \
  -k 'tip_products_beyond_256_bits or tip_beyond_256_bits' \
  tests/bogota/eip8141_frame_transactions)
for suite in state_tests blockchain_tests; do
  native/out/tools/fevm_tools conformance --bogota-frames \
    --executable native/out/tools/fevm_conformance \
    --fixtures "$fixtures/$suite" --out "native/out/tip-$suite"
done
```

For all frame tests, omit the `-k` expression when filling the fixtures.
With that full output, run the two suites above and then the 78 transaction
cases with the same pinned checkout and locked dependencies.

```sh
native/out/tools/fevm_tools transaction-vectors --bogota-frames "$fixtures/transaction_tests"
```

The same chain driver can also replay the pinned
`blockchain_tests_engine` inputs offline.

```sh
native/out/tools/fevm_tools conformance --bogota-frames \
  --executable native/out/tools/fevm_conformance \
  --fixtures "$fixtures/blockchain_tests_engine" --out native/out/frame-payloads
```

The reader reconstructs genesis and each `engine_newPayloadV5` block
directly from the fixture. It checks the ordered blob references, derives
the transaction root and block access list hash, and checks the header
hash. The chain driver then imports the blocks in order. The runner
compares each verdict and rejection reason, the last block hash and the
final accounts. Expected errors are used only for comparison.

This covers the frame-only fixtures with empty withdrawals and execution
requests. The reader rejects other versions and nonempty lists. The replay
does not exercise JSON-RPC transport, fork choice or payload building.
