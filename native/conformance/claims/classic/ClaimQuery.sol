// SPDX-License-Identifier: MIT
pragma solidity >=0.8.33;

// The first word is the verifier. The remaining bytes hold the resolved claim.
contract ClaimQuery {
    fallback() external payable {
        assembly {
            if lt(calldatasize(), 32) { revert(0, 0) }
            let size := sub(calldatasize(), 32)
            if gt(size, 130) { revert(0, 0) }
            calldatacopy(128, 32, 130)
            mstore(0, hasclaim(calldataload(0), 128, size))
            return(0, 32)
        }
    }
}
