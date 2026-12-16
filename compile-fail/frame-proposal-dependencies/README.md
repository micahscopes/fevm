# Incompatible frame transaction rules

Run each test separately with the FEVM toolchain from this directory. A
compiler failure in one test would otherwise hide the remaining cases.

```sh
for case in incomplete_pair wide_fixed_claim variable_ssz single_pool_frames; do
    fe test --backend native --jobs 1 --filter "${case}_is_rejected" -O 2 .
done
```

Each command must exit with status 1 during constant evaluation of
`FRAME_DEPENDENCIES` with `DivisionByZero`. The cases select wide signing
without the matching verifier, wide signing with fixed claims, the SSZ
draft with variable claims, and frame transactions over the single gas pool of Osaka.
