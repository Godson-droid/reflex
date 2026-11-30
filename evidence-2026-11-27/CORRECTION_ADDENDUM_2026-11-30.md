# Reflex correction addendum, 30 November 2026

## Purpose

On 30 November 2026 an adversarial desk review of the frozen Reflex
documentation raised seven findings about the precision of the project's
claims. Each finding was then verified against the frozen sources before
any wording changed. This addendum is the correction of record. It lists
each finding in short form, quotes the original wording it replaces, and
states the treatment applied. It also publishes the independent event
enumerations that now carry the campaign completeness claim.

Nothing in this addendum alters the deployed contracts, the campaign
evidence data, or the submitted video. The corrections are claim wording
in documentation and in the verifier's descriptive text. The scans are
new read only evidence, added as new files. The originals are preserved:
the campaign evidence is byte identical to the frozen head
`45948e3b6a2bf6e5b1847c92ee15a06f59863597`, the original verifier outputs
stand unchanged in `VERIFY_RUN_2026-11-29.md` and
`VERIFY_RUN_2026-11-29_R2.md`, and the reproduction record of
30 November 2026 is unchanged, including the verifier output it quotes
in the original wording.

## The seven findings and their treatment

### 1. Receipt derived totals

Original wording, in the verifier's docstring: "Recomputes the headline
totals of evidence-pack.json directly from chain receipts"; in its
printed output: "loop totals recomputed from receipts"; in the main
README: the verifier "recomputes every row from the chain receipts"; in
this folder's README: "Recomputes the headline totals from chain
receipts".

What the code does: it checks each row against its chain receipts. The
Executed amount in must equal exactly 10 WETH, and the amount out must
sit within 0.01 USDC of the recorded value. It then sums the pack values
of the rows that passed. The totals are therefore sums of validated pack
values, not sums of amounts decoded independently from the receipts.

Treatment: the verifier's docstring and printed lines are corrected to
say exactly that, as a wording only change proven below. Both READMEs
now describe the method the same way.

### 2. The completeness framing of 1,011 of 1,011

Original wording, in the Gate 3 review package: the figure of 1,011 of
1,011 "is the anchor for the claim that the pack omits no execution".

What the check does: for each recorded row, it finds that row's callback
request in the Reactive block records. That is per row confirmation of
the recorded requests. It does not enumerate what the contracts emitted,
so on its own it cannot exclude an unrecorded execution.

Treatment: the figure is now described everywhere as per row callback
request confirmation. Completeness is carried instead by three
independent event enumerations, summarised in the next section and
published in full in `COMPLETENESS_SCAN_2026-11-30.md` in this
directory.

### 3. Band mismatch

Original wording, in a comment in the callback source: the guardian's
"band must match this one, or executions will abort on the kind check";
in the guardian's header comment: the thresholds on the two sides "must
agree"; the Gate 3 package relayed the callback comment as a point of
fact.

What the code does: the callback re derives the price at execution time
and compares the fresh classification against the delivered trigger
kind. It never reads or compares the guardian's configured floor and
ceiling against its own. Mismatched bands whose classifications agree at
the delivered price still execute.

Treatment: the package now presents the two source comments as imprecise
and states the narrower property. The README's operating statement, that
the owner rearms both contracts with a matching band, stands as an
operating requirement. The source comments themselves are not edited;
see the note at the end of this addendum.

### 4. V2 style compatibility

Original wording, in the main README: "Watches any V2-style pair — the
Sync signal is the interface", and "A compatible V2 style pair that
emits the standard Sync signal can be watched by deploying a guardian
pointed at it", with no qualifications stated.

What the implementation assumes: the price derivation reads the raw
reserves and scales by 1e18, with no decimal adjustment, which is
correct as deployed because both tokens on the reference pair use 18
decimals; a pair whose tokens use different decimals from each other
needs the scaling adapted. The swap output math assumes the 0.3 percent
fee model. The callback's token pull assumes standard transfer
behaviour, so fee on transfer and rebasing tokens are outside the
design.

Treatment: the README section and the Gate 3 package now state those
three assumptions alongside the compatibility claim.

### 5. The web fallback state

The repository carries an earlier web application under `web/` that is
not the published demo build. In that source, when its RPC reads fail,
the fallback presents the pre abort snapshot: guardian status watching
and price 2799.24. That is not the post abort state.

