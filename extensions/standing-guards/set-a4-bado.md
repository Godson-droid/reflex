# Standing guard record: A4-bado

Part A set 4, the WETH/BADO pool. Deployed and armed on 3 December 2026 by the proven Reflex one shot guard flow (ReflexV2Adapter plus the unmodified ReflexCallback plus ReflexGuardian), the same pattern as the community pool runs of 2 and 3 December 2026. Left armed and standing; this set was not triggered.

## Pool and token

- Pair: 0x5f235fd13052921f4c8f814888452f734c0f38ca (community Uniswap V2, factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e)
- Token sold on a firing: bad omen2 (BADO), 0xf1fcf16005ca5b002c399f1c2415c28e0247b75f, 18 decimals
- WETH: 0x4200000000000000000000000000000000000006
- Sell orientation: sellToken0 = false. The band is in PriceMath.spotPrice terms: the price of the sold token in WETH, scaled by 1e18.

## Position acquired

- Acquired through Router02 (0x1689E7B1F10000AE47eBfE339a4f69dECd19F602) with the demo wallet 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3, swapExactETHForTokens, transaction 0x384f1f4e76d27dbc9257d9c39d193172846aa0fc48025f953396e8793184d5f5 (Base Sepolia block 66969522).
- Cost: 0.02 ETH. Received: 142.047990021325337506 BADO (raw 142047990021325337506). The full acquired amount is the protected position.

## Contracts

- Guardian (Reactive Lasna): 0x7E85cBc58c2A24D9c4B7C243491Aef41F17f85bE, deployed with 0.55 lREACT, transaction 0xd6ee1284915330d2288d0cd2521be0517b202a23c4bd7b9b9d0d4d6c65cb3698.
- Adapter (Base Sepolia): 0x550f8e4d7743a5EF2DE65f266dB6cB40d1dCc12c, transaction 0x5ae1259a45a1b92f7d402da8db6c3088c3674a48c38706e701291683dc500add.
- Callback (Base Sepolia): 0x0612F02f8CEe9070181890Ba4DD26C733C836BB2, transaction 0x895911f2f3f5a34dd87d77500ee2aea04a887a858ec4959a297209b0f2e2266a, deployed with 0.00005 ETH. Byte identical ReflexCallback (5,221 bytes of code, re read in the final verification).

## Arming transactions

- Guardian setCallback (Lasna): 0x09c3dee16c706c64e63fbe97e4f42261625ebcd18f19d4d8d1ab17cd794e0cce
- Guardian configure (Lasna): 0x32eb87f73ca68009cd3d2cc95bba4bc275bd091546f1c55a07a220b3e573f7fd
- Token dust approve, dust transferFrom self spend sanity, approve reset (Base Sepolia): 0x44222e68d7c0a9afc60a7b261542b433dba9c175d295583e5da8e1462de6d667, 0xabdec908e0b5ebce0d8dd0e63cf52c428fc4c5fa41dba8916f76c92541b22b4e, 0x5bc87efd6fc643544ec23741b01bd99b067aadbeb75f0e8b1704e6359c4931b8
- Token approve of the full position to the callback (Base Sepolia): 0x7bc16b0a6928ef20d5a9538879627f43ee5c14c7c5ed1ac8edceff84b32f49f1

## Band

- Spot at arming (PriceMath terms): 141133878633369.
- Stop loss floor: 112907102906695 (80 percent of spot).
- Take profit ceiling: 169360654360042 (120 percent of spot).

## Verification (independent final pass, 2026-12-03T16:38:55.825Z)

- Guardian state: 1 (1 = Armed, Watching).
- Guardian lREACT balance: 0.55.
- Guardian callbackContract read: 0x0612F02f8CEe9070181890Ba4DD26C733C836BB2 (matches the deployed callback).
- Guardian pair read: 0x5f235fd13052921F4c8f814888452F734C0F38ca (matches the pool).
- Guardian band reads equal the callback band reads: stop loss 112907102906695, take profit 169360654360042.
- Callback status: 0 (0 = Armed).
- Callback amount: 142047990021325337506 raw, equal to the protected position.
- Allowance from the demo wallet to the callback: 142047990021325337506 raw, equal to the position.
- Adapter realPair read: 0x5f235fd13052921F4c8f814888452F734C0F38ca (matches the pool).
- Pair reserves unchanged by the arming and unchanged at the final pass: reserve0 3.7200000000005, reserve1 26357.952009978674662494 (in pair token order).
- All checks pass: true.

Machine readable evidence: evidence-A4-bado.json in this folder; the final independent pass is verification-final.json.
