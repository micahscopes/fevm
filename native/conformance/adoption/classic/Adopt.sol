// SPDX-License-Identifier: MIT
pragma solidity >=0.8.33;

contract Adopt {
    fallback() external payable {
        assembly {
            mstore(0, setcodefrom(0x1234))
            return(0, 32)
        }
    }
}
