# Continuous guard extension

A guardian that rearms itself. Design, contracts, tests and the live proof
of two self rearmed firings are in this folder:

- DESIGN.md: the design, including the disclosed limits (the idempotency
  assumption, the vault operating rule, the pricing assumptions).
- LIVE_PROOF_2026-12-03.md: the live run record, with all hashes.
- evidence.json and verify-record.json: the run evidence and the
  independent readback of its final state.
- src/ and test/: the contracts and the 36 test suite.
- test-output-clean-2026-12-03.txt: a clean compile and test run captured
  from a fresh clone of this repository.
- script/: the run scripts. verify.cjs is portable and runs from a clone
  (see below). deploy.cjs and prove.cjs are the original run scripts,
  retained as records; their header comments say so.

## Reproducing from a fresh clone

From the repository root:

    cd extensions/continuous-guard
    git submodule update --init
    forge test

The submodule step fetches the two pinned libraries under lib/ (forge-std
and the Reactive library). The test run compiles 38 files and passes
36 of 36 tests.

## Running the verification script

verify.cjs re-reads the live proof's final state from the chains and
compares it with the record. It needs the forge build output and the
ethers package, in this order:

    forge build
    npm install
    node script/verify.cjs

forge build produces the out/ folder the script reads its contract
interfaces from; npm install provides ethers from package.json. The
script reads run-state.json for the deployed addresses, all of which are
also printed in LIVE_PROOF_2026-12-03.md.
