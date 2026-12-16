pragma solcore;

import * from std;
import * from std.dispatch;

contract Adopt {
    fallback() payable {
        assembly {
            mstore(0, setcodefrom(0x1234))
            return(0, 32)
        }
    }
}