What was checked: the published demo build was read directly on
30 November 2026. Its recorded state is price 3000 with the label
Triggered, rendered as last recorded, and its read failure path reads
"last recorded · live read unavailable". The stale figures appear zero
times in the published build.

Treatment: disclosed here and in the Gate 3 package, so the reviewer can
judge whether the unpublished source should be corrected or removed.
The published build needed no change.

### 6. Manipulated triggers

Original wording, in the main README: the callback recheck is
"protection against stale or manipulated triggers".

What the code does: the recheck reads the pair's instantaneous reserves
and nothing else. It refuses a trigger whose condition has gone away or
whose classification has changed by execution time. A price that has
been moved and held at a level that still classifies as the delivered
kind at execution time will execute; there is no second price source,
no time weighted check and no minimum output bound in this path.

Treatment: the README now claims protection against stale triggers and
against triggers whose classification has changed by execution time.
The Gate 3 package asks the reviewer to judge that narrower claim and
names the uncovered case.

### 7. One shot execution wording

Original wording, in the Gate 3 package: "Each arming authorises
exactly one protective execution."

What the code does: each guardian arming produces at most one callback
request. The delivery can execute the sale, abort cleanly with a
recorded reason, be skipped, or revert.

Treatment: the package now reads "at most one protective attempt" per
guardian arming, with the possible outcomes stated.

## Independent completeness scans

Three read only event enumerations, run from the deployed callback
contracts by address and event topic rather than from pack rows, now
cover every recorded execution. Events enumerated: `Executed`,
`ExecutionAborted` and `ExecutionSkipped` on Base Sepolia.

Part 2, loops 333 to 1000, was enumerated during the campaign run
itself and is preserved, not redone: exactly 668 Executed events over
Base blocks 64,273,186 to 64,348,615, backed by an allowance
conservation check (7,000 WETH approved for part 2, 320 WETH standing
at the end, consumption of exactly 6,680 WETH, which is 668 times
10 WETH). Recorded in `LOOP_RUN_2026-11-27_PART2.md`.

Part 1, loops 1 to 332, scanned 30 November 2026 on the main callback
`0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0`, over the continuous window
of Base blocks 59,019,451 to 64,267,276: exactly 332 Executed events,
0 ExecutionAborted, 0 ExecutionSkipped. The kind split, 167 of kind 1
and 165 of kind 2, matches the pack kind for kind. All 332 events
reconciled to pack rows by transaction hash, block, kind and amounts,
with none missing, none unexpected and no duplicates. Summed from the
decoded events alone: 3,320 WETH in and 8,901,561.292134129 USDC out,
against pack subtotals of 3,320 WETH and 8,901,561.292133695 USDC, an
agreement to the pack's own stored precision and to 8,901,561.29 USDC
at the two decimal precision the campaign reports. Scan exit code 0.

The fleet, scanned 30 November 2026 on the 11 fleet callback contracts,
over Base blocks 64,265,083 to 64,269,102: exactly 11 Executed events,
0 aborted, 0 skipped, one per fleet guardian, all of kind 1. All 11
reconciled to their pack fleet rows by emitting contract, transaction
hash, block and amounts. Summed from the decoded events alone: 110 WETH
in and 116,640.35855097196 USDC out, against the pack fleet subtotal of
116,640.35855097197 USDC and the reported fleet figures of 11
executions, 110 WETH and 116,640.36 USDC. Scan exit code 0.

The loop 173 incident, established from the chain inside the Part 1
window: the trigger origin sits at block 64,240,013, and the callback
delivery transaction
`0xfea329733323d58a2a334966ca48729a8704f19e2b850c283a662657c4441f39`
at block 64,240,020 was fetched directly from both endpoints. Its
receipt status is success, and it carries exactly one log, a
`CallbackFailure` emitted by the callback proxy naming the callback
contract, and zero logs from the callback contract itself. The delivery
therefore reverted inside the callback call, on the zero allowance
token pull, the proxy caught it and recorded the failure, and no
Executed, ExecutionAborted or ExecutionSkipped event exists for the
attempt. That is exactly what the incident record states, and it is why
the attempt correctly appears in the pack as no loop at all.

