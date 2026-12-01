# ADR 001: Integer Paise Money Value Type

- **Status:** Accepted
- **Context:** Market ticks, order value calculations (`qty * LTP`), weighted average cost, and portfolio P&L involve decimal INR values (₹0.05 tick increments). IEEE-754 `double` arithmetic introduces visible drift (e.g., `0.1 + 0.2 != 0.3` and cumulative rounding errors across repeated buys).
- **Decision:** Store all monetary values as integer paise (`1 INR = 100 paise`) in an immutable `Money` value type, using `BigInt` half-up rounding only when dividing total cost by quantity for display `averageCost`.
- **Consequences:** Zero floating-point drift in wallet debits, order totals, holdings cost basis, and aggregate P&L sums.
