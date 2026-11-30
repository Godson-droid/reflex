#!/usr/bin/env python3
"""Reflex evidence pack receipt totals verifier (added 2026-11-30).

A companion to verify-pack.py, written after an external critical
review pointed out that the original verifier's headline totals are
sums of the pack values it validated row by row, not sums of the
amounts decoded from the chain receipts themselves. This tool closes
that gap. It changes nothing in verify-pack.py and nothing in the
pack; it is an additional, read only check.

For every loop row and every fleet row in evidence-pack.json it
fetches the callback transaction receipt on Base Sepolia, finds the
Executed event emitted by the row's callback contract (the main
callback for loop rows, the position's own callback for fleet rows),
and decodes amountIn and amountOut as integers in token base units
(both tokens use 18 decimals, so one whole token is 10**18 base
units). The decoded integers are accumulated, separately for loops
and for the fleet and combined, giving receipt derived totals that
owe nothing to the pack's own fields.

The pack totals are computed independently from the pack fields
using exact decimal arithmetic: the JSON is parsed with
parse_float=Decimal, so every stored value enters the sum at exactly
the precision it is stored at, with no binary float accumulation.
The pack records its USDC amounts at full stored precision in the
pack itself; its published headline figures are those sums reported
at two decimal display precision.

Reconciliation policy (stated in advance and applied as written):
- The receipt derived WETH totals must equal the pack WETH totals
  exactly, in integer base units, for loops, for the fleet and
  combined. Every recorded execution sold exactly 10 WETH, so any
  difference here is a real discrepancy.
- The receipt derived USDC totals must agree with the pack USDC
  totals to within 0.01 USDC in total, for loops, for the fleet and
  combined. The pack's stored per row values are decimal renderings
  of the integer receipt amounts, and the original verifier already
  gates each row's amountOut within 0.01 USDC of its receipt, so a
  small aggregate rendering difference is expected and tolerated up
  to one cent in total; anything larger fails.
- Every row must yield exactly one Executed event from its callback
  contract in a successful callback receipt. A missing receipt, a
  failed receipt or a missing or duplicated event fails the run.

Both sets of totals and their exact differences are printed.
Exit code 0 means the policy held for loops, fleet and combined;
exit code 1 means it did not, or a row could not be checked.

Usage: python3 verify-receipt-totals.py [evidence-pack.json]
"""
import json, sys, time
from decimal import Decimal, getcontext
import requests

getcontext().prec = 60

BASE = 'https://sepolia.base.org'
CB = '0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0'.lower()
EXEC = '0xd85b04e957801b15659f520e902c6ca58689fded0098fcea0a864cf29dec361d'
SCALE = 10 ** 18
USDC_TOLERANCE_BASE = 10 ** 16  # 0.01 USDC in base units

S = requests.Session()

def rpc(url, method, params):
    for attempt in range(4):
        try:
            r = S.post(url, json={'jsonrpc': '2.0', 'id': 1, 'method': method, 'params': params}, timeout=30)
            d = r.json()
            if 'result' in d:
                return d['result']
        except Exception:
            pass
        time.sleep(1.5 * (attempt + 1))
    return None

def receipt(tx):
    return rpc(BASE, 'eth_getTransactionReceipt', [tx])

def words(data):
    return [int(data[i:i + 64], 16) for i in range(2, len(data), 64)]

def executed_amounts(cb_receipt, cb_addr):
    """Return (amountIn, amountOut) in base units from the single
    Executed event emitted by cb_addr, or an error string."""
    if not cb_receipt:
        return 'receipt fetch failed'
    if int(cb_receipt['status'], 16) != 1:
        return 'callback status not 1'
    ex = [g for g in cb_receipt['logs']
          if g['address'].lower() == cb_addr and g['topics'] and g['topics'][0] == EXEC]
    if not ex:
        return 'no Executed event'
    if len(ex) > 1:
        return f'{len(ex)} Executed events'
    w = words(ex[0]['data'])
    if len(w) < 4:
        return 'Executed data too short'
    return (w[2], w[3])

def fmt_tokens(base_units):
    """Exact token unit rendering of an integer or Decimal base unit amount."""
    return f"{Decimal(base_units) / Decimal(SCALE):f}"

def fmt_usdc(base_units):
    return f"{Decimal(base_units) / Decimal(SCALE):,.2f}"

