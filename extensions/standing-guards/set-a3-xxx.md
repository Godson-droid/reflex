# Standing guard record: A3-xxx

Part A set 3, the WETH/xxx pool. Deployed and armed on 3 December 2026 by the proven Reflex one shot guard flow (ReflexV2Adapter plus the unmodified ReflexCallback plus ReflexGuardian), the same pattern as the community pool runs of 2 and 3 December 2026. Left armed and standing; this set was not triggered.

## Pool and token

- Pair: 0xae685c6667c948c2db55bfe106c1f4dfb1c86ee9 (community Uniswap V2, factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e)
- Token sold on a firing: xxx (xxx), 0xa4ddf772630900f5952053b79ab91148e82e9b2c, 18 decimals
- WETH: 0x4200000000000000000000000000000000000006
- Sell orientation: sellToken0 = false. The band is in PriceMath.spotPrice terms: the price of the sold token in WETH, scaled by 1e18.

## Position acquired

- Acquired through Router02 (0x1689E7B1F10000AE47eBfE339a4f69dECd19F602) with the demo wallet 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3, swapExactETHForTokens, transaction 0xa414d1f7ec36f9ef5698df4800b08c65446216d71f5a02a0455126da714ec289 (Base Sepolia block 66966846).
- Cost: 0.02 ETH. Received: 1026329.99787813788742366 xxx (raw 1026329997878137887423660). The full acquired amount is the protected position.

## Contracts

- Guardian (Reactive Lasna): 0xD04464Fd425121fa990aE10c5CF4B0816E66eBB0, deployed with 0.55 lREACT, transaction 0x86fa5eba2164ddabbff353c11d5273c2241ea3a380f5744c1e97e1a4b101973e.
- Adapter (Base Sepolia): 0xb583A7200E956d65A5915a2737c87De8577f149a, transaction 0xf7c55fcb1777ff2e69fe3b6087e63cec43f8ad7c814df8bc8c28d6fc7adf61cd.
- Callback (Base Sepolia): 0x94A4651C2dEFBBa30935997e79700d84c05Dba41, transaction 0xef1eba214261a61fb9d88691d2c036320c5e6f86fb4b5257f79220e96294d2f3, deployed with 0.00005 ETH. Byte identical ReflexCallback (5,221 bytes of code, re read in the final verification).

## Arming transactions

- Guardian setCallback (Lasna): 0x2711f780643548d02b8e1bfdeaa816140e45a63611cbdbaf6141ffc00b6b2c92
- Guardian configure (Lasna): 0x649377dc46890f7144259d5b5fbac6d3e8cb9aec236aa7370b96a667fc1951a5
- Token dust approve, dust transferFrom self spend sanity, approve reset (Base Sepolia): 0x99df8fb15e7a09e4f929c8a2aab8f80acf673c142f40e69a9a78dc8b5a9bd2ab, 0xcc63916b3aafbddd84df12a983b9a8f08eed950528f330d4c20b919f5ca235de, 0x037e846d48814a12ee43834fe0b19639dd533425c1ce4e7430579430943a0c6b
- Token approve of the full position to the callback (Base Sepolia): 0x396c727ca71682f78e510ef771429d4494e7b0c6917b04ac5db3bfa1e369e4bb

## Band

- Spot at arming (PriceMath terms): 19469350977.
- Stop loss floor: 15575480781 (80 percent of spot).
- Take profit ceiling: 23363221172 (120 percent of spot).

## Verification (independent final pass, 2026-12-03T16:38:55.825Z)

- Guardian state: 1 (1 = Armed, Watching).
- Guardian lREACT balance: 0.55.
- Guardian callbackContract read: 0x94A4651C2dEFBBa30935997e79700d84c05Dba41 (matches the deployed callback).
- Guardian pair read: 0xae685c6667C948C2Db55bFe106C1F4dfB1C86EE9 (matches the pool).
- Guardian band reads equal the callback band reads: stop loss 15575480781, take profit 23363221172.
- Callback status: 0 (0 = Armed).
- Callback amount: 1026329997878137887423660 raw, equal to the protected position.
- Allowance from the demo wallet to the callback: 1026329997878137887423660 raw, equal to the position.
- Adapter realPair read: 0xae685c6667C948C2Db55bFe106C1F4dfB1C86EE9 (matches the pool).
- Pair reserves unchanged by the arming and unchanged at the final pass: reserve0 9.52, reserve1 488973670.00212186211257634 (in pair token order).
- All checks pass: true.

Machine readable evidence: evidence-A3-xxx.json in this folder; the final independent pass is verification-final.json.
