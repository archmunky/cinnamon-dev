# Timer Testing (timer-test@archmunky)

Scratch applet for checking that a `Mainloop` timer keeps firing in a Cinnamon
applet. It was written while debugging the refresh timers in the stock and
USGS applets.

Every 10 seconds it increments a counter and shows it in the panel as `#N`;
the tooltip shows the time of the last tick. If the counter stops going up,
the timer has died. Removing the applet from the panel stops the timer.

Clicking does nothing, and there are no settings.

`icons/` is a copy of the [usgs-level](../usgs-level@archmunky/) icons; this
applet only uses the stock `stock_alarm` and `view-refresh` theme icons.

## Install

```bash
./install.sh
```

Then right-click the panel → **Applets** → find **Timer Testing** → **+** to add it.
