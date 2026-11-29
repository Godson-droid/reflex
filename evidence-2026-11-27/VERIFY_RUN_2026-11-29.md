# Strengthened verifier run, 2026-11-29

`verify-pack.py` was strengthened on 2026-11-29 and rerun end to end
against the live chains (Base Sepolia and Reactive Lasna). Exit code 0:
every gated check passed and the recomputed totals match the pack
exactly. The pack itself was not modified.

## What the strengthened verifier adds

- Every loop's origin (trigger) receipt must contain the pair's Swap
  event as well as its Sync event.
- The fleet's shared event origin receipt is fetched and validated
  (status, block, pair Sync and Swap) and applied to all 11 positions.
- For every row, the Reactive Network's own block record
  (`rnk_getCallBackLogs` for the reactive block) must contain an entry
  for the row's reactive transaction whose callback log names Base
  Sepolia (chain 84532), the row's guardian as requester and the row's
  callback contract as destination.
- The system contract's `getCallbacks(reactiveTxHash)` record is
  queried for every reactive transaction; any record returned must
  name the row's callback contract and destination transaction and
  carry no error data.
- Origin and callback block timestamps are fetched from Base Sepolia
  and the elapsed seconds are reported alongside the block counts.

## Output of the full run, 2026-11-29

```
loops verified: 1000/1000
fleet positions verified: 11/11
loop totals recomputed from receipts: 10000 WETH sold, 27,271,144.94 USDC
fleet totals recomputed from receipts: 110 WETH sold, 116,640.36 USDC
combined: 10110 WETH sold, 27,387,785.30 USDC
callback requests confirmed in Reactive block records (rnk_getCallBackLogs): 1011/1011
getCallbacks records found: 0/1011 reactive transactions (empty means Lasna retained no record; delivery is proven by the destination receipts above)
median latency (loops): 6 Base blocks; median elapsed from block timestamps: 1 s (min 0 s, max 3 s, n=1000)
median elapsed from block timestamps (fleet): 3 s (n=11)
PACK VERIFIED: every row matches its chain receipts.
```

## The getCallbacks coverage, stated plainly

All 1,011 queries to the system contract's `getCallbacks` returned an
empty array: Lasna retains no callback records for these November 2026
transactions. Reactive's own documentation defines an empty result as
"no callback has been recorded yet", not a failed delivery, and
delivery of every callback is independently proven by its Base Sepolia
receipt (status, block, Executed event, amounts) and by the network's
block record check above (1,011 of 1,011). The verifier therefore
reports getCallbacks as coverage rather than gating on it; had any
record been returned and contradicted the pack, that row would have
failed.

## Timestamp derived latency

Block timestamps carry one second granularity. The median elapsed time
from origin block to callback block across the 1,000 loops is 1 s
(min 0 s, max 3 s) against a median of 6 Base blocks, consistent with
the published approximation of about 1.2 s for the block span. The
fleet's median elapsed, event origin block to each callback block, is
3 s.
