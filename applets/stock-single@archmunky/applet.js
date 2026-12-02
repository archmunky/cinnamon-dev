const UUID = 'stock-single@archmunky';
const Applet = imports.ui.applet;
const { AppletSettings } = imports.ui.settings;  // Needed for settings API
const Gio = imports.gi.Gio;
const Lang = imports.lang;
const Main = imports.ui.main;
const Mainloop = imports.mainloop;
const PopupMenu = imports.ui.popupMenu;
//const Settings = imports.ui.settings;
const Soup = imports.gi.Soup;

function MyApplet(orientation, panel_height, instance_id) {
    this._init(orientation, panel_height, instance_id);
}

// variables to store persistent data
var lastPriceUpdate = "Not checked",
    lastCheckResult = "Not checked",
    minutesBetweenChecks = 15;

// arrays
//const stocks = ["ASTR","RKLB"];

MyApplet.prototype = {
    __proto__: Applet.TextIconApplet.prototype,

    _init: function(orientation, panel_height, instance_id) {
        Applet.TextIconApplet.prototype._init.call(this, orientation, panel_height, instance_id);
        
        try {

            this.settings = new AppletSettings(this, UUID, this.instance_id);

            //var stock_symbol = this.settings.getValue("stock-symbol");
            this.settings.bind("stock-symbol", "stock_symbol", this.updateSymbol);

            //this.minutesBetweenChecks = this.settings.getValue("refreshInterval");
            //this.settings.bind("refreshInterval", "refreshinterval", this.updateRefreshInterval);

            this.set_applet_icon_name("blank");
            this.set_applet_label("Stock price tracker");
            this.set_applet_tooltip(_("Click here for detailed stock information"));

            this.keepUpdating = true;
            this.update();
        }
        catch (e) {
          this.logError("Init error: " + e);
        }
    },

    on_applet_clicked: function(event) {
        try {
            this.update();
        }
        catch (e) {
            this.logError("Click error: " + e);
        }
    },

    on_applet_removed_from_panel: function() {
        this.keepUpdating = false;
        if (this.timeout) Mainloop.source_remove(this.timeout);
        this.timeout = 0;
        this.settings.finalize();
    },

    update: function() {
        if (this.keepUpdating) {
            this.GetInfo();
            this.timeout = Mainloop.timeout_add_seconds(minutesBetweenChecks * 60, Lang.bind(this, this.update));
        }
    },

    GetInfo:function(){

        this.logInfo("Getting stock price for " + stock_symbol);

        let url = "https://query1.finance.yahoo.com/v7/finance/quote?symbols=" + stock_symbol;
        let _httpSession = new Soup.Session();
        let message = Soup.Message.new('GET', url);
        _httpSession.queue_message(message, Lang.bind(this,
            function (_httpSession, message) {

                // check for error from Yahoo
                if (message.status_code !== 200) {
                    this.logInfo("Yahoo Finance returned returned no stock price data");
                    lastCheckResult = "no stock data was returned";
                    this.setTooltip();
                    return this.keepUpdating;
                }

                // calculate last price update
                try {
                    let current = new Date();
                    let cDate = current.getFullYear() + '-' + (current.getMonth() + 1 < 10 ? '0' : '') + (current.getMonth() + 1) + '-' + current.getDate();
                    let cTime = (current.getHours() < 10 ? '0' : '') + current.getHours() + ":" + (current.getMinutes() < 10 ? '0' : '') + current.getMinutes() + ":" + (current.getSeconds() < 10 ? '0' : '') + current.getSeconds();
                    lastPriceUpdate = cDate + ' @ ' + cTime;
                    lastCheckResult = "Success";
                }
                catch (e) {
                    this.logError("Error calculating price update: " + e);
                    this.lastCheckResult = "Error calculating price update";
                    this.setTooltip();
                    return this.keepUpdating;
                }

                try {
                    let json = JSON.parse(message.response_body.data);

                    var sLabel = "";
                    sLabel += json.quoteResponse.result[0].symbol + "   ";
                    sLabel += json.quoteResponse.result[0].regularMarketPrice.toFixed(2) + "   ";
                    sLabel += json.quoteResponse.result[0].regularMarketChange.toFixed(2) + "   ";
                    sLabel += "     ";
                    sLabel += json.quoteResponse.result[1].symbol + "   ";
                    sLabel += json.quoteResponse.result[1].regularMarketPrice.toFixed(2) + "   ";
                    sLabel += json.quoteResponse.result[1].regularMarketChange.toFixed(2) + "   ";

                    this.setLabel(sLabel);
                    this.setTooltip();


                    // for (const key in json) {
                    //     if (Object.hasOwnProperty(key)){
                    //         this.logInfo("Key: " + key + "   Data" + json[key]);
                    //     }
                    // }


                    // stockSymbol = json.quoteResponse.result[0].symbol;
                    // stockPrice = json.quoteResponse.result[0].regularMarketPrice.toFixed(2);
                    // stockChange = json.quoteResponse.result[0].regularMarketChange.toFixed(2);

                    // if (stockChange < 0) { 
                    //     this.set_applet_icon_name("falling"); }
                    // else if (stockChange > 0) { 
                    //     this.set_applet_icon_name("rising"); }
                    // else {
                    //     this.set_applet_icon_name("blank");
                    // }
                    
                    // var sLabel = stockSymbol + "   " + stockPrice + "   " + stockChange;
                    // this.setLabel(sLabel);
                    
                    // this.setTooltip();

                    return this.keepUpdating;

                }
                catch (e) {
                    this.logError("JSON Parse error: " + e);
                    lastCheckResult = "Error parsing JSON";
                    setTooltip();
                    return this.keepUpdating;
                }

    
            }));
    }, 

    setLabel(info) {
        this.set_applet_label(info);
    },

    setTooltip() {
        this.set_applet_tooltip("Price updated: " + lastPriceUpdate + "\n" + "Last check result: " + lastCheckResult);
    },
    
    updateSymbol: function() {
        this.logInfo("Entering updateSymbol");
        var newSymbol = this.settings.getValue("stock-symbol");
        this.logInfo("newSymbol: " + newSymbol);
        this.stock_symbol = newSymbol;
        this.logInfo(this.stock_symbol);
        //this.update();
    },

    // updateRefreshInterval: function() {
    //     this.minutesBetweenChecks = this.settings-refreshinterval;
    //     this.update();
    // },

    logInfo: function(message) {
        global.log("[" + UUID + "] " + message);
    },
    
    logError: function(message) {
        global.logError("[" + UUID + "] " + message);
    }
   
};

function main(metadata, orientation, panel_height, instance_id) {
    return new MyApplet(orientation, panel_height, instance_id);
}
