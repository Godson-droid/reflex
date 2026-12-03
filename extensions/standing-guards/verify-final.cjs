/* Final independent verification of the standing guards package.
 * Fresh process, fresh reads; Base reads alternate between two RPCs. */
const fs = require('fs');
const { ethers } = require('/home/hatch/workspace/reactive-omni/reflex/web/node_modules/ethers');
const ENV = fs.readFileSync('/home/hatch/workspace/reactive-omni/stopguard/.env', 'utf8');
const get = (k) => (ENV.match(new RegExp('^' + k + '=(.+)$', 'm')) || [])[1].trim();
const f = (v) => ethers.formatEther(v);
const demo = JSON.parse(fs.readFileSync('/home/hatch/workspace/reactive-omni/third-party-demo/wallet.json', 'utf8'));
const DEMO = demo.address;
const OWNER = new ethers.Wallet(get('PRIVATE_KEY')).address;
const baseA = new ethers.JsonRpcProvider('https://base-sepolia-rpc.publicnode.com');
const baseB = new ethers.JsonRpcProvider('https://sepolia.base.org');
const las = new ethers.JsonRpcProvider(get('LASNA_RPC') || 'https://lasna-rpc.rnk.dev/');
const l1 = new ethers.JsonRpcProvider('https://ethereum-sepolia-rpc.publicnode.com');
const IDS = ['B-nape-tight', 'A1-cbvcvb', 'A2-bby1', 'A3-xxx', 'A4-bado'];
const out = { verifiedAt: new Date().toISOString(), sets: [] };
(async () => {
  for (const id of IDS) {
    const ev = JSON.parse(fs.readFileSync('/home/hatch/workspace/reactive-omni/standing-guards/evidence-' + id + '.json', 'utf8'));
    const bp = id.length % 2 ? baseA : baseB;
    const G = ev.guardian, C = ev.callback, A = ev.adapter, P = ev.pair, T = ev.token;
    const g = new ethers.Contract(G, ['function state() view returns (uint8)', 'function callbackContract() view returns (address)', 'function pair() view returns (address)', 'function sellToken0() view returns (bool)', 'function stopLossPrice() view returns (uint256)', 'function takeProfitPrice() view returns (uint256)'], las);
    const c = new ethers.Contract(C, ['function status() view returns (uint8)', 'function amount() view returns (uint256)', 'function stopLossPrice() view returns (uint256)', 'function takeProfitPrice() view returns (uint256)', 'function sellToken0() view returns (bool)'], bp);
    const ad = new ethers.Contract(A, ['function realPair() view returns (address)'], bp);
    const tk = new ethers.Contract(T, ['function allowance(address,address) view returns (uint256)', 'function balanceOf(address) view returns (uint256)'], bp);
    const pr = new ethers.Contract(P, ['function getReserves() view returns (uint112,uint112,uint32)'], bp);
    const [r0, r1] = await pr.getReserves();
    const code = await bp.getCode(C);
    const row = {
      id, pair: P, token: T, symbol: ev.tokenMeta.symbol,
      guardian: G, callback: C, adapter: A,
      guardianState: Number(await g.state()),
      guardianLReact: f(await las.getBalance(G)),
      guardianCallback: await g.callbackContract(),
      guardianPair: await g.pair(),
      guardianSellToken0: await g.sellToken0(),
      guardianSL: (await g.stopLossPrice()).toString(),
      guardianTP: (await g.takeProfitPrice()).toString(),
      callbackStatus: Number(await c.status()),
      callbackCodeBytes: (code.length - 2) / 2,
      callbackAmount: (await c.amount()).toString(),
      callbackSL: (await c.stopLossPrice()).toString(),
      callbackTP: (await c.takeProfitPrice()).toString(),
      callbackSellToken0: await c.sellToken0(),
      adapterRealPair: await ad.realPair(),
      allowance: (await tk.allowance(DEMO, C)).toString(),
      demoTokenBalance: (await tk.balanceOf(DEMO)).toString(),
      reservesNow: { reserve0: f(r0), reserve1: f(r1) },
      reservesPreArm: ev.reservesPreArm,
      reservesUnchangedSinceArming: f(r0) === ev.reservesPreArm.reserve0 && f(r1) === ev.reservesPreArm.reserve1,
      band: ev.band, position: ev.acquisition,
    };
    row.allChecksPass = row.guardianState === 1 && row.callbackStatus === 0
      && row.allowance === row.callbackAmount && row.callbackAmount === ev.band.position
      && row.guardianSL === row.callbackSL && row.guardianTP === row.callbackTP
      && row.guardianCallback.toLowerCase() === C.toLowerCase() && row.guardianPair.toLowerCase() === P.toLowerCase()
      && row.adapterRealPair.toLowerCase() === P.toLowerCase() && Number(row.guardianLReact) >= 0.5
      && row.callbackCodeBytes === 5221 && row.guardianSellToken0 === row.callbackSellToken0;
    out.sets.push(row);
    console.log(id, 'guardianState', row.guardianState, 'callbackStatus', row.callbackStatus, 'lREACT', row.guardianLReact, 'allowance==amount', row.allowance === row.callbackAmount, 'reservesUnchanged', row.reservesUnchangedSinceArming, 'ALL', row.allChecksPass);
  }
  // existing NAPE sets, untouched
  const gAbi = ['function state() view returns (uint8)'];
  out.existingNapeSets = {
    run1Guardian: '0x6488A13A52386F301c43A7a73A263F17e150448E', run1State: Number(await new ethers.Contract('0x6488A13A52386F301c43A7a73A263F17e150448E', gAbi, las).state()),
    run2Guardian: '0x3ba4da9Da51758C63E9A5CCBAADd26E713937a65', run2State: Number(await new ethers.Contract('0x3ba4da9Da51758C63E9A5CCBAADd26E713937a65', gAbi, las).state()),
  };
  console.log('existing NAPE sets:', JSON.stringify(out.existingNapeSets));
  out.balancesFinal = {
    demo: { baseETH: f(await baseA.getBalance(DEMO)), lasnaLREACT: f(await las.getBalance(DEMO)), l1ETH: f(await l1.getBalance(DEMO)) },
    owner: { baseETH: f(await baseA.getBalance(OWNER)), lasnaLREACT: f(await las.getBalance(OWNER)), l1ETH: f(await l1.getBalance(OWNER)) },
  };
  console.log('balances final:', JSON.stringify(out.balancesFinal, null, 1));
  fs.writeFileSync('/home/hatch/workspace/reactive-omni/standing-guards/verification-final.json', JSON.stringify(out, null, 2));
  console.log('WROTE verification-final.json; all sets pass:', out.sets.every(s => s.allChecksPass));
})().catch(e => { console.error('ERR', e.message.slice(0, 400)); process.exit(1); });
