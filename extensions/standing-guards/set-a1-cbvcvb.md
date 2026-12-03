# Standing guard record: A1-cbvcvb

Part A set 1, the WETH/cbvcvb pool. Deployed and armed on 3 December 2026 by the proven Reflex one shot guard flow (ReflexV2Adapter plus the unmodified ReflexCallback plus ReflexGuardian), the same pattern as the community pool runs of 2 and 3 December 2026. Left armed and standing; this set was not triggered.

## Pool and token

- Pair: 0xc0aea756b9e6d8af1966d4a70f691cf0e1f6e9fb (community Uniswap V2, factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e)
- Token sold on a firing: cvbcvb (cbvcvb), 0xa39a33829857126240020740bac18f7d9e8f6972, 18 decimals
- WETH: 0x4200000000000000000000000000000000000006
- Sell orientation: sellToken0 = false. The band is in PriceMath.spotPrice terms: the price of the sold token in WETH, scaled by 1e18.

## Position acquired

- Acquired through Router02 (0x1689E7B1F10000AE47eBfE339a4f69dECd19F602) with the demo wallet 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3, swapExactETHForTokens, transaction 0x4f96fe3d0b2a23d6702623da5d98e598b0cf5796d24484ac63cb7c27f1076b63 (Base Sepolia block 66966384).
- Cost: 0.02 ETH. Received: 941750.024578455393476974 cbvcvb (raw 941750024578455393476974). The full acquired amount is the protected position.

## Contracts

- Guardian (Reactive Lasna): 0x5Fa13877BD26D4df297540cf3050D360BFCca56E, deployed with 0.55 lREACT, transaction 0x3b6ca6201b9d4df42b5c2e50345ba16e5e36ca0958a45358d610540ccd87fa75.
- Adapter (Base Sepolia): 0x8F128463942c291F689824095E666eD5AE7B40d4, transaction 0x12b3836d975ac5de5660461dffa2b550ab188b34a65573d38b6655897eb282f5.
- Callback (Base Sepolia): 0x92b4C60bD490aB80417dD6f810410ce4Ca5c733f, transaction 0xfc0abf723b3fbcfff6871df041177e0104790b0129fb5e7be1de329db7a71baf, deployed with 0.00005 ETH. Byte identical ReflexCallback (5,221 bytes of code, re read in the final verification).

## Arming transactions

- Guardian setCallback (Lasna): 0xd5d146f9e07b40f3c7a9870d4107a1ca769ddb6e0fc012efc0e0a4ea6a52d730
- Guardian configure (Lasna): 0x50ccf2b9e59024eb23c1bebd76a70d1455e5af64b7e1004e810f617e212baf95
- Token dust approve, dust transferFrom self spend sanity, approve reset (Base Sepolia): 0x9daa8629c4768a9b9d418e80aa6acd5e85f0c5a1f12eb105aaefba88978e13da, 0xfff72dbf5098caf857134d9f2641f7ab277fd9b013055d203a7017eb2bf78c94, 0x768508cefff31b757d0b82af66a10b38aa6461182d7cce05c25cc62b2082cebd
- Token approve of the full position to the callback (Base Sepolia): 0x745cad524aa8bd172aa58741509784b3922d2e4a4088b491b2d900d6836bc7ac

## Band

- Spot at arming (PriceMath terms): 21214241862.
- Stop loss floor: 16971393489 (80 percent of spot).
- Take profit ceiling: 25457090234 (120 percent of spot).

## Verification (independent final pass, 2026-12-03T16:38:55.825Z)

- Guardian state: 1 (1 = Armed, Watching).
- Guardian lREACT balance: 0.55.
- Guardian callbackContract read: 0x92b4C60bD490aB80417dD6f810410ce4Ca5c733f (matches the deployed callback).
- Guardian pair read: 0xc0AeA756b9E6D8af1966D4a70F691cf0e1F6e9FB (matches the pool).
- Guardian band reads equal the callback band reads: stop loss 16971393489, take profit 25457090234.
- Callback status: 0 (0 = Armed).
- Callback amount: 941750024578455393476974 raw, equal to the protected position.
- Allowance from the demo wallet to the callback: 941750024578455393476974 raw, equal to the position.
- Adapter realPair read: 0xc0AeA756b9E6D8af1966D4a70F691cf0e1F6e9FB (matches the pool).
- Pair reserves unchanged by the arming and unchanged at the final pass: reserve0 10.375, reserve1 489058249.975421544606523026 (in pair token order).
- All checks pass: true.

Machine readable evidence: evidence-A1-cbvcvb.json in this folder; the final independent pass is verification-final.json.
