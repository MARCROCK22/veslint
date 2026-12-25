new Intl.NumberFormat("en", {style: "currency"});
new Intl.DurationFormat("en", {hours: "numeric", seconds: "long"});
new Intl.Locale("en", {variants: "abcd"});
new Intl.NumberFormat("en", {style: Intl.NumberFormat.name});
new Intl.NumberFormat("en", {currency: Intl.supportedValuesOf("currency")[0]});
new Intl.NumberFormat("en", {style: (() => { throw new Error(); })()});
new Intl.NumberFormat("en", {style: {toString() { throw new Error(); }}});
