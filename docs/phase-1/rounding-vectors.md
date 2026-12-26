# Rounding rules and test vectors

> **Approved since (X-103, X-107):** invoice lines and discount shares round to whole rupees, half up, which replaces the
> to-the-paisa result of R1 for them. No vectors exist for this yet.
>
> **Note (24 December 2026):** the unit-conversion vectors still apply. Line amounts and return credits now round to whole rupees (X-103, X-110), so the R1 and R3 vectors below are history. Invoice-discount sharing, return credit on net value and weighted average cost are new and have **no vectors yet**.

**PROPOSAL — documentation only.** Nothing here is application code. The scripts that produced the results
below were scratch files outside the repository and are not committed.

## 1. What was checked, and a correction to an earlier claim

The second-pass audit said the half-up formula "appears in a `CHECK` and in the shared TypeScript". That was
wrong: **Phase 0 contains no money or rounding function.** `packages/shared` has no `paisa`, price or rounding
code (the only match for "money" is a comment in the permission list). The only formula that exists is the SQL
`CHECK` text in [tables.md](tables.md). So this pass did not compare two implementations; it **tested the
proposed formulas against an exact rational reference**, in four independent evaluations:

1. an exact reference (Python `Fraction`, round half up);
2. SQLite integer arithmetic (the `CHECK` expression), SQLite 3.53.1;
3. JavaScript `Number` (what a naive shared function would use);
4. JavaScript `BigInt`.

The implementation phase must put the vector list in section 5 into the shared package's tests **before** any
posting code is written, and the same list must be run against the real D1 database (checklist item R-1 in
[d1-validation-checklist.md](d1-validation-checklist.md)). Until then the shared function is a specification.

## 2. The rules

| #   | Rule                                               | Formula (all operands integers, `>= 0`)                                                                                                           |
| --- | -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| R1  | Line amount before discount                        | `gross = (qty_milli * unit_price_paisa + 500) / 1000` (integer division) = round half up to the paisa                                             |
| R2  | Quantity conversion (+Q snapshot)                  | `base = (2 * entered * factor_num + factor_den) / (2 * factor_den)` = round half up to one milli-unit                                             |
| R3  | Partial return credit (cumulative-difference rule) | `credit(r) = (2 * line_total * r + sold) / (2 * sold)`; the credit of one return line = `credit(returned_before + qty) - credit(returned_before)` |
| R4  | Proposed bounds (owner question Q-41)              | `qty_milli <= 100_000_000` (100,000 units) and `unit_price_paisa <= 10_000_000` (Rs 100,000 per unit)                                             |

Why R3: rounding each partial return separately can make the credits add up to more or less than the line
total. With the cumulative difference, **the credits of all returns of a line always sum to exactly the
line total** once everything is returned, and no return can ever credit more than was paid.

## 3. Results

| Check                                                                                                                     | Result                                                                                         |
| ------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| R1, SQLite integer division vs exact reference, 10,037 vectors (37 fixed + 10,000 seeded random) plus 90,000 stress cases | **0 mismatches**                                                                               |
| R1, JS `BigInt` vs reference, same sets                                                                                   | **0 mismatches**                                                                               |
| R1, JS `Number` `Math.floor((q*p+500)/1000)`, inside the proposed bounds (90,000 cases incl. constructed exact ties)      | **0 mismatches**                                                                               |
| R1, largest in-bounds intermediate `q*p+500`                                                                              | `1,000,000,000,000,500`, below `2^53 = 9,007,199,254,740,992`                                  |
| R1, JS `Number` for products beyond `2^53` (90,000 cases with `qty` and price up to `10^9`)                               | **1,778 mismatches** (floor-divide form) and 16,198 (remainder form): `Number` is unsafe there |
| R2, current `CHECK abs(base*den - entered*num)*2 <= den`                                                                  | **Defect:** accepts **two** different `base` values at every exact tie (79 of 693 cases)       |
| R2, proposed exact `CHECK base = (2*entered*num + den) / (2*den)`                                                         | 0 differences from the reference in 693 cases                                                  |
| R3, 176 random partial-return splits                                                                                      | Credits summed to the line total in all 176                                                    |
| R3 inside prototype #3 (return scenarios R3, R7, R12b, RT10, concurrency X5)                                              | Seal trigger `return_credit_mismatch` accepted the formula and rejected a wrong amount         |

## 4. Defects found by this check, and the corrections

