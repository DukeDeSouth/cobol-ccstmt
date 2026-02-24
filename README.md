# CCSTMT — Credit Card Statement Generator

A batch COBOL program that reads account and transaction files, calculates monthly interest, and produces formatted credit card statements.

Written from scratch for [GnuCOBOL](https://gnucobol.sourceforge.io/).

## What it does

- Reads an **account master file** (card number, name, credit limit, previous balance, APR)
- Reads a **transaction file** (purchases and payments for the billing period)
- Calculates **monthly interest** on carried balance (APR / 12, rounded to cents)
- Generates a **formatted statement** per account with line items, totals, and over-limit warnings

## Quick start

```bash
# Compile
cobc -x CCSTMT.cbl

# Run (reads ccstmt-acct.dat + ccstmt-tran.dat, writes ccstmt-stmt.rpt)
./CCSTMT

# View the output
cat ccstmt-stmt.rpt
```

## Sample output

```
================================================================================
  > John Q. Public
  Account:   4111222233334444  Credit Lim:     $5,000.00
  APR:       21.50%  Prev:     $1,500.00

  Date        Description                             Amount
                                              --------------
  2025-10-03  AMAZON.COM                            $125.99
  2025-10-07  SHELL OIL STATION 1847                 $45.00
  2025-10-15  PAYMENT - THANK YOU            -      $500.00
  2025-10-22  WHOLE FOODS MARKET #10042              $78.30
                                              --------------
  Purchases:                            $249.29
  Payments:                      -      $500.00
  Interest Charged:                      $26.88
  >>> NEW BALANCE:                    $1,276.17

================================================================================
```

An account that exceeds its credit limit gets a warning:

```
  >>> NEW BALANCE:                      $195.90
    *** ACCOUNT IS OVER CREDIT LIMIT ***
```

## File formats

### Account master (`ccstmt-acct.dat`)

| Position | Length | Field | Format |
|----------|--------|-------|--------|
| 1–16 | 16 | Card number | X(16) |
| 17–46 | 30 | Cardholder name | X(30) |
| 47–55 | 9 | Credit limit | 9(7)V99 |
| 56–64 | 9 | Previous balance | 9(7)V99 |
| 65–68 | 4 | Annual rate (APR) | 9(2)V99 |

Record length: 68 bytes. Must be sorted by card number.

### Transactions (`ccstmt-tran.dat`)

| Position | Length | Field | Format |
|----------|--------|-------|--------|
| 1–16 | 16 | Card number | X(16) |
| 17–26 | 10 | Date | X(10) YYYY-MM-DD |
| 27–56 | 30 | Description | X(30) |
| 57–63 | 7 | Amount | 9(5)V99 |
| 64 | 1 | Type | P=purchase, C=payment |

Record length: 64 bytes. Must be sorted by card number, then date.

## How it works

The program uses a classic **control break** pattern:

1. Read the next account
2. Calculate interest: `monthly_rate = APR / 1200`, `interest = prev_balance * monthly_rate` (rounded)
3. Print statement header
4. Process transactions while they belong to the current account
5. Compute new balance: `prev_balance + interest + purchases - payments`
6. Check against credit limit
7. Repeat until all accounts are processed

All monetary calculations use `COMPUTE ... ROUNDED` to avoid penny rounding errors.

## Requirements

- [GnuCOBOL](https://gnucobol.sourceforge.io/) 3.x or later
- That's it

## License

MIT
