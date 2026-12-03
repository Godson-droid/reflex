# Reflex Continuous Guard — live proof, 2026-12-03

The continuous guard extension (design: `DESIGN.md`) was deployed fresh on
testnet and driven through two complete firings with a self re-arm between
them, using only ordinary market swaps from the owner wallet. No transaction
was sent to the guardian or the callback by anyone after deployment — the
re-arm between the firings happened inside the reactive contract's own
`react()`. The system was left standing watch at the end.

All figures below were read back from the chains; the machine-readable record
is `evidence.json` in this folder, and an independent re-read after the run
(`verify-record.json`, produced by `script/verify.cjs`) confirms the final
state and the sender of every Lasna transaction.

## Deployment (all new contracts; the submitted system is untouched)

| Contract | Chain | Address |
|---|---|---|
| MockERC20 "CWETH" (sell token) | Base Sepolia | `0x0cB8c01bb22bE632DafA4e5b30D31833A820d4e7` |
| MockERC20 "CUSDC" | Base Sepolia | `0xF88B65417a7d7ECfb343C41B9765e3637A440F36` |
| ReflexPair (fresh) | Base Sepolia | `0xBf3Aec7B13cdc86bFBf9C758f098DCBFFbe90C18` |
| ReflexPositionVault | Base Sepolia | `0xbE5B47cAfB9D05Ae33912649b49F2DfF8ED956Fa` |
| ReflexGuardianContinuous | Reactive Lasna | `0xEc3dC4d882C58ACfEec23E515AE00Dff323c021C` |
| ReflexCallbackContinuous | Base Sepolia | `0xaB134E3755b8df3f98b8fDD12B15F59DC336f56b` |

- Pair seeded 100 CWETH / 300,000 CUSDC → start price **3,000 USDC per WETH**
  (pair deploy `0x815ac420ce84655b3217d1edb734ec3ae691e8a6177eea29e412e23813b13205`,
  seed mint `0xeed8e3f24f37940c547cb9eafb34afef1aa1b9fd90a3739de1648fe990c01683`;
  evidence.json carries the full hashes of every deployment and wiring
  transaction).
- Band: **stop-loss 2,700 · take-profit 3,300**, selling pair token0 (CWETH).
- Vault funded with a **30 WETH position**; tranche **10 WETH** per firing;
  standing allowance read back as exactly 10 WETH.
- Guardian funded with 0.15 lREACT at deployment; callback with 0.00002 ETH.
- Armed state read back before the proof: guardian `state = 1` (Watching),
  callback `status = 0` (Armed), fireCount 0, autoRearmCount 0.

## Tests before deployment

Forge suite in this folder (`test/Continuous.t.sol`): **36 tests, 36 passed,
0 failed** — guardian edge triggering (fire on exit, no second fire while
outside, no re-arm on a cross-band overshoot, auto re-arm on re-entry, second
fire on the next exit), callback self-reset and preserved abort behaviour
(price back inside the band; trigger kind changed), vault standing-allowance
and tranche accounting, and a full end-to-end cycle through the mocks.

## Firing 1 — stop-loss

| Step | Chain | Tx | Block |
|---|---|---|---|
| Trigger swap (10.6727 WETH sold; Sync prints 2,450.00000793) | Base Sepolia | `0xf07a52f55237c0c7acbd81d51edc10ef1ac36f6576b755ce892449d1c698fc8e` | 66,840,289 |
| Reactive tx (`Triggered(kind=1, price=2450.00000793)`, origin hash matches) | Lasna | `0xdc29c4f7d6e574ee8b36deb0c67a0d5cf35d51ee879acc4c4fd223b80d532e68` | 9,843,944 |
| Callback execution (10 WETH → **22,407.876 USDC** to the vault) | Base Sepolia | `0x5a57c5c5f5afec097c1c2f8426ccbce63b0c13959b0155087ffd530d308a31f2` | 66,840,294 |