| ID   | Defect                                                                                                                                                                                                  | Correction in the documents                                                                                                                          |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| F-31 | The +Q `CHECK` says "rounded half-up" but is written as a tolerance (`abs(...)*2 <= den`). At an exact tie both neighbouring integers satisfy it, so the database does **not** force the half-up value. | +Q now uses the exact equality R2. (Specified; the vector test shows R2 matches the reference. The corrected `CHECK` text itself was not run on D1.) |
| F-32 | `sale_items.line_total_paisa` had no `>= 0` check. With `line_total + discount = gross`, a discount larger than the gross amount gave a negative line total that the header checks could mask.          | `CHECK (line_total_paisa >= 0)` added to `sale_items`. Tested in SQLite (prototype #3, SL14: refused).                                               |
| F-33 | JavaScript `Number` silently rounds wrongly once `qty_milli * price` passes `2^53`; nothing bounded the operands.                                                                                       | Bounds R4 proposed as `CHECK`s (owner question Q-41) so that `Number` is exact; `BigInt` is the fallback if the owner wants larger limits.           |

## 5. Vectors (copy into the shared test in the implementation phase)

Format: `qty_milli`, `unit_price_paisa` → expected `gross_paisa` (rule R1). The rows cover exact ties (a half
paisa rounds **up**), values just below a tie, and the proposed bounds.

| qty_milli  | unit_price_paisa | expected gross_paisa | Note                                            |
| ---------- | ---------------- | -------------------- | ----------------------------------------------- |
| 1          | 1                | 0                    | 0.001 paisa                                     |
| 1          | 499              | 0                    | just below the tie                              |
| 1          | 500              | 1                    | exact tie rounds up                             |
| 1          | 501              | 1                    |                                                 |
| 1          | 999              | 1                    |                                                 |
| 1          | 1000             | 1                    |                                                 |
| 2          | 249              | 0                    | 0.498                                           |
| 2          | 250              | 1                    | exact tie                                       |
| 3          | 166              | 0                    | 0.498                                           |
| 3          | 167              | 1                    | 0.501                                           |
| 7          | 143              | 1                    | 1.001                                           |
| 333        | 3                | 1                    | 0.999                                           |
| 499        | 1                | 0                    | 0.499                                           |
| 500        | 1                | 1                    | exact tie                                       |
| 501        | 1                | 1                    |                                                 |
| 1000       | 1                | 1                    |                                                 |
| 1000       | 1000             | 1000                 | 1 unit at 10.00                                 |
| 1500       | 333              | 500                  | 1.5 units: 499.5 rounds up                      |
| 2500       | 100              | 250                  |                                                 |
| 999        | 999              | 998                  | product 998001, plus 500 = 998501, / 1000 = 998 |
| 12345      | 6789             | 83810                |                                                 |
| 5          | 99               | 0                    | 0.495                                           |
| 5          | 100              | 1                    | 0.5 exact tie                                   |
| 100000000  | 10000000         | 1000000000000        | proposed maximum line                           |
| 100000000  | 9999999          | 999999900000         |                                                 |
| 99999999   | 10000000         | 999999990000         |                                                 |
| 100000000  | 1                | 100000               |                                                 |
| 1          | 10000000         | 10000                |                                                 |
| 100000000  | 499              | 49900000             |                                                 |
| 999999999  | 10000000         | 9999999990000        | above the proposed bound; still exact           |
| 1000000000 | 100000000        | 100000000000000      | beyond bounds, `Number` still exact             |
| 1000000000 | 1000000000       | 1000000000000000     | beyond `2^53` intermediate: needs `BigInt`      |

Worked example, 999 x 999: the product is `998001`; adding 500 gives `998501`; integer division by 1000 gives `998`.
The exact value is 998.001 paisa, which is below the half-paisa tie, so rounding to the nearest paisa gives `998`.
The expected values in the table were produced by the exact reference and agree with the SQLite expression
`(qty_milli * unit_price_paisa + 500) / 1000` on every row.

**R2 (conversion) vectors:** `entered=1, num=1, den=2` → `1` (tie rounds up); `entered=3, num=1, den=2` →
`2`; `entered=5, num=1, den=2` → `3`; `entered=1, num=1, den=3` → `0`; `entered=2, num=1, den=3` → `1`.

**R3 (partial returns) examples:** a line sold for `10000` paisa, `3000` milli-units. Returning 1000, 1000, 1000
in turn credits `3333`, `3334`, `3333` (sum `10000`). Returning 1500 then 1500 credits `5000`, `5000`. Returning
1 then 2999 credits `3`, `9997` (sum `10000`).

## 6. Not tested

- The corrected R2 `CHECK` and the new `line_total_paisa >= 0` `CHECK` were not executed on D1; the vector
  checks ran as plain SQLite expressions.
- The bounds R4 are a proposal; they are not yet owner-approved (Q-41).
- Header and report totals (sums of line amounts) were not given separate vectors; they are integer sums.
- Percent and basis-point discounts are not part of v1 (line-level absolute discounts only).
