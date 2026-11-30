# Reflex Recovery Abort Experiment — Read-Only Preflight

**Date:** 2026-11-30 (reads taken at Base Sepolia block 65,504,600 / Lasna block 9,597,938)
**Scope:** Read-only. Only `eth_call`, `eth_getBalance` and `eth_blockNumber` were used, via
plain HTTPS JSON-RPC (`https://sepolia.base.org`, `https://lasna-rpc.rnk.dev/`).
No transaction was signed or sent. Nothing was modified.

**Contracts (unchanged):**
- ReflexPair (Base Sepolia 84532): `0x1bC9aB7D74f12897A44717B9497478e2b01CE2D6`
- ReflexCallback (Base Sepolia 84532): `0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0`
- ReflexGuardian (Reactive Lasna 5318007): `0x057A04Ad09c9A1fD83088F9863E81b181f8a4D9A`
- Owner EOA (from `LOOP_RUN_2026-11-27_PART2.md`): `0xfe332e01162D5408211DAAC305254E2456e5e437`

**How values were read:** public getters from the deployed contracts' own ABIs
(`state()`, `status()`, `stopLossPrice()`, `getReserves()`, `balanceOf()`, `allowance()`, …),
decoded from raw `eth_call` returns. Function selectors were computed locally and verified
against known ERC-20 selectors before use. Campaign comparison figures come from
`LOOP_RUN_2026-11-27.md`, `LOOP_RUN_2026-11-27_PART2.md` and
`evidence-2026-11-27/evidence-pack.json`.

---

## 1. Guardian state (Reactive Lasna)

