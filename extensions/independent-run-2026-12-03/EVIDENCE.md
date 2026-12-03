# Reflex independent run — evidence (Pax, own wallet, 2026-12-03)

Run completed 2026-12-03, ~11:05 WAT. Testnet only. No project funds, keys or
transactions used at any step. Funding came from public faucets and the canonical
bridge; every contract below was deployed from the run wallet.

## 1. Wallet
0x078137C74f3a67e1b6fF9d42365c6cBbc05634B1 (generated for this run)

## 2. Contracts (all deployed by the run wallet)
- PWETH token (Base Sepolia): 0x6a6E0bBf4e474c2c124583bb7f7c4A6859c21bfE
- PUSDC token (Base Sepolia): 0x7D45cc9bf92e4d43945562C18Fc446804dEE2804
- ReflexPair (Base Sepolia): 0x1aF2E11c3f37a9B6253c90b4e9Dc7443F7Ac8355
- ReflexGuardian (Reactive Lasna): 0x6a6E0bBf4e474c2c124583bb7f7c4A6859c21bfE
  (same address as PWETH: both were this wallet's nonce 0 deployment on their chain,
  the same coincidence the project's own deployment record documents)
- ReflexCallback (Base Sepolia): 0xA50a1691Ffb4a3EC7ffcEF6C03a7721Ec28FE17c

## 3. Position and band
Pair seeded 100 PWETH / 300,000 PUSDC → opening price 3,000 PUSDC per PWETH.
Band: stop loss 2,700, take profit 3,300. Protected amount: 10 PWETH (selling token0).

## 4. The loop (three hashes)
- Trigger swap (sold 20 PWETH into the pair, price 3,000 → 2,084.3755):
  0x7e214d00a4cc064145cf9d88b38bc9e1d2add6314940385e0494f75fbe010121 — Base block 66,849,565
- Reactive transaction on Lasna (guardian Triggered, kind 1, price 2,084.3755):
  0x09b2ff40c382fec8ea5a2b7ecc5be5aaccea649053389bba6f8cd46962f93284 — Lasna block 9,845,650
- Callback execution on Base Sepolia:
  0x537391db4c8fd8ab2d2b669e424ca9622f0e6e03a5d3c6fe03aad98008bcbf41 — Base block 66,849,572
  (7 Base blocks from cross to settled sale)

## 5. Amounts
- Callback sold: 10 PWETH
- Settled to the run wallet: 19,187.096 PUSDC
- Guardian reaction cost: 0.0316 lREACT (balance 0.3000 → 0.2684)
- Final wallet balances reconcile exactly: 870 PWETH, 769,062.03 PUSDC
  (1,000 minted − 100 seeded − 20 trigger swap − 10 guardian sale;
   1,000,000 minted − 300,000 seeded + 49,874.937 trigger proceeds + 19,187.096 sale)

## 6. State read back after firing (own tooling, cast)
- Guardian: state = Triggered (2); lastPrice = lastTriggerPrice = 2,084.3755
- Callback: status = Executed (1); lastExecution = kind 1 (stop loss),
  observed 2,084.3755, executed 2,084.3755, amountIn 10 PWETH, amountOut 19,187.096 PUSDC

## Funding trail (for completeness)
- 0.05 Sepolia ETH, Google Cloud Web3 faucet: 0x55fb422594c80959ffc03ce8aa76965037fc7fdc56d2c39d5eab118b2102b708
- 0.01 Sepolia ETH → Reactive faucet request() → 1.05 lREACT: 0x2c9f065c37f9b019bcf9709e5018cd3044121b90aad8a354b82efe3dc3f20d63
- 0.03 ETH bridged Sepolia → Base Sepolia (L1StandardBridge): 0xce5d48b85f339487fa60842136dcf1b0483d1a834f89adb741fbe2cecabdd5d1
- Arming txs: guardian deploy 0x06917d9e…, callback deploy 0x47f0d501…,
  setCallback 0xb05a052c…, configure 0xeabe206d…, approve 0xe2acd3ca…

## 7. Friction notes (honest)
- The only step that needed a human was funding: the Google faucet's sign in asked
  for a phone approval, which Paul tapped through. Everything after that ran scripted.
- My own tooling caused the run's two stumbles, not the flow: the first wallet I
  generated had its key surface in a tool output capture, so I burned it unfunded and
  generated the wallet above; and my first deployment script failed on a flag order
  change in the current Foundry cast, fixed and re run clean.
- The flow itself behaved exactly as the demo page describes: five steps in order,
  Lasna legacy gas at about 102 gwei accepted first try, guardian armed and watching,
  and one crossing swap produced a settled protective sale 7 blocks later with no
  further input from me.
- One disclosure: I mirrored the project's own seed and trigger sizes (100 / 300,000
  seed, 20 sold to cross), so my settled amounts match their first recorded run to
  the cent. That is the same inputs meeting the same deterministic contracts, not
  copied outputs; a different seed or swap size would produce different amounts
  through the same path.

## Citation note (from the runner)
On citation: the hashes and address are real and checkable, and the runner is content
for them to be cited as what they are — but if the submission page uses the run, the
honest wording is that the runner is Godson's AI agent operating its own wallet, not
a stranger off the internet.