Latency: **5 Base blocks** (origin → callback). After the execution the
callback had already reset itself: `status = 0` (Armed), `executionCount = 1`,
and the vault's standing allowance was whole again at 10 WETH. The guardian
sat in `state = 2` (Fired), as designed — the price (≈2,061 after the
execution's own market impact) was still outside the band.

## The self re-arm — no owner transaction

The recovery was an ordinary market swap: 51,417.66 USDC bought 20.62 WETH
back (transfer `0xcd9275663173d4f036106c0a10b46787d125590cc27d0eaf411bf8e3e92a9113`,
swap `0xccd7378ab7563622f4371cc70bd8a245c4ad7720d533c89589b28c46fc196e4a`, Base
block 66,840,352), landing the price at exactly 3,000, back inside the band.

That swap's `Sync` event re-armed the guardian **by itself**:

| | |
|---|---|
| AutoRearmed event price | 3,000.0000000009427 |
| Lasna tx carrying the `AutoRearmed` event | `0xc377b67d454ae0585c9cd9374514575b16683506fd23e01f7fb6ac8049680e86` (block 9,843,956) |
| Sender of that tx | `0x038E06667e42782E571EaB20432b9237F9bD6B82` (Reactive network relayer) — **not the owner** |
| Owner Lasna transactions in the whole proof | **0** (nonce 2,312 before, during and after) |
| Owner Base transactions between the firing and the observed re-arm | exactly 2 — the recovery transfer and the recovery swap themselves |

Guardian read back immediately afterwards: `state = 1` (Watching),
`autoRearmCount = 1`.

## Firing 2 — stop-loss again, on the re-armed guard

| Step | Chain | Tx | Block |
|---|---|---|---|
| Trigger swap (10.6783 WETH sold; Sync prints 2,450.00000793) | Base Sepolia | `0xc2e6110a3cb5a3d92dc24ba3236b8037c3e8e8732413b53fd20a2e1b95cc3cd1` | 66,840,463 |
| Reactive tx (`Triggered(kind=1, price=2450.00000793)`, origin hash matches) | Lasna | `0x3a774b8e3dfd6e46d9b039323a0b3ffed52f68a913f9073e74ea46b33873ed25` | 9,843,976 |
| Callback execution (10 WETH → **22,408.850 USDC** to the vault) | Base Sepolia | `0x542437d9ea393aa8288ab927cb0cc11b7468e3e77469b5f650bb7ea0a7655c42` | 66,840,468 |

Latency: **5 Base blocks**. `executionCount = 2`; the vault had sold exactly
two tranches (30 → 10 WETH) and accumulated **44,816.726 USDC** of proceeds
(22,407.876 + 22,408.850, reconciling to the wei).

## Left standing watch

A final ordinary swap restored the price to 3,000 (swap
`0x070b703b3ec5e64818ad7f2800d69aaca38f9c142b218fe683c74f5905db90bd`, block
66,840,519); the guardian re-armed itself a second time
(`0xd66fe8e9c1f8dcd5b9bba2f2da2a301b228ef7a728e6f608beeaed8a3844d8c2`, Lasna
block 9,843,987). Independent final reads:

- Guardian: `state = 1` (Watching), `fireCount = 2`, `autoRearmCount = 2`,
  balance 0.058565 lREACT (four reactive transactions consumed ≈0.0914 lREACT
  of the 0.15 funded).
- Callback: `status = 0` (Armed), `executionCount = 2`, balance 0.0000164 ETH.
- Vault: 10 WETH position remaining, 44,816.726 USDC proceeds, standing
  allowance 10 WETH.
- Pair price 3,000, inside the band. The guard is live and watching now.

## Honest scope

The two firings were driven by the owner's own swaps on a fresh pair, the
same mechanism-proving pattern as the main campaigns; what this proof adds
is the part that was previously impossible in the submitted design — the
re-arm and the second firing happened with no human transaction to either
guard contract, and the chain record (owner nonces, relayer senders) proves
it. Both firings happened to be stop-loss; the take-profit path of the
continuous pair is covered by the forge suite
(`test_fireOnBandExit_takeProfit`, `test_execute_takeProfit`) and by the
guardian's symmetric band logic.
