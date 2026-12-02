# Stocks Panel (stocks@archmunky)

Cinnamon panel applet that shows the current price and the day's change for a
list of up to 20 stocks, from Yahoo Finance. For a single stock with a
rising/falling icon, see [stock-single](../stock-single@archmunky/), which
shares this applet's code.

| Panel shows | Meaning |
|---|---|
| `AMD 463.70 +35.92     RKLB 58.19 −1.04` | Price and day's change per symbol; change is green when up and red when down |
| same, ending in `?` (dimmed) | Last fetch failed; still showing the last good prices |
| `?` | No data yet and the fetch failed, or no symbols set |
| `…` | First fetch in progress |

The tooltip shows each symbol's name, price, currency, and change in both
currency and percent, plus the latest market time, when the applet last
updated, and any error. It also lists symbols Yahoo had no data for, invalid
symbols, and symbols over the 20 limit. Click the applet for a menu with one row per
stock (click a row to open its Yahoo Finance page) and **Refresh now**.

Data: `https://query1.finance.yahoo.com/v7/finance/spark?range=1d&interval=1d&symbols=AMD,RKLB`.
This is an unofficial endpoint; Yahoo can change or block it without notice.
The applet's previous endpoint, `v7/finance/quote`, now requires a cookie and crumb.

## Settings

- **Stock symbols**: Yahoo Finance symbols separated by commas or spaces
  (default `RKLB`). Indices (`^GSPC`), crypto (`BTC-USD`), currencies
  (`EURUSD=X`) and foreign listings (`RY.TO`) work too. Up to 20.
- **Update interval**: 1–360 minutes (default 15).
- **Show change as a percentage**: panel shows `+8.40%` instead of `+35.92`.
- **Colour the change green/red**.

The day's change is the current price minus the previous close.

## Install

```bash
./install.sh
```

Then right-click the panel → **Applets** → find **Stocks Panel** → **+** to add it.

## Development

`applet.js` is shared with `stock-single@archmunky`; only the config block at
the top differs (UUID, settings key, symbol limit, trend icon). Change one and
copy it to the other, keeping that block.

Logs: Looking Glass (`Alt+F2`, `lg`) → **Log** tab, prefixed `[stocks@archmunky]`.
