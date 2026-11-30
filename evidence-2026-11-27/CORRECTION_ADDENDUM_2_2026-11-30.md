# Reflex correction addendum 2, 30 November 2026

## Purpose

On 30 November 2026 an external critical review of the Reflex submission
raised a final set of precision points: one about what the evidence
verifier's headline totals are actually computed from, and several about
the wording of specific demonstrations. Every claim in that review was
verified against the frozen records before anything changed, and each
one checked out. This addendum is the correction of record for that
final precision pass.

Everything here is additive or a wording correction in documentation.
The deployed contracts, the campaign evidence data, the original
verifier `verify-pack.py`, the first correction addendum of
30 November 2026, the completeness scan report and the reproduction
record are all unchanged; the preservation hashes are stated at the end
of this addendum.

## 1. A strengthened receipt totals verifier

The first addendum corrected the description of the original verifier:
it checks every row against its chain receipt and then sums the pack
values of the rows that passed. The review's point was that the
stronger statement, totals computed from the receipts themselves,
should be made true rather than merely described accurately. That is
now done, as a new tool alongside the original rather than a change to
it.

New file: `verify-receipt-totals.py`, in this folder. For every loop
row and every fleet row in `evidence-pack.json` it fetches the callback
transaction receipt on Base Sepolia, finds the `Executed` event emitted
by the row's callback contract (the main callback for loop rows, the
position's own callback for fleet rows), and decodes `amountIn` and
`amountOut` as integers in token base units. The decoded integers are
accumulated for loops, for the fleet and combined, giving receipt
derived totals that owe nothing to the pack's own fields. The pack
totals are computed independently from the pack fields using exact
decimal arithmetic over the stored values, with no binary float
accumulation. Both sets of totals and their exact differences are
printed.

The reconciliation policy, stated in the tool in advance and applied
as written: the receipt derived WETH totals must equal the pack WETH
totals exactly, in integer base units; the receipt derived USDC totals
must agree with the pack USDC totals to within 0.01 USDC in total (the
pack's stored per row values are decimal renderings of the integer
receipt amounts, so a small aggregate rendering difference is expected
and tolerated up to one cent in total). Every row must yield exactly
one `Executed` event from its callback contract in a successful
callback receipt. Exit code 0 means the policy held for loops, fleet
and combined.

Run on 30 November 2026 against the live chain: exit code 0, all
1,000 loop rows and all 11 fleet rows checked, no row errors.

Receipt derived totals and exact differences:

- Loops. WETH: receipts 10,000 (10000000000000000000000 base units),
  pack 10,000, difference exactly 0. USDC: receipts
  27,271,144.944368302186830204 (27271144944368302186830204 base
  units), pack 27,271,144.944367867152, difference
  +0.000000435034830204 USDC (435034830204 base units).
- Fleet. WETH: receipts 110 (110000000000000000000 base units), pack
  110, difference exactly 0. USDC: receipts
  116,640.358550971965300605 (116640358550971965300605 base units),
  pack 116,640.358550971968, difference −0.000000000002699395 USDC
  (−2699395 base units).
- Combined. WETH: receipts 10,110, pack 10,110, difference exactly 0.
  USDC: receipts 27,387,785.302919274152130809, pack
  27,387,785.302918839120, difference +0.000000435032130809 USDC. At
  the two decimal precision of the published headline figures, both
  sets read 27,387,785.30 USDC.

The nonzero USDC differences are rendering residue from how the pack's
decimal values were originally produced from the integer receipt
amounts; the largest is under half a millionth of a cent in total
across 1,000 executions. The headline totals now stand on both
computations: the sums of the validated pack values, and the sums of
the amounts decoded from the receipts themselves.

## 2. The chaos batch description

Original wording, on the demo site and in the submission page's chaos
batch paragraph: "Twice, the guardian fired entirely on its own, with
no driver running, when a noise trade crossed the band: loop 309 and
loop 322."

The verified facts, from the pack records and the run reports:

