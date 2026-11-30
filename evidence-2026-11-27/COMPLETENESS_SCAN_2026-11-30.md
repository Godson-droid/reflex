# Reflex completeness scans: Part 1 (loops 1 to 332) and the fleet, 2026-11-30

Stage 1 of the approved correction scope. Independent, read only event
enumeration closing the completeness gap left by Finding 2 of the adversarial
desk review: the evidence verifier confirms each pack row against its own
callback record, but it does not independently enumerate executions. These
scans enumerate from the deployed contracts, not from pack rows. Part 2
(loops 333 to 1000) already has its independent scan in
`LOOP_RUN_2026-11-27_PART2.md` (668 Executed events over Base blocks
64273186 to 64348615, plus an allowance conservation check); it is preserved
and was not redone.

No transactions were signed or sent. No existing file was edited. Tooling:
`~/workspace/reactive-omni/completeness-scan/` (`rpc.py`, `scan.py`,
`reconcile.py`); raw outputs `part1-raw.json`, `fleet-raw.json`,
`reconciliation.json`, `loop173-receipt.json` in the same folder.

## Method

- **Source of truth queried:** the deployed ReflexCallback contracts on Base
  Sepolia (chain 84532), by contract address and event topic, via
  `eth_getLogs`. The pack was used only to bound the windows and, afterwards,
  to reconcile against.
- **Events enumerated** (topic 0 from the contract source in
  `contracts/src/ReflexCallback.sol`):
  - `Executed(uint8,uint256,uint256,uint256,uint256)`:
    `0xd85b04e957801b15659f520e902c6ca58689fded0098fcea0a864cf29dec361d`
  - `ExecutionAborted(uint8,uint256,string)`:
    `0xf5a32a42107676563e65f0098b21c6bf9958c688ec90e1ffca56c0578516fca6`
  - `ExecutionSkipped(uint8,string)`, derived from the source signature with
    `cast sig-event`: `0x4203366bd35dfca665e44099241cd344c2040cd9385dd8a435a410b28d528d1c`
- **Endpoints and chunking.** The task named `https://sepolia.base.org`
  refuses `eth_getLogs` ranges over 200 blocks (error code -32614,
  "eth_getLogs is limited to a 200 range", returned as HTTP 413). Primary
  enumeration therefore ran on the public Base Sepolia endpoint
  `https://base-sepolia-rpc.publicnode.com` (stated limit 50,000 blocks per
  call; chunks of 50,000 used). Every campaign active window was then
  re-enumerated in full on `https://sepolia.base.org` at its 200 block limit
  as an independent verification pass, and the two event sets were compared
  exactly. PublicNode also caps a call at 10 addresses; the 11 fleet
  callbacks were queried in groups of 10 plus 1, and additionally one
  single address pass per fleet callback. Both endpoints agreed on a live
  test chunk before scanning (block range 59029400 to 59029500: 1 log each).
- **Failure rule:** any chunk error, refusal or non list result aborts the
  scan and is recorded as incompleteness. No chunk failed in either final
  scan. (Two earlier fleet attempts aborted on the 10 address cap before any
  data was taken; the grouping above is the recorded remedy, and the aborted
  attempts are disclosed here rather than silently retried past.)

## Scan A: Part 1, loops 1 to 332 (main callback)

- **Contract:** ReflexCallback `0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0`.
- **Window:** Base blocks **59,019,451 to 64,267,276**, continuous. The pack's
  first Part 1 callback block is 59,029,451 and its last is 64,265,276; the
  window opens 10,000 blocks before the first and closes 2,000 blocks after
  the last. The closing margin is deliberately kept below Part 2's first
  callback block (64,273,194), so no Part 2 execution can enter this scan;
  the fleet used separate callback contracts, so no fleet execution can
  enter it either. The continuous window covers all three Part 1 activity
  clusters (loops 1 to 2 at blocks 59,029,451 to 59,029,838; loops 3 to 64 at
  59,507,665 to 59,531,342; loops 65 to 332 at 64,227,858 to 64,265,276) and
  every block in between, including the idle weeks between the 2026-11-16
  original run and the 2026-11-27 run.
- **Queries:** primary 105 chunks of 50,000 blocks (PublicNode);
  verification 569 chunks of 200 blocks over the three cluster windows with
  the same margins (sepolia.base.org). Scan exit code 0.
- **Events found:** **332 Executed, 0 ExecutionAborted, 0 ExecutionSkipped.**
  Kind split: 167 of kind 1, 165 of kind 2, matching the pack's 167 stop
  loss and 165 take profit rows kind for kind on every matched row.
