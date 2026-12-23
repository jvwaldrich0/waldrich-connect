// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
import QtQuick

// Words, dates and colors that more than one place needs.
QtObject {
    readonly property var glyphs: ({ phone: "mobile", tablet: "tablet-android", laptop: "laptop-mac", desktop: "desktop-windows", tv: "tv" })
    function glyph(type) { return glyphs[type] ?? "devices-other"; }

    function plain(text) {
        return (text ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
    }
    function clock(ms) {
        const all = Math.max(0, Math.floor(ms / 1000)), hours = Math.floor(all / 3600);
        const two = n => String(n).padStart(2, "0");
        return (hours ? hours + ":" + two(Math.floor(all / 60) % 60) : Math.floor(all / 60)) + ":" + two(all % 60);
    }
    function hour(date) {
        return new Date(date).toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
    }
    function day(date) {
        const then = new Date(date), midnight = new Date();
        midnight.setHours(0, 0, 0, 0);
        const ago = Math.ceil((midnight - then) / 86400000);
        if (ago <= 0)
            return qsTr("Today");
        if (ago === 1)
            return qsTr("Yesterday");
        if (ago < 7)
            return then.toLocaleDateString(Qt.locale(), "dddd");
        return then.toLocaleDateString(Qt.locale(), Locale.ShortFormat);
    }
    function when(date) { // short, for a list
        return new Date(date).toDateString() === new Date().toDateString() ? hour(date) : day(date);
    }
    // The text of somebody else is never markup: only the addresses become links.
    function linked(text, color) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
            .replace(/\bhttps?:\/\/[^\s<]+[^\s<.,;:!?)]/g, url => `<a href="${url}" style="color:${color}">${url}</a>`).replace(/\n/g, "<br>");
    }
    function color(name) { // always the same for the same name
        let sum = 7;
        for (const c of name)
            sum = (sum * 31 + c.codePointAt(0)) % 100003;
        return Qt.hsla((sum % 12) / 12, 0.55, Theme.dark ? 0.6 : 0.46, 1);
    }
    function initial(name) {
        return [...(name || "?").replace(/^[^\p{L}\p{N}]+/u, "")][0]?.toUpperCase() ?? "#";
    }
}
