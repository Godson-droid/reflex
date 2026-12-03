/* Portability note (added 3 Dec 2026): this copy runs from a clone of the
   repository with ethers installed (npm install ethers). It reads
   run-state.json and the forge build output (out/) from the extension root.
   The only changes from the original run script are the two path resolutions
   below (require('ethers') and DIR from this file's location); the logic is
   unchanged. */
/* Assertion note (3 Dec 2026): the script now enforces what it reads. It
   asserts the final state invariants (guardian Watching with two firings
   and two automatic rearms, callback Armed with two executions, vault
   holding one 10.0 tranche with a 10.0 standing allowance), asserts the
   Reactive relayer as the sender of all four Lasna proof transactions, and
   asserts equality with the committed verify-record.json outside the
   volatile fields listed in VOLATILE below. On any failure it prints
   VERIFICATION FAILED, exits 1, and does not overwrite the record. */
/* Independent verification reads for the continuous guard proof: fresh
   contract reads on both chains plus the sender of every Lasna reactive
   transaction (each must be the Reactive network, never the owner). */
const fs = require('fs');
const path = require('path');
const { ethers } = require('ethers');
const DIR = path.join(__dirname, '..');
const rec = JSON.parse(fs.readFileSync(path.join(DIR, 'run-state.json'), 'utf8'));
const recordPath = path.join(DIR, 'verify-record.json');
const expected = fs.existsSync(recordPath) ? JSON.parse(fs.readFileSync(recordPath, 'utf8')) : null;
const baseP = new ethers.JsonRpcProvider('https://sepolia.base.org');
const lasnaP = new ethers.JsonRpcProvider('https://lasna-rpc.rnk.dev/');
const art = (p) => JSON.parse(fs.readFileSync(path.join(DIR, 'out', p), 'utf8'));
const gArt = art('ReflexGuardianContinuous.sol/ReflexGuardianContinuous.json');
const cArt = art('ReflexCallbackContinuous.sol/ReflexCallbackContinuous.json');
const vArt = art('ReflexPositionVault.sol/ReflexPositionVault.json');
const G = rec.steps.guardian.guardian, C = rec.steps.callback.callback, V = rec.steps.vault.vault, P = rec.steps.pair.pair;
const OWNER = rec.owner;
const RELAYER = '0x038E06667e42782E571EaB20432b9237F9bD6B82';
/* Volatile fields: recorded in the output but not asserted against the
   committed record. These move with ordinary chain activity unrelated to
   the proof (balances drift with gas and rewards, the pair price and the
   guardian's last observed price move with any swap, the owner's Lasna
   nonce moves with any owner transaction, and verifiedAt is the read
   time itself). Every other field, including guardian.lastTriggerKind and
   guardian.callbackContract, must match the committed record exactly. */
const VOLATILE = new Set(['verifiedAt', 'guardian.balanceLREACT', 'guardian.lastPrice', 'callback.balanceETH', 'pairPrice', 'ownerLasnaNonceNow']);
function compareRecord(pathName, fresh, committed, failures) {
  if (VOLATILE.has(pathName)) return;
  if (fresh === committed) return;
  if (fresh && committed && typeof fresh === 'object' && typeof committed === 'object') {
    const keys = new Set([...Object.keys(fresh), ...Object.keys(committed)]);
    for (const k of keys) compareRecord(pathName ? pathName + '.' + k : k, fresh[k], committed[k], failures);
    return;
  }
  failures.push(`record mismatch at ${pathName}: committed record has ${JSON.stringify(committed)}, chain now reads ${JSON.stringify(fresh)}`);
}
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
  const failures = [];
  const check = (cond, msg) => { if (!cond) failures.push(msg); };
  check(out.guardian.state === 1, `guardian.state: expected 1 (Watching), got ${out.guardian.state}`);
  check(out.guardian.fireCount === 2, `guardian.fireCount: expected 2, got ${out.guardian.fireCount}`);
  check(out.guardian.autoRearmCount === 2, `guardian.autoRearmCount: expected 2, got ${out.guardian.autoRearmCount}`);
  check(out.callback.status === 0, `callback.status: expected 0 (Armed), got ${out.callback.status}`);
  check(out.callback.executionCount === 2, `callback.executionCount: expected 2, got ${out.callback.executionCount}`);
  check(out.vault.weth === '10.0', `vault.weth: expected "10.0", got ${JSON.stringify(out.vault.weth)}`);
  check(out.vault.standingAllowance === '10.0', `vault.standingAllowance: expected "10.0", got ${JSON.stringify(out.vault.standingAllowance)}`);
  for (const [k, s] of Object.entries(out.lasnaTxSenders)) {
    check(s.fromIsOwner === false, `lasnaTxSenders.${k}.fromIsOwner: expected false, got ${s.fromIsOwner}`);
    check(s.from.toLowerCase() === RELAYER.toLowerCase(), `lasnaTxSenders.${k}.from: expected the Reactive relayer ${RELAYER}, got ${s.from}`);
  }
  if (expected) compareRecord('', out, expected, failures);
  console.log(JSON.stringify(out, null, 2));
  if (failures.length) {
    console.log('VERIFICATION FAILED');
    for (const f of failures) console.log('- ' + f);
    process.exit(1);
  }
  console.log('VERIFICATION PASSED');
  fs.writeFileSync(recordPath, JSON.stringify(out, null, 2));
})().catch(e => { console.error('ERR', e.message.slice(0, 400)); process.exit(1); });
