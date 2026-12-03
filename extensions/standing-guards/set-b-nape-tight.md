# Standing guard record: B-nape-tight

Part B, the tight band set on the WETH/NAPE pool. Deployed and armed on 3 December 2026 by the proven Reflex one shot guard flow (ReflexV2Adapter plus the unmodified ReflexCallback plus ReflexGuardian), the same pattern as the community pool runs of 2 and 3 December 2026. Left armed and standing; this set was not triggered.

## Pool and token

- Pair: 0xB450E2eb164cBAEA5BE52Ec2fE8cdCe8280Efa89 (community Uniswap V2, factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e)
- Token sold on a firing: NastyPEPE (NAPE), 0x611770F3758ebd14D9dD29d9652e390d9EB9Ba50, 18 decimals
- WETH: 0x4200000000000000000000000000000000000006
- Sell orientation: sellToken0 = false. The band is in PriceMath.spotPrice terms: the price of the sold token in WETH, scaled by 1e18.

## Position acquired

- Acquired through Router02 (0x1689E7B1F10000AE47eBfE339a4f69dECd19F602) with the demo wallet 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3, swapExactETHForTokens, transaction 0xd4a450880bc2202fe4d2a162d1f631af0e52e2dba8b44319f2759a176e0077af (Base Sepolia block 66966187).
- Cost: 0.005 ETH. Received: 23759405.735975958816811306 NAPE (raw 23759405735975958816811306). The full acquired amount is the protected position.

## Contracts

- Guardian (Reactive Lasna): 0xe967F642e192D8Cb325686B23e5148F7bE33369A, deployed with 0.55 lREACT, transaction 0x6328fae174986d09263f7a8dbcd275f49a69a4c2e5962806eb1b821168d2bc48.
- Adapter (Base Sepolia): 0xfb5Cc8580c948Aa9ecfb9a4b7A1759F01A26a100, transaction 0x46cf667953913e6f706d1b2ed844257d3ec3520f98af83b93930e0ddd8a252a6.
- Callback (Base Sepolia): 0x02fE3867e72122b8e722098B3251F75CA7FE9F36, transaction 0x9e562b90110f2f889515fb4d42f60364642655f00c60f5fb21a6825cdc4c4692, deployed with 0.00005 ETH. Byte identical ReflexCallback (5,221 bytes of code, re read in the final verification).

## Arming transactions

- Guardian setCallback (Lasna): 0x95f3ed1d96b5dc45336ccd4830d7c5e98d2136667ab79a827a2fb0e0bbb1aa44
- Guardian configure (Lasna): 0x41be12448ec976ceb8b47cfee06f2629c9eeab8d5fff304a43a74e55a99ff0b8
- Token dust approve, dust transferFrom self spend sanity, approve reset (Base Sepolia): 0xaafff06ca1d0daa483c4ba73fe139d4ab67ed5bbb9792b666a0458ae7c829136, 0x2781a3b8febac7bf6fb8e4daf02ee7c58f431e2f5e34e509c5ea5800afdb73f5, 0x5edcae17dfea95f8ef52a851618858cb20043857816e63ba2289b164420efef9
- Token approve of the full position to the callback (Base Sepolia): 0xfd0ae919dabaedb747eaf023eea72b67a66db69d3cffed0084fda97bb236f2a0

## Band

- Spot at arming (PriceMath terms): 214993570.
- Stop loss floor: 208543762 (97 percent of spot).
- Take profit ceiling: 221443377 (103 percent of spot).

## Verification (independent final pass, 2026-12-03T16:38:55.825Z)

- Guardian state: 1 (1 = Armed, Watching).
- Guardian lREACT balance: 0.55.
- Guardian callbackContract read: 0x02fE3867e72122b8e722098B3251F75CA7FE9F36 (matches the deployed callback).
- Guardian pair read: 0xB450E2eb164cBAEA5BE52Ec2fE8cdCe8280Efa89 (matches the pool).
- Guardian band reads equal the callback band reads: stop loss 208543762, take profit 221443377.
- Callback status: 0 (0 = Armed).
- Callback amount: 23759405735975958816811306 raw, equal to the protected position.
- Allowance from the demo wallet to the callback: 23759405735975958816811306 raw, equal to the position.
- Adapter realPair read: 0xB450E2eb164cBAEA5BE52Ec2fE8cdCe8280Efa89 (matches the pool).
- Pair reserves unchanged by the arming and unchanged at the final pass: reserve0 0.207445634542510435, reserve1 964892270.927304941342641392 (in pair token order).
- All checks pass: true.

Machine readable evidence: evidence-B-nape-tight.json in this folder; the final independent pass is verification-final.json.