| Field | Raw on-chain value | Decoded |
|---|---|---|
| `state()` | `0x…01` | **1 = Armed** (0 Unconfigured, 1 Armed, 2 Triggered) |
| `owner()` | `0xfe332e…e5e437` | matches the campaign owner EOA |
| `originChainId()` / `destinationChainId()` | 84532 / 84532 | Base Sepolia both sides |
| `pair()` | `0x1bC9aB…1CE2D6` | the ReflexPair above |
| `callbackContract()` | `0x7858F9…d009d0` | the ReflexCallback above |
| `sellToken0()` | true | sells token0 (WETH) |
| `stopLossPrice()` | 2700 × 10¹⁸ | **2700** |
| `takeProfitPrice()` | 3300 × 10¹⁸ | **3300** |
| `lastPrice()` / `lastTriggerPrice()` | 22000000009418793881982 (×10⁻¹⁸) | 2200.0000009 (loop 1,000's trigger) |
| `lastTriggerKind()` | 1 | stop-loss |
| lREACT balance (`eth_getBalance`) | 599,522,100,000,000,000 wei | **0.5995221 lREACT** |
| `debt()` | eth_call reverted | no debt figure is exposed via a `debt()` getter on the deployed contract (the source exposes `coverDebt()` only). Indirect indicators are clean: balance is positive, state is Armed (not suspended), and the campaign record states the guardian never entered debt. Recorded as *not directly readable*, not assumed. |

**Fee sufficiency.** Measured campaign consumption (run record, "consistent all day"):
~**0.0264 lREACT per firing** from the guardian's balance (the Reactive callback delivery),
plus ~0.0033 lREACT of owner Lasna gas when a guardian rearm is needed.
One more trigger + callback delivery therefore costs ≈ 0.0264 lREACT from the guardian,
≈ 0.053 with a 2× safety margin. The guardian's 0.5995221 lREACT covers that **~22× over**
at the measured rate (~11× at 2× margin). The owner's Lasna balance is
636,904,909,998,752,164 wei = **0.63690491 lREACT**, ample for the ~0.0033126 lREACT
post-experiment guardian rearm (the exact per-rearm gas measured in the campaign).

## 2. Callback state (Base Sepolia)

| Field | Raw on-chain value | Decoded |
|---|---|---|
| `status()` | `0x…00` | **0 = Armed** (0 Armed, 1 Executed, 2 Disarmed) |
| `owner()` | `0xfe332e…e5e437` | the owner EOA |
| `pair()` | `0x1bC9aB…1CE2D6` | the ReflexPair above |
| `sellToken0()` | true | sells token0 (WETH) |
| `amount()` | 10 × 10¹⁸ | **10 WETH** |
| `stopLossPrice()` / `takeProfitPrice()` | 2700 × 10¹⁸ / 3300 × 10¹⁸ | **2700 / 3300** |
| `lastExecution()` | kind 1, observed 2200.0000009, executed 2200.0000009, in 10 WETH, out 20,854.910857 USDC, ts 1795791591 | loop 1,000 (2026-11-27 14:59:51 UTC), a stop-loss |
| ETH balance (`eth_getBalance`) | 8,672,314,122,034,544 wei | **0.0086723 ETH** held toward proxy delivery billing (was 0.00956 at the part-1 freeze, 0.00867 at part-2 end — deliveries draw it down only slowly) |
| `debt()` | eth_call reverted | same note as the guardian: not exposed via that getter |

The callback's authorised guardian is an immutable fixed at construction and is not exposed
via a getter I probed; the wiring is nevertheless proven on chain — this callback's
`lastExecution` was produced by this guardian's firing, as were all 1,000 verified campaign
executions through this exact contract pair.

## 3. Owner position (Base Sepolia)

Pair tokens, read from the pair itself: `token0()` = `0x057a04ad09c9a1fd83088f9863e81b181f8a4d9a`
(`symbol()` = "WETH", 18 decimals), `token1()` = `0xa37786bddda4fa1039291a25cc9043669fb42dfd`
(`symbol()` = "USDC", 18 decimals). Note: the mock WETH token's address string is identical
to the Lasna guardian's — a cross-chain deployer-nonce coincidence (same deployer EOA);
they are different contracts on different chains, and the token reading is confirmed by its
symbol, by the owner's balance, and by the allowance below matching the campaign records exactly.

| Item | Raw on-chain value | Decoded |
|---|---|---|
| WETH `balanceOf(owner)` | 797,315,786,121,686,808,347 wei | **797.3157861 WETH** |
| USDC `balanceOf(owner)` | 596,949,638,510,220,133,983,714 wei | **596,949.6385102 USDC** |
| WETH `allowance(owner, callback)` | 320 × 10¹⁸ | **320 WETH** |
| USDC `allowance(owner, callback)` | 0 | 0 (not needed; the callback only pulls the sold token, WETH) |
| Owner Base ETH (`eth_getBalance`) | 18,566,758,278,238,427 wei | **0.0185668 ETH** |

On the brief's "560 WETH remained": 560 WETH was the **part-1** freeze figure. Part 2 then
approved 7,000 WETH for the remaining run and ended at **320 WETH**, which is exactly what
the chain shows today. 320 WETH is 32× the 10 WETH the callback would pull if the
experiment's race were lost and it executed — the allowance is not a constraint.

## 4. Pair state

`getReserves()` raw: reserve0 = 202,684,213,878,313,191,653 wei,
reserve1 = 403,050,361,489,779,866,016,286 wei.

- **Reserves: 202.6842139 WETH / 403,050.3614898 USDC** (identical to the part-2 final
  snapshot — the pair has not been touched since the campaign ended).
- **Implied price (reserve1 / reserve0, the PriceMath spot price for sellToken0): 1988.5632 USDC per WETH.**
- **Position vs band: BELOW the 2700 stop floor**, by ~711 points. The price never returned
  inside the band after the campaign's final loops.

This is the single most important preflight fact: **the band is already breached at rest.**
Because the guardian is Armed, the *first* `Sync` event the pair emits — from any swap,
mint, burn or `sync()` call — will fire a stop-loss. No price-moving "trigger swap" is
needed to create a breach; a nominal one (e.g. selling 1 WETH → price 1,969.11) serves as
the trigger, and keeping it small keeps the subsequent recovery cheaper.

## 5. Configuration match

Guardian and callback agree with each other and with the campaign configuration on every
comparable field:

| Parameter | Guardian (Lasna) | Callback (Base) | Campaign |
|---|---|---|---|
| Pair | `0x1bC9…D2D6` | `0x1bC9…D2D6` | same |
| Counterpart | callbackContract = `0x7858…09d0` | (immutable guardian authorisation; proven by 1,000 executions) | same |
| sellToken0 | true | true | true |
| Stop floor | 2700 | 2700 | 2700 |
| Take-profit ceiling | 3300 | 3300 | 3300 |
| Amount | (n/a — guardian does not hold the amount) | 10 WETH | 10 WETH |
| Owner | `0xfe332e…e5e437` | `0xfe332e…e5e437` | same |

No parameter drift since the campaign. Both contracts rest **Armed** — exactly the
"Armed and Watching" resting state recorded at the end of part 2.

## 6. Feasibility of the specified sequence

**Sequence as specified:** rearm if needed → one trigger swap breaching the band →
immediately (next block or two) a pre-staged recovery swap returning the price inside the
band → the callback (median 6 Base blocks in the campaign) rechecks live reserves, sees the
recovered price, and aborts (`ExecutionAborted`, reason "price back inside the band"),
leaving the protected WETH unsold.

**State changes needed before the sequence can start: NONE.** Both contracts are already
Armed with the campaign configuration (finding 5). No rearm transaction, no top-up, and no
allowance change is required. (All of those would be transactions and are out of scope for
this preflight; they are simply not needed.) Post-experiment restoration, for the record:
after an abort the guardian sits Triggered and the callback stays Armed, so restoring the
resting state needs one guardian `rearm()` on Lasna (~0.0033126 lREACT owner gas). If the
race is lost and the callback executes, restoration needs a callback `rearm(10 WETH, 2700,
3300)` on Base plus the guardian rearm.

**Trigger swap size.** The campaign used no fixed size: the driver solved the input from
live reserves for a chosen target price (`solveIn` in `driver.cjs`, binary search over the
0.3%-fee constant-product formula). From today's resting state the breach already exists,
so the trigger leg can be nominal — selling 1 WETH (→ 1,972.89 USDC out, price 1,969.11)
is sufficient and keeps the recovery leg minimal. The recovery leg, solved from current
reserves with the driver's own formula to the same target both prior attempts used (3000,
mid-band): **92,139.2145 USDC in → 37.6210 WETH out** (to 2800 instead: 75,327.6827 USDC
in → 31.8349 WETH out). If a trigger sell is fired first, the recovery must be re-solved
against the post-trigger reserves — which are deterministic given the trigger size, so the
whole sequence can be pre-computed. The owner holds 596,949.64 USDC and 797.32 WETH:
both legs are covered many times over.

