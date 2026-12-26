import { describe, expect, it } from 'vitest';
import {
  MoneyError,
  discountShares,
  lineGross,
  parseQuantity,
  parseRupees,
  rateDiscount,
  returnCredit,
  roundToRupee,
  toSqlInteger,
} from './money';

const one = 1000n; // one unit in thousandths

describe('parsing', () => {
  it('turns typed text into integer paisa and thousandths without floating point', () => {
    expect(parseRupees('100.49')).toBe(10049n);
    expect(parseRupees('100.5')).toBe(10050n);
    expect(parseRupees('0.29')).toBe(29n);
    expect(parseRupees('1500')).toBe(150000n);
    expect(parseQuantity('2.125')).toBe(2125n);
  });

  it.each(['', '-1', '1.005', '1,000', '1e3', 'abc', '.5', '5.', '90071992547409.92'])(
    'refuses %j',
    (text) => {
      expect(() => parseRupees(text)).toThrow(MoneyError);
    },
  );
});

describe('whole-rupee rounding, half up', () => {
  it('Rs 100.49 is Rs 100 and Rs 100.50 is Rs 101', () => {
    expect(roundToRupee(parseRupees('100.49'))).toBe(10000n);
    expect(roundToRupee(parseRupees('100.50'))).toBe(10100n);
  });

  it('on invoice lines', () => {
    expect(lineGross(one, 10049n)).toBe(10000n);
    expect(lineGross(one, 10050n)).toBe(10100n);
    expect(lineGross(3000n, 3350n)).toBe(10100n); // 3 x 33.50 = 100.50
  });

  it('on percentage discounts', () => {
    expect(rateDiscount(1004900n, 100n)).toBe(10000n); // 1% of Rs 10,049
    expect(rateDiscount(1005000n, 100n)).toBe(10100n); // 1% of Rs 10,050
  });

  it('on invoice discount shares, which add up exactly', () => {
    const down = discountShares(20100n, [1004900n, 1005100n]); // first share 100.49
    expect(down).toEqual([10000n, 10100n]);
    const up = discountShares(20100n, [1005000n, 1005000n]); // first share 100.50
    expect(up).toEqual([10100n, 10000n]);
  });

  it('on return credits', () => {
    const credit = (net: bigint) =>
      returnCredit({
        lineNetPaisa: net,
        soldMilli: 100n * one,
        returnedSoFarMilli: one,
        creditInEffectPaisa: 0n,
      });
    expect(credit(1004900n)).toBe(10000n);
    expect(credit(1005000n)).toBe(10100n);
  });

  it('credits 3 units worth Rs 100 as 33, 34 and 33', () => {
    let inEffect = 0n;
    const credits = [1n, 2n, 3n].map((returned) => {
      const credit = returnCredit({
        lineNetPaisa: 10000n,
        soldMilli: 3n * one,
        returnedSoFarMilli: returned * one,
        creditInEffectPaisa: inEffect,
      });
      inEffect += credit;
      return credit;
    });
    expect(credits).toEqual([3300n, 3400n, 3300n]);
    expect(inEffect).toBe(10000n);
  });

  it('shares of any discount add up and never exceed their line', () => {
    let seed = 7n;
    const next = (max: bigint) => (seed = (seed * 48271n) % 2147483647n) % max;
    for (let run = 0; run < 2000; run++) {
      const lines = Array.from({ length: Number(next(6n)) + 1 }, () => (next(500n) + 1n) * 100n);
      const total = lines.reduce((a, b) => a + b, 0n);
      const discount = next(total / 100n + 1n) * 100n;
      const shares = discountShares(discount, lines);
      expect(shares.reduce((a, b) => a + b, 0n)).toBe(discount);
      shares.forEach((share, i) => expect(share >= 0n && share <= lines[i]!).toBe(true));
    }
  });

  it('refuses values that cannot be stored exactly', () => {
    expect(() => lineGross(10n ** 12n, 10n ** 9n)).toThrow('amount_too_large');
    expect(() => toSqlInteger(2n ** 53n)).toThrow('amount_too_large');
  });
});
