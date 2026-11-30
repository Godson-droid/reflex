# Reflex Live Recovery Abort Attempt — 2026-11-30

## Outcome: SUCCESS — clean abort

The callback rechecked live reserves, found the price back inside the band, and emitted
`ExecutionAborted` with the recorded reason **"price back inside the band"**. No `Executed`
event was emitted, the protected 10 WETH was **not** sold, and the guardian was left
**Triggered**, exactly the gated experiment's success definition. This was the single
approved attempt, run under the conditions of `ABORT_PREFLIGHT_2026-11-30.md` with no
condition changed and no retry.

Machine readable record: `record.json` (this directory). The attempt script is kept
with the local run records. This is a separately identifiable evidence addition,
published alongside the campaign pack after the fact; the campaign evidence pack
itself is unchanged.

**Contracts (unchanged):**
- ReflexPair (Base Sepolia 84532): `0x1bC9aB7D74f12897A44717B9497478e2b01CE2D6`
- ReflexCallback (Base Sepolia 84532): `0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0`
- ReflexGuardian (Reactive Lasna 5318007): `0x057A04Ad09c9A1fD83088F9863E81b181f8a4D9A`
- Owner EOA: `0xfe332e01162D5408211DAAC305254E2456e5e437`

## Design

Unlike the two prior failed attempts (detect then recover, 17–57 blocks), this attempt
pre staged the recovery: all four owner transactions were pre computed and broadcast as
one nonce ordered burst (nonces 3166–3169, sent 2026-11-30T07:28:51Z), so the recovery
did not depend on observing anything. The recovery input was solved deterministically
against the post trigger reserves using the pair's 0.3% fee constant product math (the
campaign driver's `solveIn` method), targeting 3000 — the same recovery target both
prior attempts used, mid band. The recovery input was not transferred into the pair
before the trigger leg.

## Mandatory fresh re read (immediately before the burst)

Taken at Base block 65,509,315 / Lasna block 9,598,802. All four gates passed:

| Gate | Required | Read | Pass |
|---|---|---|---|
| Guardian state | 1 (Armed) | 1 (Armed) | yes |
| Callback status | 0 (Armed) | 0 (Armed) | yes |
| Pair reserves | 202.6842139 WETH / 403,050.3614898 USDC | identical, to the wei | yes |
| Guardian lREACT balance | 0.5995221 | 0.5995221 | yes |

Resting implied price at the re read: **1988.5632** (below the 2700 stop floor, as at
preflight). Owner at the re read: 797.3157861 WETH, 596,949.6385102 USDC,
0.0185668 Base ETH; WETH allowance to the callback 320.

## The sequence

| # | Transaction | Hash | Block | Gas used |
|---|---|---|---|---|
| 1 | Trigger transfer: 1 WETH → pair | `0xaa6f5f9dc04a0b490140b2b1b3022462374a115ffe7daa24a480ca0d5fcb964a` | 65,509,319 | 34,589 |
| 2 | Trigger swap: 1 WETH → 1,972.892849 USDC (origin) | `0x80ea0d2c483781549cc6d6fa843c9c8c6d8d9ffc2dbc632874ab4df0532ba307` | 65,509,321 | 55,251 |
| 3 | Recovery transfer: 94,118.723200 USDC → pair | `0xfb4db165f84fb2c24a7178ba6eeb9bdf96bc25ef7c4987051120e3dce136a8a3` | 65,509,322 | 34,637 |
| 4 | Recovery swap: 94,118.723200 USDC → 38.618817 WETH | `0x561ebd492a3678214ed1ead2a1aac0a40bd7c77a6c8df3f76689e4f6cc1c1668` | 65,509,324 | 55,251 |
| 5 | Reactive transaction (Lasna): guardian `Triggered` kind 1 @ 1969.114155 | `0xa766648e07634aabb6e9fefc372ca7bbbf08b0e3d3e23e05111056076a990f1e` | Lasna 9,598,805 | — |
| 6 | Callback delivery (Base): `ExecutionAborted` | `0x2d8f03b4d66f165fe1524c95fa620e16c9f96db4ff359a93a34c2b75555d8674` | 65,509,327 | 86,483 |

