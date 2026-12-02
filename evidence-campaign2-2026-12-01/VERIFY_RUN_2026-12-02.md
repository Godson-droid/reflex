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

## Addendum, 2 December 2026: strengthened audit rerun

The audit script was strengthened later on 2 December 2026 with two
assertions the run above did not carry, and then rerun in full.

- Batch completeness. After selecting the records for a requested range,
  the script asserts the selected count equals the expected count for
  that range, capped by the evidence file's total loop count. On a
  mismatch it fails loudly with a nonzero exit and a clear message,
  rather than printing a clean summary over a short slice.
- Callback kind match. Alongside the guardian Triggered kind check, the
  script now decodes the callback contract's `Executed` event from the
  callback receipt and asserts its indexed kind field matches the
  record's kindCode.

Rerun result, 2 December 2026, all 1,200 loops in six chunks of 200:
**1,200 of 1,200 clean**, every chunk 200 of 200, no failures. The
complete raw output of the rerun is preserved beside this record as
`audit-run-2026-12-02.txt`, and the strengthened script is the `audit.py`
in this folder. The script as it stood before strengthening is preserved
in the project working tree as `audit-original-2026-12-02.py`.
