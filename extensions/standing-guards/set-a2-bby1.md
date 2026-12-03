# Standing guard record: A2-bby1

Part A set 2, the WETH/bby1 pool. Deployed and armed on 3 December 2026 by the proven Reflex one shot guard flow (ReflexV2Adapter plus the unmodified ReflexCallback plus ReflexGuardian), the same pattern as the community pool runs of 2 and 3 December 2026. Left armed and standing; this set was not triggered.

## Pool and token

- Pair: 0x044f95a83549a51ca164c5d689d34bc1b6dc8d3d (community Uniswap V2, factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e)
- Token sold on a firing: bby1 (bby1), 0xc1f7231a64134dcc02ecb65527199fa4b24ff71e, 18 decimals
- WETH: 0x4200000000000000000000000000000000000006
- Sell orientation: sellToken0 = false. The band is in PriceMath.spotPrice terms: the price of the sold token in WETH, scaled by 1e18.

## Position acquired

- Acquired through Router02 (0x1689E7B1F10000AE47eBfE339a4f69dECd19F602) with the demo wallet 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3, swapExactETHForTokens, transaction 0x1e4d5385e7a15ae196880a3e17b79c806291e8d3f1dc533d5d3e59de903baea7 (Base Sepolia block 66966610).
- Cost: 0.02 ETH. Received: 1026329.99787813788742366 bby1 (raw 1026329997878137887423660). The full acquired amount is the protected position.

## Contracts

- Guardian (Reactive Lasna): 0xa4937Fb05eF6a0A52828294197E08096A18579A8, deployed with 0.55 lREACT, transaction 0xbe75a6cf70b2ed994d67488b9a63d8abc8dc9966bbd62e462cec66265ab69e00.
- Adapter (Base Sepolia): 0x0Af2508b69cb4E8147aE923a502B418BDc185C4e, transaction 0xe44e986ff4f4e52f0015edc999b5329e9a5ba623f1d9513191d26e7641501261.
- Callback (Base Sepolia): 0xED3549524fFDA9970195eDF754e5652a8b4568e0, transaction 0x760e13d513deb16e4cfa4bfe4a91bd80dbeb8c3ed43df3cd2b8be13042b2d8c8, deployed with 0.00005 ETH. Byte identical ReflexCallback (5,221 bytes of code, re read in the final verification).

## Arming transactions

- Guardian setCallback (Lasna): 0x5600d4828bed2666745c53883dca6c14dccc404097e45c7fd291bf8754e3cabd
- Guardian configure (Lasna): 0xfccfefa21b78748d7d45071fab40ebbd81f5666cd23498b932795c7202e37a76
- Token dust approve, dust transferFrom self spend sanity, approve reset (Base Sepolia): 0x3add3de8748d8304c37b4964fae171c9e4081656a09c9265dba24a6dbc9a7ada, 0xb571e057aea03485ddd38c16c208d1ee0393483d8226d1ed22eb862518b6d066, 0x86cb2696aa349222db60ffbe07bff2d28c3bc4397884892bff9cc35f77c20532
- Token approve of the full position to the callback (Base Sepolia): 0x471918ff9b4d31a943d30c6565e8c67cfbb1230e2149bbd30160aa115b6a597f

## Band

- Spot at arming (PriceMath terms): 19469350977.
- Stop loss floor: 15575480781 (80 percent of spot).
- Take profit ceiling: 23363221172 (120 percent of spot).

## Verification (independent final pass, 2026-12-03T16:38:55.825Z)

- Guardian state: 1 (1 = Armed, Watching).
- Guardian lREACT balance: 0.55.
- Guardian callbackContract read: 0xED3549524fFDA9970195eDF754e5652a8b4568e0 (matches the deployed callback).
- Guardian pair read: 0x044F95a83549A51CA164C5D689D34BC1b6dc8D3d (matches the pool).
- Guardian band reads equal the callback band reads: stop loss 15575480781, take profit 23363221172.
- Callback status: 0 (0 = Armed).
- Callback amount: 1026329997878137887423660 raw, equal to the protected position.
- Allowance from the demo wallet to the callback: 1026329997878137887423660 raw, equal to the position.
- Adapter realPair read: 0x044F95a83549A51CA164C5D689D34BC1b6dc8D3d (matches the pool).
- Pair reserves unchanged by the arming and unchanged at the final pass: reserve0 9.52, reserve1 488973670.00212186211257634 (in pair token order).
- All checks pass: true.

Machine readable evidence: evidence-A2-bby1.json in this folder; the final independent pass is verification-final.json.