Methodology limitations, disclosed rather than smoothed over. The
endpoint the project names for Base Sepolia, `https://sepolia.base.org`,
refuses log queries over a 200 block range (error code -32614, returned
as HTTP 413). The primary enumeration therefore ran on a second public
endpoint, `https://base-sepolia-rpc.publicnode.com`, in chunks of
50,000 blocks, and every campaign active window was then re enumerated
in full on the named endpoint at its 200 block limit: 569 chunks over
the Part 1 cluster windows and 42 chunks over the full fleet window.
The two event sets agreed exactly in every re enumerated window. The
idle gaps between the Part 1 activity clusters rest on the second
endpoint's enumeration alone. That endpoint also caps a call at 10
addresses, so the 11 fleet callbacks were queried in groups of 10 and
1, plus one single address pass per callback; two earlier fleet
attempts aborted on that cap before any data was taken, and the scan
report discloses them. The failure rule throughout was that any chunk
error aborts the scan and is recorded as incompleteness; no chunk
failed in either final scan, and both endpoints agreed on a live test
chunk before scanning. The scans inherit the honesty of two public RPC
services; their agreement on every event in the active windows is the
cross check applied. Full method, raw outputs and reconciliation detail
are in `COMPLETENESS_SCAN_2026-11-30.md`.

What the scans establish is narrow: over the stated windows, the
deployed callbacks emitted exactly the executions the pack records, and
the Part 1 and fleet subtotals are the sums of the actual event
amounts. They establish nothing about contract logic, authorisation,
state transitions or price derivation, and an execution that never
reached a callback contract emits nothing for a scan to find.

## The verifier wording change

The change to `verify-pack.py` is wording only. It touches the module
docstring's first paragraph and three printed lines: the two totals
lines and the callback confirmation line. No executable logic changed,
proven two ways. First, the unified diff of the change shows only
docstring and print text. Second, a normalised comparison that
tokenises both versions and removes every string literal, every f
string literal segment and every comment produces identical executable
token streams, 2,634 tokens in each version. The original file remains
retrievable from the repository history at the frozen head, and the
diff and the comparison output are held with the project's working
records and are available from the owner on request.

The corrected verifier was then run in full, with the same invocation
the clean clone reproduction used, `python3
evidence-2026-11-27/verify-pack.py evidence-2026-11-27/evidence-pack.json`,
on 30 November 2026. It exited with code 0 and produced the same
numeric results as every previous full run, in the corrected wording:

```
loops verified: 1000/1000
fleet positions verified: 11/11
loop totals, summed from the pack values validated above: 10000 WETH sold, 27,271,144.94 USDC
fleet totals, summed from the pack values validated above: 110 WETH sold, 116,640.36 USDC
combined: 10110 WETH sold, 27,387,785.30 USDC
recorded callback requests confirmed row by row in Reactive block records (rnk_getCallBackLogs): 1011/1011
getCallbacks records found: 0/1011 reactive transactions (empty means Lasna retained no record; delivery is proven by the destination receipts above)
median latency (loops): 6 Base blocks; median elapsed from block timestamps: 1 s (min 0 s, max 3 s, n=1000)
median elapsed from block timestamps (fleet): 3 s (n=11)
PACK VERIFIED: every row matches its chain receipts.
```

The full output of that run is held with the project's working records,
alongside the diff and the token comparison described above.

## Preservation statement

The deployed contracts and their sources are unchanged, including the
two imprecise comments discussed in Finding 3. `evidence-pack.json` and
every other campaign data file are byte identical to the frozen head;
the only files this publication adds or changes are this addendum, the
scan report, the two READMEs and the verifier's descriptive text, and
the whole tree was compared before and after to confirm exactly that.
The original campaign, its evidence and its records stand as they were.
The scans are new evidence dated 30 November 2026, not alterations to
the 27 November campaign.

## A note on the two source comments

Two comments in the frozen contract sources overstate the kind check
property: the callback's rearm documentation and the guardian's header
comment, both quoted in Finding 3. They are corrected by this addendum
rather than by editing the sources, because the sources in the
repository are the verified deployed code, and the record should show
what was actually deployed, comments included. Any reader who reaches
those comments should read Finding 3 alongside them.