def main():
    path = sys.argv[1] if len(sys.argv) > 1 else 'evidence-pack.json'
    with open(path) as f:
        pack = json.load(f, parse_float=Decimal)

    errors = []
    receipt_in = {'loops': 0, 'fleet': 0}
    receipt_out = {'loops': 0, 'fleet': 0}
    pack_in = {'loops': Decimal(0), 'fleet': Decimal(0)}
    pack_out = {'loops': Decimal(0), 'fleet': Decimal(0)}

    groups = (
        ('loops', pack['loops'], lambda row: CB, lambda row: f"loop {row['n']}"),
        ('fleet', pack['fleet'], lambda row: row['callback'].lower(), lambda row: f"fleet-{row['position']}"),
    )
    for name, rows, cb_of, label_of in groups:
        for i, row in enumerate(rows):
            pack_in[name] += Decimal(row['wethSold']) * SCALE
            pack_out[name] += Decimal(row['usdcSold']) * SCALE
            got = executed_amounts(receipt(row['callbackTx']), cb_of(row))
            if isinstance(got, str):
                errors.append((label_of(row), got))
            else:
                receipt_in[name] += got[0]
                receipt_out[name] += got[1]
            if (i + 1) % 100 == 0:
                print(f"  ... {name} {i + 1}/{len(rows)}", file=sys.stderr)

    print('Reconciliation policy: receipt derived WETH totals must equal the pack')
    print('WETH totals exactly in integer base units; receipt derived USDC totals')
    print('must agree with the pack USDC totals to within 0.01 USDC in total.')
    print()
    ok = True
    combined = {}
    for name in ('loops', 'fleet'):
        r_in, r_out = receipt_in[name], receipt_out[name]
        p_in, p_out = pack_in[name], pack_out[name]
        d_in = Decimal(r_in) - p_in
        d_out = Decimal(r_out) - p_out
        combined[name] = (r_in, r_out, p_in, p_out)
        print(f"{name}: rows checked {len(pack[name])}")
        print(f"  WETH in:  receipts {fmt_tokens(r_in)} ({r_in} base units)")
        print(f"            pack     {fmt_tokens(p_in)} ({p_in:f} base units)")
        print(f"            difference {fmt_tokens(d_in)} ({d_in:f} base units)")
        print(f"  USDC out: receipts {fmt_tokens(r_out)} ({r_out} base units)")
        print(f"            pack     {fmt_tokens(p_out)} ({p_out:f} base units)")
        print(f"            difference {fmt_tokens(d_out)} ({d_out:f} base units)")
        if d_in != 0:
            ok = False
            print(f"  POLICY FAIL: {name} WETH difference is not exactly zero")
        if abs(d_out) > USDC_TOLERANCE_BASE:
            ok = False
            print(f"  POLICY FAIL: {name} USDC difference exceeds 0.01 USDC in total")
    r_in = receipt_in['loops'] + receipt_in['fleet']
    r_out = receipt_out['loops'] + receipt_out['fleet']
    p_in = pack_in['loops'] + pack_in['fleet']
    p_out = pack_out['loops'] + pack_out['fleet']
    d_in = Decimal(r_in) - p_in
    d_out = Decimal(r_out) - p_out
    print('combined:')
    print(f"  WETH in:  receipts {fmt_tokens(r_in)} ({r_in} base units); pack {fmt_tokens(p_in)}; difference {fmt_tokens(d_in)}")
    print(f"  USDC out: receipts {fmt_tokens(r_out)} ({r_out} base units); pack {fmt_tokens(p_out)}; difference {fmt_tokens(d_out)}")
    print(f"  headline comparison: receipts {fmt_usdc(r_out)} USDC against pack {fmt_usdc(p_out)} USDC")
    if d_in != 0:
        ok = False
        print('  POLICY FAIL: combined WETH difference is not exactly zero')
    if abs(d_out) > USDC_TOLERANCE_BASE:
        ok = False
        print('  POLICY FAIL: combined USDC difference exceeds 0.01 USDC in total')
    if errors:
        ok = False
        print(f"ROW ERRORS ({len(errors)}):", errors[:20])
    if not ok:
        print('RECONCILIATION FAILED under the stated policy.')
        sys.exit(1)
    print('RECONCILED: receipt derived totals match the pack totals under the stated policy.')

if __name__ == '__main__':
    main()
