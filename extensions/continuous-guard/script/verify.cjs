/* Portability note (added 3 Dec 2026): this copy runs from a clone of the
   repository with ethers installed (npm install ethers). It reads
   run-state.json and the forge build output (out/) from the extension root.
   The only changes from the original run script are the two path resolutions
   below (require('ethers') and DIR from this file's location); the logic is
   unchanged. */
/* Independent verification reads for the continuous guard proof: fresh
   contract reads on both chains plus the sender of every Lasna reactive
   transaction (each must be the Reactive network, never the owner). */
const fs = require('fs');
const path = require('path');
const { ethers } = require('ethers');
const DIR = path.join(__dirname, '..');
const rec = JSON.parse(fs.readFileSync(path.join(DIR, 'run-state.json'), 'utf8'));
const baseP = new ethers.JsonRpcProvider('https://sepolia.base.org');
const lasnaP = new ethers.JsonRpcProvider('https://lasna-rpc.rnk.dev/');
const art = (p) => JSON.parse(fs.readFileSync(path.join(DIR, 'out', p), 'utf8'));
const gArt = art('ReflexGuardianContinuous.sol/ReflexGuardianContinuous.json');
const cArt = art('ReflexCallbackContinuous.sol/ReflexCallbackContinuous.json');
const vArt = art('ReflexPositionVault.sol/ReflexPositionVault.json');
const G = rec.steps.guardian.guardian, C = rec.steps.callback.callback, V = rec.steps.vault.vault, P = rec.steps.pair.pair;
const OWNER = rec.owner;
(async () => {
  const g = new ethers.Contract(G, gArt.abi, lasnaP);
  const c = new ethers.Contract(C, cArt.abi, baseP);
  const v = new ethers.Contract(V, vArt.abi, baseP);
  const pair = new ethers.Contract(P, ['function getReserves() view returns (uint112,uint112)'], baseP);
  const [r0, r1] = await pair.getReserves();
  const out = {
    verifiedAt: new Date().toISOString(),
    guardian: {
      state: Number(await g.state()), fireCount: Number(await g.fireCount()), autoRearmCount: Number(await g.autoRearmCount()),
      lastPrice: Number(ethers.formatEther(await g.lastPrice())), lastTriggerKind: Number(await g.lastTriggerKind()),
      callbackContract: await g.callbackContract(), balanceLREACT: ethers.formatEther(await lasnaP.getBalance(G)),
    },
    callback: {
      status: Number(await c.status()), executionCount: Number(await c.executionCount()),
      balanceETH: ethers.formatEther(await baseP.getBalance(C)),
    },
    vault: { weth: ethers.formatEther(await v.balance()), standingAllowance: ethers.formatEther(await v.standingAllowance()) },
    pairPrice: Number(ethers.formatEther(r1)) / Number(ethers.formatEther(r0)),
    ownerLasnaNonceNow: await lasnaP.getTransactionCount(OWNER),
    lasnaTxSenders: {},
  };
  const lasnaTxs = {
    firing1Reactive: rec.proof.firing1.reactiveTx, rearm1: rec.proof.rearm1.autoRearmTx,
    firing2Reactive: rec.proof.firing2.reactiveTx, rearm2: rec.proof.rearm2.autoRearmTx,
  };
  for (const [k, h] of Object.entries(lasnaTxs)) {
    const tx = await lasnaP.getTransaction(h);
    out.lasnaTxSenders[k] = { hash: h, from: tx.from, to: tx.to, fromIsOwner: tx.from.toLowerCase() === OWNER.toLowerCase() };
  }
  console.log(JSON.stringify(out, null, 2));
  fs.writeFileSync(path.join(DIR, 'verify-record.json'), JSON.stringify(out, null, 2));
})().catch(e => { console.error('ERR', e.message.slice(0, 400)); process.exit(1); });
