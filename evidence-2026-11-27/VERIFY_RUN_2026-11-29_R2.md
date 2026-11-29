# Verifier corrections rerun (R2), 2026-11-29

`verify-pack.py` received two verification corrections on 2026-11-29
and was rerun end to end against the live chains (Base Sepolia and
Reactive Lasna). Exit code 0: every gated check passed and every
headline is identical to the first strengthened run of the same day
(recorded in VERIFY_RUN_2026-11-29.md). The pack itself was not
modified.

## What changed in the verifier

- **getCallbacks record validation corrected.** A returned Reactive
  callback record is the tuple (blockNumber, sender, callbackIndex,
  destinationChainId, destinationTxHash, err). The previous revision
  compared the sender field against the row's callback contract and
  accepted the destination transaction hash in any numeric field.
  The check now requires, for both the main loops and the fleet rows:
  sender equals the row's guardian, destinationChainId equals 84532,
  destinationTxHash equals the row's recorded callback transaction,
  and err is empty. The recipient contract continues to be validated
  independently against the Reactive block record
  (`rnk_getCallBackLogs`), which remains the gating check. The
  correction is latent in effect: all 1,011 getCallbacks queries
  still return empty arrays, so no reported result changed; the
  previous comparison would have failed genuine records had any
  been returned.
- **Fleet reactive validation completed.** Fleet rows now also
  require the reactive receipt's block number to equal the recorded
  reactiveBlock, and the Triggered event's kind to match the fleet
  trigger type. Fleet rows record no per-row type: the shared fleet
  event was a downward crash to the stop target (pack fleetEvent:
  2,008.72 to 1,800.00), so every fleet trigger must be a stop-loss
  trigger, and that is what is checked. All other fleet checks are
  unchanged.

## Output of the full R2 run, 2026-11-29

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

The getCallbacks coverage position is unchanged from the first run
note: empty results are reported as unavailable or not yet recorded
coverage, never as successful callback record verification, and
delivery of every callback is proven by its destination receipt and
by the network's block record check (1,011 of 1,011).
