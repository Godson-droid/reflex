/* Independent verification of standing guard set C (canonical WETH/USDC).
 * Fresh process, fresh reads, in the style of verify-final.cjs.
 * Base reads alternate between two RPCs. */
const fs = require('fs');
const path = require('path');
const { ethers } = require('/home/hatch/workspace/reactive-omni/reflex/web/node_modules/ethers');
const DIR = __dirname;
const f = (v) => ethers.formatEther(v);
const DEMO = '0xFeBfC6A860840B58C0179Acace684c887c8D2fd3';
const OWNER = '0xfe332e01162D5408211DAAC305254E2456e5e437';
const baseA = new ethers.JsonRpcProvider('https://base-sepolia-rpc.publicnode.com');
const baseB = new ethers.JsonRpcProvider('https://sepolia.base.org');
const las = new ethers.JsonRpcProvider('https://lasna-rpc.rnk.dev/');
(async () => {
  const ev = JSON.parse(fs.readFileSync(path.join(DIR, 'evidence-set-c.json'), 'utf8'));
  const bp = baseA;
  const G = ev.guardian, C = ev.callback, A = ev.adapter, P = ev.pair, T = ev.token;
  const g = new ethers.Contract(G, ['function state() view returns (uint8)', 'function callbackContract() view returns (address)', 'function pair() view returns (address)', 'function sellToken0() view returns (bool)', 'function stopLossPrice() view returns (uint256)', 'function takeProfitPrice() view returns (uint256)'], las);
  const c = new ethers.Contract(C, ['function status() view returns (uint8)', 'function amount() view returns (uint256)', 'function stopLossPrice() view returns (uint256)', 'function takeProfitPrice() view returns (uint256)', 'function sellToken0() view returns (bool)'], bp);
  const ad = new ethers.Contract(A, ['function realPair() view returns (address)'], bp);
  const tk = new ethers.Contract(T, ['function allowance(address,address) view returns (uint256)', 'function balanceOf(address) view returns (uint256)'], bp);
  const weth = new ethers.Contract('0x4200000000000000000000000000000000000006', ['function balanceOf(address) view returns (uint256)'], bp);
  const pr = new ethers.Contract(P, ['function getReserves() view returns (uint112,uint112,uint32)'], bp);
  const [r0, r1] = await pr.getReserves();
  const code = await bp.getCode(C);
  const row = {
    id: ev.id, pair: P, token: T, symbol: ev.tokenMeta.symbol,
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
    reservesNow: { reserve0: f(r0), reserve1: f(r1), reserve0Raw: r0.toString(), reserve1Raw: r1.toString() },
    reservesPreArm: ev.reservesPreArm,
    band: ev.band, position: ev.acquisition,
  };
  row.reservesUnchangedSinceArming = row.reservesNow.reserve0 === ev.reservesPreArm.reserve0 && row.reservesNow.reserve1 === ev.reservesPreArm.reserve1;
  row.allChecksPass = row.guardianState === 1 && row.callbackStatus === 0
    && row.allowance === row.callbackAmount && row.callbackAmount === ev.band.position
    && BigInt(row.demoTokenBalance) >= BigInt(row.callbackAmount)
    && row.guardianSL === row.callbackSL && row.guardianTP === row.callbackTP
    && row.guardianSL === ev.band.stopLoss && row.guardianTP === ev.band.takeProfit
    && row.guardianCallback.toLowerCase() === C.toLowerCase() && row.guardianPair.toLowerCase() === P.toLowerCase()
    && row.adapterRealPair.toLowerCase() === P.toLowerCase() && Number(row.guardianLReact) >= 0.5
    && row.callbackCodeBytes === 5221 && row.guardianSellToken0 === row.callbackSellToken0
    && row.guardianSellToken0 === true;
  const out = {
    verifiedAt: new Date().toISOString(),
    set: row,
    balancesFinal: {
      demo: { baseETH: f(await baseB.getBalance(DEMO)), lasnaLREACT: f(await las.getBalance(DEMO)), usdc: ethers.formatUnits(await tk.balanceOf(DEMO), 6), weth: f(await weth.balanceOf(DEMO)) },
      owner: { lasnaLREACT: f(await las.getBalance(OWNER)) },
    },
  };
  console.log('guardianState', row.guardianState, 'callbackStatus', row.callbackStatus, 'lREACT', row.guardianLReact);
  console.log('guardianSL==callbackSL', row.guardianSL === row.callbackSL, 'guardianTP==callbackTP', row.guardianTP === row.callbackTP);
  console.log('adapterRealPair==pair', row.adapterRealPair.toLowerCase() === P.toLowerCase());
  console.log('allowance==callbackAmount==position', row.allowance === row.callbackAmount && row.callbackAmount === ev.band.position);
  console.log('demoBalance>=amount', BigInt(row.demoTokenBalance) >= BigInt(row.callbackAmount));
  console.log('callbackCodeBytes', row.callbackCodeBytes, 'sellToken0 g/c', row.guardianSellToken0, row.callbackSellToken0);
  console.log('reservesUnchangedSinceArming', row.reservesUnchangedSinceArming, 'reservesNow raw', row.reservesNow.reserve0Raw, row.reservesNow.reserve1Raw);
  console.log('balancesFinal', JSON.stringify(out.balancesFinal));
  console.log('ALL CHECKS PASS:', row.allChecksPass);
  fs.writeFileSync(path.join(DIR, 'verification-set-c.json'), JSON.stringify(out, null, 2));
  console.log('WROTE verification-set-c.json');
  if (!row.allChecksPass) process.exit(1);
})().catch(e => { console.error('ERR', e.message.slice(0, 400)); process.exit(1); });
