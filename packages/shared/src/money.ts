/**
 * Money and quantity arithmetic. Everything is BigInt: no floating-point arithmetic.
 * Money is whole paisa; quantity is thousandths of a unit.
 * Calculated invoice amounts are whole rupees, half a rupee rounding up (X-103, X-107, X-110).
 */

/** The largest whole number that can be passed to and read back from D1 exactly. */
const MAX_SAFE = BigInt(Number.MAX_SAFE_INTEGER);

export class MoneyError extends Error {}

function checked(value: bigint): bigint {
  if (value > MAX_SAFE || value < -MAX_SAFE) throw new MoneyError('amount_too_large');
  return value;
}

function nonNegative(...values: bigint[]): void {
  if (values.some((v) => v < 0n)) throw new MoneyError('negative_value');
}

/** Parses "1500", "100.5" or "100.50" into a scaled integer. Nothing else is accepted. */
function parseDecimal(text: string, places: number): bigint {
  const match = /^(\d+)(?:\.(\d+))?$/.exec(text.trim());
  const fraction = match?.[2] ?? '';
  if (!match || fraction.length > places) throw new MoneyError('invalid_number');
  return checked(BigInt(match[1] + fraction.padEnd(places, '0')));
}

/** Rupees typed by a user, as text, to paisa. */
export const parseRupees = (text: string): bigint => parseDecimal(text, 2);

/** A quantity typed by a user, as text, to thousandths. */
export const parseQuantity = (text: string): bigint => parseDecimal(text, 3);

/** numerator / denominator paisa, rounded half up to whole rupees. */
function toRupee(numerator: bigint, denominator: bigint): bigint {
  nonNegative(numerator);
  if (denominator <= 0n) throw new MoneyError('invalid_divisor');
  return checked(((2n * numerator + 100n * denominator) / (200n * denominator)) * 100n);
}

export const roundToRupee = (paisa: bigint): bigint => toRupee(paisa, 1n);

/** Invoice line amount: quantity x unit price. */
export function lineGross(qtyMilli: bigint, unitPricePaisa: bigint): bigint {
  nonNegative(qtyMilli, unitPricePaisa);
  return toRupee(qtyMilli * unitPricePaisa, 1000n);
}

/** A percentage discount given in basis points (100 = 1%). */
export function rateDiscount(amountPaisa: bigint, discountBps: bigint): bigint {
  nonNegative(amountPaisa, discountBps);
  if (discountBps > 10000n) throw new MoneyError('invalid_rate');
  return toRupee(amountPaisa * discountBps, 10000n);
}

/**
 * Shares an invoice discount over its lines by (gross - line discount), using running
 * totals so that the shares add up exactly to the discount.
 */
export function discountShares(discountPaisa: bigint, lineValues: readonly bigint[]): bigint[] {
  nonNegative(discountPaisa, ...lineValues);
  if (discountPaisa % 100n !== 0n) throw new MoneyError('discount_not_whole_rupees');
  const total = lineValues.reduce((sum, v) => sum + v, 0n);
  if (discountPaisa > total) throw new MoneyError('discount_above_lines');
  if (total === 0n) return lineValues.map(() => 0n);
  let running = 0n;
  let given = 0n;
  return lineValues.map((value) => {
    running += value;
    const share = toRupee(discountPaisa * running, total) - given;
    given += share;
    return share;
  });
}

/**
 * Credit for one return: line net x quantity returned so far / quantity sold, rounded,
 * less the credit already in effect for the line. Never below 0 or above the line net.
 */
export function returnCredit(input: {
  lineNetPaisa: bigint;
  soldMilli: bigint;
  returnedSoFarMilli: bigint;
  creditInEffectPaisa: bigint;
}): bigint {
  const { lineNetPaisa, soldMilli, returnedSoFarMilli, creditInEffectPaisa } = input;
  nonNegative(lineNetPaisa, soldMilli, returnedSoFarMilli, creditInEffectPaisa);
  if (returnedSoFarMilli > soldMilli) throw new MoneyError('returned_more_than_sold');
  const due = toRupee(lineNetPaisa * returnedSoFarMilli, soldMilli);
  const capped = due > lineNetPaisa ? lineNetPaisa : due;
  return capped > creditInEffectPaisa ? capped - creditInEffectPaisa : 0n;
}

/** For binding to D1. The SQL side must still CAST(? AS INTEGER) before arithmetic. */
export const toSqlInteger = (value: bigint): number => Number(checked(value));