All four owner receipts have status 1. The recovery swap was mined at origin+3; the
callback arrived at origin+6 — the campaign's median latency, and never below 3 blocks
in 1,000 campaign firings — so the recheck necessarily read already recovered reserves.

One precision on the trigger: the pair was already resting below the stop floor
before the burst, at an implied price of 1988.5632 against the 2700 floor, so the
trigger swap did not carry the price across the floor from above; it produced the
Sync, at 1969.1142, that the guardian observed while the price was already below
the floor.

## Reserves and price timeline

| Point | Reserves (WETH / USDC) | Implied price |
|---|---|---|
| Before (re read) | 202.6842139 / 403,050.3614898 | 1988.5632 |
| After trigger (block 65,509,321) | 203.6842139 / 401,077.4686404 | 1969.1142 |
| After recovery (block 65,509,324) | 165.0653973 / 495,196.1918401 | 3000.0000 |
| Block before callback (65,509,326) | 165.0653973 / 495,196.1918401 | 3000.0000 |
| Callback block (65,509,327) | 165.0653973 / 495,196.1918401 | 3000.0000 |

The reserves are identical across the callback block: the callback itself moved nothing.

## Outcome evidence

- **Abort event:** `ExecutionAborted(kind=1, currentPrice=3000.0000, reason="price back
  inside the band")` in the delivery transaction `0x2d8f03b4…55d8674`, block 65,509,327,
  receipt status 1. It is the only log the callback contract emitted in that receipt.
- **No execution:** no `Executed` event anywhere in the observation window; the
  callback's `lastExecution` still records loop 1,000 (2026-11-27, stop loss at 2200,
  20,854.910857 USDC out) — unchanged by this experiment.
- **Protected WETH unsold:** the owner's WETH allowance to the callback is 320 before
  and 320 after — the callback pulled nothing.
- **Guardian left triggered:** guardian state 2 (Triggered) after; callback status 0
  (Armed) after, per the design (an abort leaves the callback armed; the owner must
  rearm the guardian).
- **Balance reconciliation (owner):** WETH Δ = −1 (trigger in) + 38.618817 (recovery
  out) = **+37.618817**, matching the read delta exactly. USDC Δ = +1,972.892849
  (trigger out) − 94,118.723200 (recovery in) = **−92,145.830351**, matching exactly.
  Both deltas are fully explained by the two owner swaps alone.
- **Costs:** guardian lREACT 0.5995221 → 0.5733745, spent **0.0261476 lREACT** (the
  campaign's measured per firing delivery cost was ~0.0264). Owner Base ETH spent
  0.00000228 on the four burst transactions' gas.

## Final states (Base block 65,509,355 / Lasna block 9,598,810)

- Guardian: state 2 (Triggered), balance 0.5733745 lREACT.
- Callback: status 0 (Armed), `lastExecution` unchanged (loop 1,000).
- Pair: 165.0653973 WETH / 495,196.1918401 USDC, implied price 3000.0000.
- Owner: 834.9346027 WETH, 504,803.8081599 USDC, 0.0185645 Base ETH.

No restoration was performed as part of this attempt: the guardian remains Triggered,
which is the honest post abort state and part of the success evidence. Rearming the
guardian (~0.0033126 lREACT of owner Lasna gas, per the campaign measurement) is a
separate, later decision.

## Process note

The first invocation of the attempt script halted on a local variable name error in
the planning stage — after the precondition gates had passed but **before any
transaction was signed or sent**. The bug was fixed and the script run once more; that
run performed its own fresh re read and all four gates passed again on the values
above before the burst was sent. The on chain experiment itself was executed exactly
once, under unchanged conditions.
