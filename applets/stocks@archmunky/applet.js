// stocks@archmunky / stock-single@archmunky — stock prices from Yahoo Finance.
//
// Both applets share this file; only the config block below differs.

// ---- config (the only part that differs between the two applets) ----------
const UUID = 'stocks@archmunky';
const SYMBOLS_KEY = 'symbols';      // settings key holding the symbol list
const MAX_SYMBOLS = 20;             // the spark endpoint rejects more than 20
const TREND_ICON = false;           // show rising/falling icon (single symbol only)
const PLACEHOLDER = 'Stocks';
// ----------------------------------------------------------------------------

const Applet = imports.ui.applet;
const Mainloop = imports.mainloop;
const PopupMenu = imports.ui.popupMenu;
const Settings = imports.ui.settings;
const Soup = imports.gi.Soup;   // Cinnamon pins Soup 3.0 (js/ui/environment.js)
const GLib = imports.gi.GLib;
const Gio = imports.gi.Gio;
const St = imports.gi.St;

// v7/finance/quote now needs a cookie + crumb; spark doesn't, and takes many symbols.
const DATA_URL = 'https://query1.finance.yahoo.com/v7/finance/spark?range=1d&interval=1d&symbols=';
const PAGE_URL = 'https://finance.yahoo.com/quote/';
const STALE_OPACITY = 150;           // 0–255
const TIME_FMT = '%a %b %-d, %-l:%M %p %Z';
const UP_COLOR = '#4caf50';
const DOWN_COLOR = '#ef5350';
const SEPARATOR = '     ';

function log(msg) {
    global.log(`[${UUID}] ${msg}`);
}

function logError(msg) {
    global.logError(`[${UUID}] ${msg}`);
}

function fmtTime(dt) {
    return dt ? dt.to_local().format(TIME_FMT) : '?';
}

function esc(text) {
    return GLib.markup_escape_text(text, -1);
}

// "amd, rklb  ^gspc" -> { symbols: ['AMD', 'RKLB', '^GSPC'], invalid: [] }
function parseSymbols(text) {
    const symbols = [];
    const invalid = [];
    for (const raw of String(text || '').split(/[\s,;]+/)) {
        const sym = raw.trim().toUpperCase();
        if (!sym)
            continue;
        // Yahoo symbols: AMD, BRK-B, RY.TO, ^GSPC, BTC-USD, EURUSD=X
        if (!/^[A-Z0-9.^=-]+$/.test(sym))
            invalid.push(sym);
        else if (!symbols.includes(sym))
            symbols.push(sym);
    }
    return { symbols: symbols.slice(0, MAX_SYMBOLS), invalid, dropped: symbols.slice(MAX_SYMBOLS) };
}

class StocksApplet extends Applet.TextIconApplet {
    constructor(metadata, orientation, panelHeight, instanceId) {
        super(orientation, panelHeight, instanceId);

        this._quotes = [];          // last successfully parsed quotes, in requested order
        this._missing = [];         // requested symbols Yahoo returned nothing for
        this._fetchedAt = null;     // GLib.DateTime of last good load
        this._error = null;         // message from the most recent failed load
        this._loading = false;
        this._cancellable = null;
        this._timerId = 0;
        this._symbolsChangeTimerId = 0;
        this._labelMarkup = null;

        this._session = new Soup.Session({
            timeout: 30,
            user_agent: `${UUID.split('@')[0]}-cinnamon-applet/2.0`,
        });

        this.settings = new Settings.AppletSettings(this, metadata.uuid, instanceId);
        this.settings.bind(SYMBOLS_KEY, 'symbolsText', this._onSymbolsChanged);
        this.settings.bind('refresh-interval', 'refreshMinutes', this._restartTimer);
        this.settings.bind('show-percent', 'showPercent', this._render);
        this.settings.bind('colorize', 'colorize', this._render);

        if (TREND_ICON)
            this.set_applet_icon_name('blank');
        else
            this.hide_applet_icon();

        this._buildMenu(orientation);
        this._render();
        this._refresh();
        this._restartTimer();
    }

    // Cinnamon re-sets the label from its plain text (e.g. on orientation
    // change), which would drop the colours; put the markup back.
    set_applet_label(text) {
        super.set_applet_label(text);
        if (this._labelMarkup && text)
            this._applet_label.clutter_text.set_markup(this._labelMarkup);
    }

    // ---- menu --------------------------------------------------------------

    _buildMenu(orientation) {
        this.menuManager = new PopupMenu.PopupMenuManager(this);
        this.menu = new Applet.AppletPopupMenu(this, orientation);
        this.menuManager.addMenu(this.menu);

        this._quoteSection = new PopupMenu.PopupMenuSection();
        this.menu.addMenuItem(this._quoteSection);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        const refreshItem = new PopupMenu.PopupIconMenuItem('Refresh now', 'view-refresh-symbolic',
            St.IconType.SYMBOLIC);
        refreshItem.connect('activate', () => this._refresh());
        this.menu.addMenuItem(refreshItem);
    }