- Loop 309: the driver transferred 15.9076 WETH into the pair, but its
  intended swap failed during gas estimation and was never broadcast,
  and the driver then exited. A subsequent noise swap interacted with
  the stranded WETH, produced the below floor price and triggered the
  guardian. A genuine reactive execution, but not a clean noise only
  autonomous trigger.
- Loop 322: the clean autonomous case. No driver was running when the
  noise swap produced its Sync and the guardian executed. The pool was
  already below the 2700 stop floor after loop 321, so the noise swap
  fired the guardian while the condition remained true rather than
  newly crossing the threshold.

Replacement wording, now on both surfaces: "Loop 322 is the clean
case: with no driver running, a noise swap produced a Sync while the
pool was still below the stop floor after loop 321, and the rearmed
guardian fired and sold entirely on its own. Loop 309 fired with the
driver already gone, but its price move involved 15.9076 WETH the
driver had transferred into the pair moments earlier, when its own
trigger swap failed at gas estimation and was never broadcast." The
sentence that followed it, recording that both sales were reconstructed
from chain receipts afterwards and verified like every other loop, is
unchanged and remains accurate for both records.

Surfaces corrected: the demo site (published with this pass) and the
submission page on DoraHacks (corrected separately, with the same
replacement wording).

## 3. The recovery abort precondition

The recovery abort demonstration record in this folder's README
described the trigger swap only by the price it printed. The passage
now states the precondition as well: the pair was already resting
below the stop floor before the trigger swap, at an implied price of
1988.5632, and the trigger swap produced the Sync at 1969.1142 while
the price was already below the floor. The demonstration is therefore
described as what it was: a controlled demonstration of callback time
price rechecking, in which the pre staged recovery restored the price
to 3000 three blocks after the trigger and the callback, arriving six
blocks after the trigger, emitted `ExecutionAborted` and sold nothing.
It is not presented as a fresh threshold crossing test. No other part
of that section changed, and the underlying attempt record in
`abort-attempt-2026-11-30/` is untouched.

## 4. Latency, timestamp derived figures

The submission page now states the timestamp derived latency figures
alongside the block count figures it already carried: a median elapsed
time of 1 second from origin block to callback block across the 1,000
loops, a range of 0 to 3 seconds at one second timestamp granularity,
and a fleet median of 3 seconds, against the median span of 6 Base
blocks (approximately 1.2 seconds at the nominal 200 millisecond block
time). The figures are sourced from the verifier run reports of
29 November 2026 (`VERIFY_RUN_2026-11-29.md` and
`VERIFY_RUN_2026-11-29_R2.md`), which record the origin and callback
block timestamps the original verifier fetches. Nothing here claims
finer than one second precision: block timestamps carry one second
granularity, and the page says so.

## 5. Preservation

Unchanged by this pass, verified by hash after it:

- `verify-pack.py`: byte for byte identical before and after this
  pass. SHA-256
  f2465912de767aeaac18d26aee8ea81dc140aff6ed015aa0cff71262a6a59670
  (git blob a2e9bc923b0d6b2ef22396d9897d42dcd131f6b3), the same value
  it held at commit f1f7c44bc422f50ab75a914d43999a74104b138a.
- `evidence-pack.json`: unchanged. SHA-256
  db1151108363d965fe6cc6bdeae3e2488f0e27fe59d195d39ed3e1e9712ceacc
  (git blob 385203484278f17d80e84d53c4975e70e89ba085).
- The deployed contracts and their sources: unchanged. No contract
  file is touched by this pass.
- `CORRECTION_ADDENDUM_2026-11-30.md` (the first addendum),
  `COMPLETENESS_SCAN_2026-11-30.md` and the reproduction record of
  30 November 2026: unchanged.

What this pass changed, in full: one new verifier file
(`verify-receipt-totals.py`), one passage in this folder's README (the
recovery abort precondition), the chaos batch sentence on the demo
site and the submission page, the latency passage on the submission
page, and this addendum.
