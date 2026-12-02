# DisplayKernel (displaykernel@archmunky)

Cinnamon panel applet that shows the running kernel release (for example
`6.17.0-42-generic`) as panel text. The tooltip shows the same value.

The release is read once, from `/proc/sys/kernel/osrelease`, when the applet
loads, so after a kernel update it keeps showing the old release until you
reboot, which is when the new kernel actually starts running. If the file
can't be read, it shows `unknown`.

No settings.

## Install

```bash
./install.sh
```

Then right-click the panel → **Applets** → find **DisplayKernel** → **+** to add it.
