# Campaign two: receipt verification run, 2 December 2026

## Method

Receipt level audit of every recorded loop in this folder's `evidence.json`
against the chain records on Base Sepolia and Reactive Lasna, run with the
same audit tool that closed the first campaign's audit gap (a copy sits in
this folder as `audit.py`). For each loop the audit fetches the three
transaction receipts and checks all of the following:

- The origin swap succeeded, in the recorded Base Sepolia block, and its
  receipt carries the pair's Sync event.
- The reactive transaction succeeded, in the recorded Lasna block, and its
  receipt carries the guardian's Triggered event with the recorded kind
  and the recorded origin transaction hash.
- The callback transaction succeeded, in the recorded Base Sepolia block,
  and its receipt carries the callback's Executed event with exactly
  10 WETH in and an amount out within 0.01 USDC of the recorded value.
- The recorded latency in Base blocks equals the callback block minus the
  origin block.

## Scope and result

Scope: all 1,200 loops of the second campaign, audited in six chunks of
200 on 2 December 2026.

| Loops | Result |
|---|---|
| 1 to 200 | 200 of 200 clean |
| 201 to 400 | 200 of 200 clean |
| 401 to 600 | 200 of 200 clean |
| 601 to 800 | 200 of 200 clean |
| 801 to 1000 | 200 of 200 clean |
| 1001 to 1200 | 200 of 200 clean |

Total: **1,200 of 1,200 clean.** No loop failed any check; there were no
exceptions to report. The second campaign's published record now carries
the same receipt level verification as the first campaign's.
