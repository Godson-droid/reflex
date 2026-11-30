# Reflex evidence pack, 2026-11-27 run

Machine readable evidence for the Reflex evidence extension run of 27 Nov 2026
(Reactive Omni Buildathon, Every Second Counts track). Full narrative report:
`~/workspace/reactive-omni/LOOP_RUN_2026-11-27.md`.

## Contents

- `evidence-pack.json` — one row per executed loop (1,000 rows: batches
  ORIGINAL 1–64, SEQUENTIAL-2026-11-27 65–300, CHAOS 301–332, and
  SEQUENTIAL-2026-11-27-PART2 333–1000, the push to 1,000 loops) plus 11 FLEET
  rows from the concurrent positions event. Each row carries the batch label,
  type, trigger (origin) transaction, Reactive (Lasna) trigger transaction,
  callback transaction, block numbers, latency in Base blocks, WETH sold and
  USDC sold.
- `verify-pack.py` — standalone verifier. Recomputes the headline totals from
  chain receipts (Base Sepolia + Reactive Lasna) and checks every row:
  trigger receipt with the pair's Sync and Swap events, guardian Triggered
  event naming the trigger swap as origin, callback Executed event selling
  exactly 10 WETH for the recorded USDC amount, and the recorded block
  latency. The fleet's shared event origin receipt is validated the same
  way. Strengthened on 2026-11-29: every row's callback request must also
  appear in the Reactive Network's own block record
  (`rnk_getCallBackLogs`), the system contract's `getCallbacks` record is
  queried for every reactive transaction and reported as coverage, and
  origin to callback elapsed time is computed from block timestamps. Run
  it with `python3 verify-pack.py` from this directory; exit code 0 means
  every gated check passed. Verified end to end on 2026-11-27 after the
  part 2 extension: 1,000/1,000 loops and 11/11 fleet positions, combined
  10,110 WETH sold for 27,387,785.30 USDC. (The part 1 freeze verified
  332/332 loops and 11/11 fleet positions, combined 3,430 WETH for
  9,018,201.65 USDC.) Strengthened and rerun end to end on 2026-11-29
  with the same result, plus callback requests confirmed in the Reactive
  block records for 1,011 of 1,011 rows and a median elapsed time of 1 s
  from block timestamps: see `VERIFY_RUN_2026-11-29.md`.
- `abort-proofs.json` — both on chain recovery abort proof attempts
  (original, 2026-11-16, and the retry, 2026-11-27) with full transaction
  evidence. Neither of those attempts beat the callback, and at that time the
  abort path was covered only by the unit test
  `test_executeGuard_abortsWhenPriceBackInsideBand`; it has since been
  demonstrated live in the 30 November 2026 recovery abort recorded in this
  pack under `abort-attempt-2026-11-30`.
- `chaos-noise.jsonl` — every noise swap made during the CHAOS batch, one
  JSON line per swap, tagged pre/mid per loop.
- `fleet-raw.json` — the raw fleet run record: deployed guardian/callback
  addresses and deployment transactions for all 11 positions, the shared
  event swap, and each position's trigger, callback and sale receipts.

## Contracts

Submitted deployment (unchanged): ReflexPair
`0x1bC9aB7D74f12897A44717B9497478e2b01CE2D6`, ReflexGuardian
`0x057A04Ad09c9A1fD83088F9863E81b181f8a4D9A`, ReflexCallback
`0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0`. The 11 fleet guardian/callback
pairs are additional instances deployed from the identical compiled
artifacts: fleet guardians are byte identical to the submitted guardian;
fleet callbacks differ from the submitted callback only in the three
20-byte immutable slots holding their own guardian's address.

## Notes

