pragma solcore;

import * from std;
import * from std.dispatch;

// The first word is the verifier. The remaining bytes hold the resolved claim.
contract ClaimQuery {
    fallback() payable {
        let ptr: word = allocate_memory(160);
        assembly {
            if lt(calldatasize(), 32) { revert(0, 0) }
            let size := sub(calldatasize(), 32)
            if gt(size, 130) { revert(0, 0) }
            calldatacopy(ptr, 32, size)
            mstore(0, hasclaim(calldataload(0), ptr, size))
            return(0, 32)
        }
    }
}
