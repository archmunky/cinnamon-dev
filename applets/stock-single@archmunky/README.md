# Stock Tracker Panel (stock-single@archmunky)

Cinnamon panel applet that shows the current price and the day's change for
one stock, from Yahoo Finance, with a rising/falling icon. Add several
instances (up to 5) for several stocks, or use
[stocks](../stocks@archmunky/) to show a list in one applet.

| Panel shows | Meaning |
|---|---|
| ↗ `AMD 463.70 +35.92` | Price and day's change; icon and change colour show direction |
| same, ending in `?` (dimmed) | Last fetch failed; still showing the last good price |
| `?` | No data yet and the fetch failed, unknown symbol, or no symbol set |
| `…` | First fetch in progress |

The tooltip shows the company name, price, currency, and change in both
currency and percent, plus the market time, when the applet last updated, and
any error. Click the applet for a menu: click the stock's row to open its Yahoo Finance
page, or **Refresh now**.

Data: `https://query1.finance.yahoo.com/v7/finance/spark?range=1d&interval=1d&symbols=AMD`.
This is an unofficial endpoint; Yahoo can change or block it without notice.

## Settings

- **Stock symbol to monitor**: a Yahoo Finance symbol (default `RKLB`).
  Indices (`^GSPC`), crypto (`BTC-USD`) and foreign listings (`RY.TO`) work too.
- **Update interval**: 1–360 minutes (default 15).
- **Show change as a percentage**: panel shows `+8.40%` instead of `+35.92`.
- **Colour the change green/red**.

## Install

```bash
./install.sh
```

Then right-click the panel → **Applets** → find **Stock Tracker Panel** → **+** to add it.

## Development

`applet.js` is shared with `stocks@archmunky`; only the config block at the
top differs. Change one and copy it to the other, keeping that block.

Logs: Looking Glass (`Alt+F2`, `lg`) → **Log** tab, prefixed `[stock-single@archmunky]`.
