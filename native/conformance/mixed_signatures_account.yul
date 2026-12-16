// Verify account for the official EIPs PR #12932 mixed-signature fixture.
// The two public keys are fixed by the fixture. The VM supplies both hashes.
object "MixedSignaturesAccount" {
    code {
        // The query contracts expect a verifier word followed by the resolved claim.
        function checkOne(target, size, expected) {
            if iszero(staticcall(gas(), target, 128, size, 256, 32)) { revert(0, 0) }
            if iszero(and(eq(returndatasize(), 32), eq(mload(256), expected))) { revert(0, 0) }
        }
        function check(size, expected) {
            checkOne(0x123456, size, expected)
            checkOne(0x123458, size, expected)
            checkOne(0x123459, size, expected)
        }
        function probe(verifier, len) {
            mstore(128, verifier)
            mcopy(160, 0, len)
            let size := add(32, len)
            check(size, 1)
            let last := add(128, len)
            let word := mload(last)
            mstore(last, xor(word, 1))
            check(size, 0)
            mstore(last, word)
            mstore(128, or(verifier, shl(160, 1)))
            check(size, 0)
        }
        mstore(0, shl(240, 0x2020))
        mstore(2, 0x7e5f4552091a69125d5dfcb7b8c2659029395bdf)
        mstore(34, verbatim_1i_1o(hex"b0", 0x08))
        if iszero(verbatim_3i_1o(hex"b4", 0x81a1, 0, 66)) {
            revert(0, 0)
        }

        probe(0x81a1, 66)

        // MixedClaim.run() rebuilds this claim in Fe using TXPARAM(8).
        mstore(128, shl(224, 0xc0406226))
        if iszero(staticcall(gas(), 0x123457, 128, 4, 256, 32)) { revert(0, 0) }
        if iszero(and(eq(returndatasize(), 32), eq(mload(256), 1))) { revert(0, 0) }
        mstore(0, shl(240, 0x2828))
        mstore(2, 0x7738fcd7f59fb18e3bbc9fd651c118d08f24fa60061fe4e5792cf79cf3fd4b17)
        mstore(34, shl(192, 0x397b1206a7a180c2))
        mstore(42, verbatim_1i_1o(hex"b0", 0x08))
        mstore(50, verbatim_1i_1o(hex"b0", 0x10))
        if iszero(verbatim_3i_1o(hex"b4", 0x81a3, 0, 82)) {
            revert(0, 0)
        }

        probe(0x81a3, 82)
        verbatim_3i_0o(hex"aa", 0, 0, 3)
        stop()
    }
}