- Six loop records (3, 16, 62, 63, 309 and 322) carry
  `recoveredRecord: true`: the executions are genuine and receipt
  verified, but each record was assembled from chain data after the fact
  rather than written by the driver at execution time. Loop 3
  (upgrade-sl-1, original campaign) was already flagged recovered in the
  original 64 loop evidence; why its original recording was lost
  predates the surviving run notes. Loop 16 (runner-judge-test) was
  fired with the published one command runner `script/run-loop.sh`
  exactly as a judge would run it, then recovered into the pack from
  chain records. Loop 62 (qa-runner-test) was fired the same way by the
  independent QA agent and folded in from chain records (QA-REPORT.md
  item 4). Loop 63 (runner-fix-test) was fired while retesting the
  fixed runner (QA defect D3): the runner hit a Base RPC 403 before
  printing the callback hash, which was recovered from the Executed
  event. Loops 309 and 322 (CHAOS batch) were reconstructed entirely
  from chain receipts: the driver process had failed during loop 309's
  chaos attempt before recording it, and loop 322 executed
  autonomously, with no driver running, when a noise swap Sync crossed
  the still armed band. Loops 16, 62, 63, 309 and 322 each carry a full
  explanatory note in the pack.
- One further attempt (after loop 172) never executed: its callback
  delivery reverted because the owner's WETH allowance to the callback had
  reached exactly zero. It is not in the pack and is documented in the run
  report and in `run-2026-11-27/incident-loop173.json`.
- The public pool batch was checked on chain and stopped: Base Sepolia has
  no Uniswap V2 factory (the canonical address holds no code), and the V3
  pool interface is incompatible with the frozen V2 shaped design. See the
  run report.

## Live recovery abort demonstration (2026-11-30)

Added after the campaign, as a separate demonstration. It does not change
the campaign evidence above: the pack still holds the same 1,000 loop rows
and 11 fleet rows, and every campaign total is unchanged.

The two attempts recorded in `abort-proofs.json` recovered too late: each
recovery swap was sent only after the trigger had been observed, and the
callback arrived first. On 30 Nov 2026 one further gated experiment was run
on the same deployed contracts and the same test pool, with the recovery
pre staged. The trigger and recovery transactions were computed in advance
and sent as one nonce ordered burst, so the recovery did not depend on
observing anything. The sequence:

- Trigger transfer, 1 WETH to the pair:
  `0xaa6f5f9dc04a0b490140b2b1b3022462374a115ffe7daa24a480ca0d5fcb964a`,
  Base Sepolia block 65,509,319.
- Trigger swap (the origin):
  `0x80ea0d2c483781549cc6d6fa843c9c8c6d8d9ffc2dbc632874ab4df0532ba307`,
  Base Sepolia block 65,509,321. It printed a price of 1969.1142, below
  the 2700 stop floor.
- Recovery transfer, 94,118.723200 USDC to the pair:
  `0xfb4db165f84fb2c24a7178ba6eeb9bdf96bc25ef7c4987051120e3dce136a8a3`,
  Base Sepolia block 65,509,322.
- Recovery swap:
  `0x561ebd492a3678214ed1ead2a1aac0a40bd7c77a6c8df3f76689e4f6cc1c1668`,
  Base Sepolia block 65,509,324. It restored the price to exactly 3000,
  inside the band.
- Reactive transaction:
  `0xa766648e07634aabb6e9fefc372ca7bbbf08b0e3d3e23e05111056076a990f1e`,
  Lasna block 9,598,805, guardian Triggered, kind 1 at 1969.114155.
- Callback delivery:
  `0x2d8f03b4d66f165fe1524c95fa620e16c9f96db4ff359a93a34c2b75555d8674`,
  Base Sepolia block 65,509,327, six blocks after the origin, the campaign
  median latency.

The callback rechecked the live reserves, found the price back inside the
band, and emitted `ExecutionAborted` with the reason "price back inside
the band". That event is the only log the callback contract emitted in
the delivery receipt, and no `Executed` event was emitted.

The protected 10 WETH was not sold. The callback's `lastExecution` still
records loop 1,000 from the campaign, and the owner's WETH allowance to
the callback was 320 before the experiment and 320 after: the callback
pulled nothing. The pair reserves are identical in the block before the
callback and in the callback block itself.

The experiment cost 0.0261476 lREACT, in line with the per firing delivery
cost measured during the campaign. Closing state: the guardian is left
Triggered and has not been rearmed; the callback remains Armed, as an
abort leaves it. The full record is in `abort-attempt-2026-11-30/` in
this directory: `record.json` and `ABORT_ATTEMPT.md`.