    _fillMenu() {
        this._quoteSection.removeAll();
        if (this._quotes.length === 0) {
            const text = this._error ? `No data: ${this._error}` : (this._loading ? 'Loading…' : 'No data');
            this._quoteSection.addMenuItem(new PopupMenu.PopupMenuItem(text, { reactive: false }));
            return;
        }
        for (const q of this._quotes) {
            const item = new PopupMenu.PopupMenuItem(
                `${q.symbol}  ${this._fmtPrice(q)}  ${this._fmtChange(q, true)}   ${q.name}`);
            item.connect('activate', () => this._openPage(q.symbol));
            this._quoteSection.addMenuItem(item);
        }
    }

    _openPage(symbol) {
        const url = PAGE_URL + encodeURIComponent(symbol) + '/';
        try {
            Gio.app_info_launch_default_for_uri(url, global.create_app_launch_context());
        } catch (e) {
            logError(`Could not open ${url}: ${e.message}`);
        }
    }

    on_applet_clicked() {
        this.menu.toggle();
    }

    // ---- loading -----------------------------------------------------------

    _restartTimer() {
        if (this._timerId)
            Mainloop.source_remove(this._timerId);
        const minutes = Math.max(1, Number(this.refreshMinutes) || 15);
        this._timerId = Mainloop.timeout_add_seconds(minutes * 60, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
    }

    _onSymbolsChanged() {
        // Entry settings save on every keystroke; wait for typing to settle before refetching.
        if (this._symbolsChangeTimerId)
            Mainloop.source_remove(this._symbolsChangeTimerId);
        this._symbolsChangeTimerId = Mainloop.timeout_add_seconds(2, () => {
            this._symbolsChangeTimerId = 0;
            // Don't let old symbols' prices linger under the new list.
            this._quotes = [];
            this._missing = [];
            this._fetchedAt = null;
            this._error = null;
            this._refresh();
            return GLib.SOURCE_REMOVE;
        });
    }

    _refresh() {
        try {
            if (this._cancellable)
                this._cancellable.cancel();
            this._cancellable = null;

            const { symbols, invalid } = parseSymbols(this.symbolsText);
            if (invalid.length)
                logError(`ignoring invalid symbol(s): ${invalid.join(', ')}`);
            if (symbols.length === 0) {
                this._loading = false;
                this._error = 'No stock symbol set';
                this._render();
                return;
            }

            const cancellable = new Gio.Cancellable();
            this._cancellable = cancellable;
            this._loading = true;
            this._render();

            const url = DATA_URL + symbols.map(encodeURIComponent).join(',');
            const message = Soup.Message.new('GET', url);
            log(`fetching ${url}`);
            this._session.send_and_read_async(message, GLib.PRIORITY_DEFAULT, cancellable, (session, result) => {
                this._finishLoad(cancellable, symbols, () => {
                    const bytes = session.send_and_read_finish(result);
                    const status = message.get_status();
                    if (status === Soup.Status.NOT_FOUND)
                        throw new Error(`Yahoo has no data for ${symbols.join(', ')}`);
                    if (status !== Soup.Status.OK)
                        throw new Error(`HTTP ${status} ${message.get_reason_phrase() || ''}`.trim());
                    return bytes.get_data();
                });
            });
        } catch (e) {
            this._loading = false;
            this._error = e.message || String(e);
            logError(`refresh failed: ${this._error}`);
            this._render();
        }
    }

    // `readBytes` returns a Uint8Array or throws.
    _finishLoad(cancellable, symbols, readBytes) {
        if (this._cancellable !== cancellable)
            return;     // superseded by a newer request
        this._cancellable = null;
        this._loading = false;
        try {
            const json = JSON.parse(new TextDecoder('utf-8').decode(readBytes()));
            const bySymbol = this._parse(json);
            this._quotes = symbols.filter(s => bySymbol.has(s)).map(s => bySymbol.get(s));
            this._missing = symbols.filter(s => !bySymbol.has(s));
            if (this._quotes.length === 0)
                throw new Error(`Yahoo has no data for ${symbols.join(', ')}`);
            this._fetchedAt = GLib.DateTime.new_now_utc();
            this._error = null;
            log(`loaded ${this._quotes.map(q => `${q.symbol}=${q.price}`).join(' ')}`);
        } catch (e) {
            if (e instanceof GLib.Error && e.matches(Gio.IOErrorEnum, Gio.IOErrorEnum.CANCELLED))
                return;
            this._error = e.message || String(e);
            logError(`load failed: ${this._error}`);
        }
        this._render();
    }

    // Returns Map(symbol -> quote). Symbols Yahoo doesn't know are simply absent.
    _parse(json) {
        const spark = json.spark;
        if (!spark || spark.error)
            throw new Error(spark && spark.error ? spark.error.description : 'Unexpected response');
        const quotes = new Map();
        for (const r of spark.result || []) {
            const meta = r.response && r.response[0] && r.response[0].meta;
            if (!meta || typeof meta.regularMarketPrice !== 'number')
                continue;
            const price = meta.regularMarketPrice;
            const prev = meta.chartPreviousClose ?? meta.previousClose;
            const change = typeof prev === 'number' ? price - prev : NaN;
            quotes.set(String(r.symbol).toUpperCase(), {
                symbol: meta.symbol || r.symbol,
                name: meta.shortName || meta.longName || r.symbol,
                currency: meta.currency || '',
                price,
                change,
                percent: prev ? change / prev * 100 : NaN,
                decimals: Math.max(2, meta.priceHint || 2),
                marketTime: meta.regularMarketTime || 0,    // unix seconds
            });
        }
        return quotes;
    }

    // ---- display -----------------------------------------------------------

    _fmtPrice(q) {
        return q.price.toFixed(q.decimals);
    }

    _fmtChange(q, both = false) {
        if (isNaN(q.change))
            return '?';
        const sign = q.change > 0 ? '+' : (q.change < 0 ? '−' : '');
        const abs = `${sign}${Math.abs(q.change).toFixed(q.decimals)}`;
        const pct = `${sign}${Math.abs(q.percent).toFixed(2)}%`;
        if (both)
            return `${abs} (${pct})`;
        return this.showPercent ? pct : abs;
    }

    _render() {
        const stale = this._quotes.length > 0 && this._error !== null;
        let plain, markup = null;

        if (this._quotes.length === 0) {
            plain = this._error ? '?' : (this._loading ? '…' : PLACEHOLDER);
        } else {
            const parts = this._quotes.map(q => {
                const head = `${q.symbol} ${this._fmtPrice(q)} `;
                const change = this._fmtChange(q);
                const color = q.change > 0 ? UP_COLOR : (q.change < 0 ? DOWN_COLOR : null);
                return {
                    plain: head + change,
                    markup: esc(head) + (this.colorize && color
                        ? `<span foreground="${color}">${esc(change)}</span>` : esc(change)),
                };
            });
            plain = parts.map(p => p.plain).join(SEPARATOR) + (stale ? '?' : '');
            markup = parts.map(p => p.markup).join(SEPARATOR) + (stale ? '?' : '');
        }

        if (TREND_ICON) {
            const q = this._quotes[0];
            this.set_applet_icon_name(!q || isNaN(q.change) || q.change === 0 ? 'blank'
                : (q.change > 0 ? 'rising' : 'falling'));
            this._applet_icon.opacity = stale ? STALE_OPACITY : 255;
        }

        this._labelMarkup = markup;
        this.set_applet_label(plain);
        this._applet_label.opacity = stale ? STALE_OPACITY : 255;

        this._fillMenu();
        this.set_applet_tooltip(this._buildTooltip());
    }

    _buildTooltip() {
        const lines = [];
        let marketTime = 0;
        for (const q of this._quotes) {
            lines.push(`${q.symbol} (${q.name}): ${this._fmtPrice(q)} ${q.currency}, ${this._fmtChange(q, true)}`);
            marketTime = Math.max(marketTime, q.marketTime);
        }
        if (marketTime)
            lines.push(`Market time: ${fmtTime(GLib.DateTime.new_from_unix_utc(marketTime))}`);
        if (this._missing.length)
            lines.push(`No data for: ${this._missing.join(', ')}`);
        const { invalid, dropped } = parseSymbols(this.symbolsText);
        if (invalid.length)
            lines.push(`Invalid symbol(s): ${invalid.join(', ')}`);
        if (dropped.length)
            lines.push(`Over the ${MAX_SYMBOLS}-symbol limit, not shown: ${dropped.join(', ')}`);
        if (this._fetchedAt)
            lines.push(`Updated: ${fmtTime(this._fetchedAt)}`);
        if (this._error)
            lines.push(`⚠ Last fetch failed: ${this._error}`);
        if (lines.length === 0)
            lines.push('Loading…');
        return lines.join('\n');
    }

    // ---- teardown ----------------------------------------------------------

    on_applet_removed_from_panel() {
        if (this._timerId) {
            Mainloop.source_remove(this._timerId);
            this._timerId = 0;
        }
        if (this._symbolsChangeTimerId) {
            Mainloop.source_remove(this._symbolsChangeTimerId);
            this._symbolsChangeTimerId = 0;
        }
        if (this._cancellable) {
            this._cancellable.cancel();
            this._cancellable = null;
        }
        this._session.abort();
        this.settings.finalize();
    }
}

function main(metadata, orientation, panelHeight, instanceId) {
    return new StocksApplet(metadata, orientation, panelHeight, instanceId);
}