**Why this design differs from the two failed attempts.** Both recorded attempts
(2026-11-16 and the 2026-11-27 retry, `abort-proofs.json`) used a *detect-then-recover*
path: wait to observe the guardian's trigger on Lasna (1,241 ms in the retry), then send
transfer + swap. End-to-end that took 17 blocks minimum (57 in the first attempt) against a
5–6 block callback. The pre-staged design removes detection from the path entirely: the
recovery transactions are the owner's own, with consecutive nonces, broadcast in the same
burst as the trigger — they do not depend on observing anything.

**Timing analysis (from the evidence pack's 1,000 `latencyBlocks` values, cross-checked
against origin/callback block numbers):**

| Callback latency (blocks) | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 12 | 14 | 17 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Loops | 82 | 180 | 182 | 156 | 188 | 168 | 31 | 10 | 1 | 1 | 1 |

Median 6, **minimum 3, never below 3 in 1,000 firings**. Consequences:

- If the recovery **swap** is mined at trigger+1 or trigger+2, the callback — which in
  1,000 of 1,000 observations arrived at trigger+3 or later — necessarily rechecks
  already-recovered reserves and aborts. On campaign statistics this is not a race at all;
  it is a certainty conditional only on the recovery swap's inclusion block.
- The whole sequence is four owner transactions (each swap on this pair is
  transfer-then-`swap`): trigger transfer, trigger swap, recovery transfer, recovery swap.
  Consecutive nonces from one account cannot be reordered across blocks, and the recovery
  input must **not** be pre-transferred into the pair before the trigger swap: the pair
  settles swaps from actual balances, so a pre-sent recovery input would be absorbed into
  the trigger swap's reserve update and its `Sync` might no longer show a breach. The four
  transactions must go out as one ordered burst.
- **Residual risk:** if the recovery swap slips to the same block as a fastest-case
  (3-block, 8.2% of firings) callback, intra-block ordering against the Reactive proxy's
  transaction is outside the owner's control; if it slips later, the callback executes a
  normal 10 WETH stop-loss sale. That failure mode is benign and precedented — it is
  exactly what happened in both prior attempts, it changes no published claim, and it
  costs ~0.0297 lREACT all-in. A second, smaller caveat: a bare transfer landing in the
  pair one block ahead of its swap does not move `getReserves()` (reserves update only on
  swap/mint/sync), so a callback arriving in that gap still sees the breached price —
  the recovery is only "in" once its **swap** is mined.
- **Operational fragility to respect:** the guardian is Armed *now* and the resting price
  is out of band, so any pair activity by anyone (a swap, or even a permissionless
  `sync()` call) before the experiment would fire the guardian outside the experiment's
  controlled sequence. State must be re-read immediately before the run, and the pair
  left untouched in between. Nothing in the campaign infrastructure trades on this pair
  autonomously, so the risk is external only.

**Expected success evidence (for the experiment's own acceptance check):** an
`ExecutionAborted` event from the callback (kind 1, currentPrice ≈ the recovered price,
reason "price back inside the band"), no `Executed` event, owner's WETH balance and the
320 WETH allowance unchanged by the callback, guardian state 2 (Triggered) afterwards,
callback status still 0 (Armed).

---

## Verdict: FEASIBLE WITH CONDITIONS

The experiment can be run on the existing deployment exactly as gated, and it is in a
better starting position than the brief assumed: no rearming, top-up or allowance
transaction is needed at all, fees are covered ~22×, and the campaign's own latency floor
(3 blocks minimum across 1,000 firings) means a pre-staged recovery swap mined within two
blocks of the trigger makes the abort a statistical certainty rather than a race.
Conditions: (1) the four transactions are pre-computed (recovery re-solved against
post-trigger reserves) and broadcast as one nonce-ordered burst — no detect-and-react
step, and no pre-transfer of the recovery input; (2) contract and pair state is re-read
immediately before the run and the pair is touched by no one in between, because the
armed guardian will fire on the first `Sync` of any kind at the current out-of-band
resting price; (3) the operator accepts the residual failure mode — a recovery swap
that slips to the callback's block or beyond produces an ordinary executed stop-loss
(the outcome of both prior attempts), not an abort, at a cost of ~0.0297 lREACT.

*Reads that could not be completed: the contracts expose no `debt()` getter (eth_call
reverts on both), so no direct debt figure exists to report; all other requested values
were read successfully on the first route and are internally consistent with the
campaign's final snapshot.*
