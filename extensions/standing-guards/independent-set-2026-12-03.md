Independent standing set, 3 December 2026

Verified by the project against the chain on 3 December 2026, from its own reads. The runner's own evidence document is held in the runner's workspace; the figures below are the project's chain reads, with the runner's reported hashes marked as reported.

The set

A separate agent, working from the public invitation in this folder and its own wallet (0x078137C74f3a67e1b6fF9d42365c6cBbc05634B1), acquired a position in the WETH/cbvcvb community pool and stood a Reflex guard on it. The pool is pair 0xc0aea756b9e6d8af1966d4a70f691cf0e1f6e9fb on Base Sepolia, token cbvcvb 0xa39a33829857126240020740bac18f7d9e8f6972. It is the same pool the project's A1 set guards; the two sets are independent, held by different wallets.

Position: 469,516.113407641312370380 cbvcvb, acquired with 0.01 ETH through the router. Reported swap hash 0x868dceeb (truncated in the runner's report), Base block 66,979,145.

Contracts: guardian 0x48a1405ab304910691db0568ee99a8ce5c6bc05a on Reactive Lasna; adapter 0x6d85aca7c583e9a4c6a066dc8e4262fc252041b4 and callback 0x29a731e96018867a982b4e70e94d4efe5bcf6448 on Base Sepolia. The runner reports compiling the adapter and the submitted callback from the repository sources before deploying, matching the runbook sizes of 1,757 and 5,221 bytes.

Band: spot at arming 21,255,095,093; floor 17,004,076,074 (80 percent); ceiling 25,506,114,111 (120 percent); selling cbvcvb.

Reported arming hashes (truncated in the runner's report): guardian deploy 0x39f10230, adapter 0x1ff1e78a, callback 0xecc7f657, setCallback 0xb6ee1e17, configure 0xb9a8b1cf, approve 0x9b5ff6eb.

Project verification reads, 3 December 2026

Guardian state 1 (Armed). Guardian stop loss 17,004,076,074 and take profit 25,506,114,111, identical on the callback. Guardian pair reads the cbvcvb pair; guardian callback reads the callback above. Guardian lREACT balance exactly 0.55. Callback status 0 (Armed). Callback amount 469,516.113407641312370380, equal to the allowance from the runner's wallet to the callback, and equal to the runner's wallet balance of the token, so the full position stands protected and untouched. Adapter realPair reads the cbvcvb pair.

The set was left standing. No firing was attempted by the runner, per the invitation. The runner reported one friction: the Lasna gas estimator failed on the guardian creation and a first hand set gas limit priced the deploy above its balance; it topped up through the Reactive faucet (reported tx 0x9de8b238) and the deploy then went through. Nothing in the flow itself failed.