- **Reconciliation against the pack:** 332 of 332 discovered events matched
  a pack row by transaction hash, block, kind and amounts. Missing rows: 0.
  Unexpected events: 0. Duplicates (same transaction or loop firing twice):
  0. Events outside the three cluster windows: 0. The verification pass
  reproduced the primary event set exactly inside the cluster windows, with
  nothing missing and nothing extra.
- **Independent amounts, summed from the decoded events alone:** amountIn
  **3,320 WETH**; amountOut **8,901,561.292134129 USDC**. Pack subtotals for
  loops 1 to 332: 3,320 WETH and 8,901,561.292133695 USDC (the pack stores
  floating point values; the two sums agree to the pack's own precision, and
  to 8,901,561.29 at the two decimal precision the campaign reports).

### The loop 173 incident, established from the chain

The one Part 1 trigger attempt that produced no execution sits inside this
window (trigger origin block 64,240,013). Its callback delivery transaction
`0xfea329733323d58a2a334966ca48729a8704f19e2b850c283a662657c4441f39`
(block 64,240,020) was fetched directly, identically from both endpoints:
receipt status `0x1` (the delivery call to the Reactive callback proxy
itself succeeded), exactly **1 log** in the receipt, emitted by the proxy
`0x476f44b11f5c942c58f4c8e3d0300e5710743585`: `CallbackFailure` (topic
`0xc8313f695443128e273f1edfcec40b94b7deea8dfbeafd0043290d6601d999db`) with
the ReflexCallback address as its first indexed argument. **Zero logs from
ReflexCallback.** So the delivery did not emit an event and did not revert
at the proxy level: the call into ReflexCallback reverted internally (the
zero WETH allowance `transferFrom`), the proxy caught it and recorded
CallbackFailure, and the callback's state was untouched. This is exactly
what the incident record states, and it is why the attempt correctly
appears in the pack as no loop at all: the scan finds no Executed,
ExecutionAborted or ExecutionSkipped event for it, because none exists.

## Scan B: the fleet (11 guardians, one shared price event)

- **Contracts:** the 11 fleet ReflexCallback contracts listed in the pack's
  fleet rows, each paired with its own guardian. Enumerated per callback
  address, not from pack rows.
- **Window:** Base blocks **64,265,083 to 64,269,102**: 2,000 blocks before
  the shared event origin block (64,267,083) and 2,000 blocks after the last
  fleet callback block (64,267,102).
- **Queries:** primary 2 chunks (address groups of 10 and 1, PublicNode),
  plus 11 single address passes (1 log each); verification 42 chunks of 200
  blocks over the full window (sepolia.base.org). Scan exit code 0.
- **Events found:** **11 Executed, 0 ExecutionAborted, 0 ExecutionSkipped**,
  identical on both endpoints and in the per address passes.
- **Reconciliation:** all 11 events matched their pack fleet rows by
  emitting contract, transaction hash, block and amounts. **Each of the 11
  guardians is represented exactly once** (positions 1 to 11, one Executed
  event per fleet callback, all kind 1). Missing: 0. Unexpected: 0.
  Duplicates: 0.
- **Independent amounts, summed from the decoded events alone:** amountIn
  **110 WETH**; amountOut **116,640.35855097196 USDC**, agreeing with the
  pack fleet subtotal (116,640.35855097197 in floating point) and with the
  reported fleet figures of 11 executions, 110 WETH and 116,640.36 USDC.

## What these scans do and do not establish

They establish, independently of the pack's own rows, that over the stated
windows the deployed callback contracts emitted exactly the executions the
pack records for Part 1 and for the fleet: no unrecorded execution, no
missing record, no duplicate, and no aborted or skipped callback anywhere
in either window; and that the Part 1 and fleet amount subtotals are the
sums of the actual event amounts. Together with Part 2's existing scan,
every one of the 1,011 recorded executions is now covered by an independent
event enumeration.

They do not establish anything about the correctness of the contract logic,
authorisation, state transitions or price derivation; an execution that
never reached the callback contract (for example a guardian that never
triggered) emits nothing for these scans to find, and completeness of
guardian side triggering is a separate question for the reviewer. The
inter cluster gaps in the Part 1 window rest on the PublicNode enumeration;
the campaign active cluster windows are the parts independently
re-enumerated on sepolia.base.org. Both endpoints are public RPC services,
and the scans inherit their honesty: two independent endpoints agreeing on
every event in the active windows is the cross check applied here.
