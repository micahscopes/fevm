// SPDX-License-Identifier: Apache-2.0
pragma solidity >=0.8.24;

// The signature and vouch slot are shared with the EIP-8151 recovery tests.
contract Recovery {
    address constant recovered = ecrecover(
        0x1111111111111111111111111111111111111111111111111111111111111111,
        27,
        0x79be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798,
        0x048dde0f04ca8869bc51d63cae1f27205b9a2de0bd64c2880523b53a6ecaff00
    );

    fallback(bytes calldata) external returns (bytes memory) {
        address first = recovered;
        assembly {
            tstore(0x86e2dc39cfefe5795d50cb1222eb13cad73ad4c1d61769ceb2f9d3b009d909ff, 1)
        }
        return abi.encode(first, recovered);
    }
}
