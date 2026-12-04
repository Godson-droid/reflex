# Standing guard record: C-canonical-usdc

The canonical pair set, on the WETH/USDC pair. Deployed and armed on 4 December 2026 by the proven Reflex one shot guard flow (ReflexV2Adapter plus the unmodified ReflexCallback plus ReflexGuardian), the same pattern as sets A1 to A4 and B of 3 December 2026. Left armed and standing; this set was not triggered.

What makes this set different from the others: the pair is the factory's WETH/USDC pair, the standard market on this venue. Neither token was created by the project. The USDC is Circle's own Base Sepolia deployment and the WETH is the canonical Base WETH contract. The position guarded is a standard USDC position in that standard market.

## Pool and token

- Pair: 0x0b9ab53880be6ff805ebf8fbce515e5715cce1be (community Uniswap V2, factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e). The pair already existed, seeded by others, before this set was deployed.
- Token sold on a firing: USDC (USDC), 0x036CbD53842c5426634e7929541eC2318f3dCF7e, 6 decimals. USDC is token0 of the pair.
- WETH: 0x4200000000000000000000000000000000000006, token1 of the pair.
- Sell orientation: sellToken0 = true. The band is in PriceMath.spotPrice terms: the price of the sold token in WETH, scaled by 1e18.
- Reserves when first read for this set: 241.091464 USDC and 0.030016474343163943 WETH.

## Position acquired

- Acquired through Router02 (0x1689E7B1F10000AE47eBfE339a4f69dECd19F602) with the demo wallet 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3, swapExactETHForTokens, transaction 0x837f40bd557df1d139faf84eeb340c86e6d48c6da434239cc72fe22e3605391f (Base Sepolia block 67260447).
- Cost: 0.01 ETH. Received: 60.112373 USDC (raw 60112373). The full acquired amount is the protected position.
- Seven blocks after the acquisition, transaction 0xf25a91755ce907fc700b5cd354b51f7034650f01101760bb6f7e80bca91b2722 (block 67260454) moved 0.005 WETH for 20.047804 USDC on the same pair. This record originally described that transaction as an unrelated wallet's swap. Correction, verified first hand later on 4 December 2026: it was the callback execution of an independent guard set armed on this pair minutes earlier by the wallet 0x77d371e48166036b16cb5a89771Bf358A24E88AE, protecting 0.005 WETH, and this set's own acquisition swap is what fired it. The full account is in FIRING_CANONICAL_2026-12-04.md in this folder. The band below was computed from the live reserves after both trades, exactly as the flow reads them at arming time: 160.931287 USDC and 0.045016474343163943 WETH.

## Contracts

- Guardian (Reactive Lasna): 0xfB8081E5Cedc33c1ED0302C7226Af8d2a2d25d02, deployed with 0.55 lREACT, transaction 0x3a6e480abe9fc365063323e6cc143d6dc523ef1e21623c2cd71ce139ad2a3b61.
- Adapter (Base Sepolia): 0x08304cE4EB722fC9dB27Da2EfF8c7632f629C5E0, transaction 0xd444c2a0ecacf9a697b7b972411c0b5fe74e5973235f69b79c3f1567f155f660.
- Callback (Base Sepolia): 0x76E67D38b022F166e679a0b9774fBb3F6e2FD6Fd, transaction 0xa9d5a8bcfab9e4d986bc461f019a685cf5899e8644f092bd78289d6cbcb2d136, deployed with 0.00005 ETH. Byte identical ReflexCallback (5,221 bytes of code, re read in the independent verification).

## Arming transactions

- Guardian setCallback (Lasna): 0xf6e551263dca301983aa634b1096f6ba074d0c3d06d90b8b6b7e6b730dc91b2a
- Guardian configure (Lasna): 0x8190440eb20aaefbf653cf4b74fc08d41e7fbb272523775dc519595d6435254a
- Token dust approve, dust transferFrom self spend sanity, approve reset (Base Sepolia): 0x66c8ee05d6c95daf4b2ea54a6dc56ee69c0ff783699b90292ef77d6b8e13a976, 0x7f755b103ea022253bd80741cc5b38e9192dab54bc73d29fad3ec47ee617d90f, 0x016d1aa35a3e85f51bbde960f7ea89eb795e6a65e447caf6d659a114b3010dbf
- Token approve of the full position to the callback (Base Sepolia): 0xae3f5fda6efc2585b45e31046579e775feb48cf06aa79d78e177e70b8a87621d

## Band

- Spot at arming (PriceMath terms): 279724814126192522153880494.
- Stop loss floor: 223779851300954017723104395 (80 percent of spot).
- Take profit ceiling: 335669776951431026584656592 (120 percent of spot).

## Verification (independent pass, 2026-12-04T08:47:16.512Z)

- Guardian state: 1 (1 = Armed, Watching).
- Guardian lREACT balance: 0.55.
- Guardian callbackContract read: 0x76E67D38b022F166e679a0b9774fBb3F6e2FD6Fd (matches the deployed callback).
- Guardian pair read: 0x0B9Ab53880be6fF805ebF8FBce515E5715ccE1bE (matches the pool).
- Guardian band reads equal the callback band reads: stop loss 223779851300954017723104395, take profit 335669776951431026584656592.
- Callback status: 0 (0 = Armed).
- Callback amount: 60112373 raw, equal to the protected position.
- Allowance from the demo wallet to the callback: 60112373 raw, equal to the position.
- Demo wallet USDC balance: 60112373 raw, covering the callback amount in full.
- Adapter realPair read: 0x0B9Ab53880be6fF805ebF8FBce515E5715ccE1bE (matches the pool).
- Pair reserves unchanged by the arming and unchanged at the independent pass: reserve0 160.931287 USDC (raw 160931287), reserve1 0.045016474343163943 WETH (in pair token order).
- All checks pass: true.

Machine readable evidence: evidence-set-c.json in this folder; the independent pass is verification-set-c.json, produced by verify-set-c.cjs. Correction, 4 December 2026: the USDC reserve figures in the two JSON files were first published formatted as if USDC had 18 decimals instead of 6, printing 241.091464 USDC as 0.000000000241091464; the raw chain values were always correct (the verification file carries them as reserve0Raw), and the formatted values have been corrected in place.
