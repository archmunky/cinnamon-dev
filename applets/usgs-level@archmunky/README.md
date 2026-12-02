# USGS Level (usgs-level@archmunky)

Cinnamon panel applet that shows the latest **gauge height** and **flow
(discharge)** for one USGS water monitoring site, with a kayak icon colored
by whether the level is good for paddling.

| Panel shows | Meaning |
|---|---|
| `3.82 ft @ 410 ft3/s` | Latest gauge height and flow (flow can be turned off) |
| `3.82 ft @ 410 ft3/s?` (dimmed) | Last fetch failed; still showing the last good reading |
| `?` | No data yet and the fetch failed |
| `Invalid site` | Site number isn't all digits |
| `…` | Fetch in progress |

The icon color comes from the gauge height and the thresholds in the settings:

| Icon | Gauge height |
|---|---|
| red | below **Too low**, or at/above **Too high** |
| orange | from **Too low** up to **Marginal** |
| yellow | above **Marginal**, up to **Good** |
| green | above **Good**, below **Too high** |
| plain | no reading |

The tooltip shows the site name, the reading with its level name, the time of
the reading, the site's coordinates and number, when the applet last updated,
and any error. Click the applet for **Refresh now** and **Open USGS site page**.

It refreshes every 60 minutes, and 2 seconds after you stop typing a new site
number.

Data: <https://waterservices.usgs.gov/nwis/iv/?format=json&sites=SITE>

## Settings

- **USGS site number**: the monitoring location ID from
  [waterdata.usgs.gov](https://waterdata.usgs.gov/) (default `03335000`).
- **Show label in panel**: turn off for icon only; the icon color still shows
  the level.
- **Show flow in panel label**: appends `@ <flow>` after the gauge height.
- **Icon thresholds**: gauge heights, in feet, for the red/orange/yellow/green
  boundaries above.

The applet assumes the site reports both flow and gauge height, in that order.
A site that reports only one of them shows `?` and a fetch error.

## Install

```bash
./install.sh
```

Then right-click the panel → **Applets** → find **USGS Level** → **+** to add it.

## Debug

Open Looking Glass (`Alt+F2`, type `lg`, Enter) → **Log** tab. Messages are
prefixed `[usgs-level@archmunky]`.
