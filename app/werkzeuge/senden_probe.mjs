// Selbsttest: benutzt den Code der Seite assets/web/senden.html so, wie es ein Handy täte.
//   node senden_probe.mjs ADRESSE CODE TEXT              lädt die Seite, verschlüsselt und schickt ab; schreibt die Antwortnummer
//   node senden_probe.mjs ADRESSE CODE --dateien A B …   schickt Dateien; schreibt je Datei, was die Seite dazu anzeigt
import {createHash, createHmac, createDecipheriv, randomBytes} from "node:crypto";
import {readFileSync} from "node:fs";
import {basename} from "node:path";
const [adresse, code, text, ...dateien] = process.argv.slice(2);
const netz = globalThis.fetch;
globalThis.fetch = (w, o) => netz(new URL(w, `http://${adresse}/`), o);
const r = await fetch("/");
const seite = await r.text();
const s = seite.slice(seite.indexOf("<script>") + 8, seite.indexOf("</script>"));
const teil = () => ({addEventListener() {}, append() {}, setAttribute() {}, remove() {}, style: {}, dataset: {}});
globalThis.document = {getElementById: teil, createElement: teil, documentElement: {}};
globalThis.addEventListener = () => {};
const {sha, dicht, weite, packe, schwung} = new Function(s + ";return {sha,dicht,weite,packe,schwung}")();
const gleich = (a, b, was) => { if (!Buffer.from(a).equals(Buffer.from(b))) { console.log("falsch:", was); process.exit(1); } };
for (const n of [0, 1, 55, 56, 63, 64, 65, 200]) {
	const m = new Uint8Array(n).map((_, i) => i * 7);
	gleich(sha(m), createHash("sha256").update(m).digest(), "SHA " + n);
}
for (const n of [0, 1, 15, 16, 17, 4097]) {
	const k = new Uint8Array(randomBytes(32)), mk = new Uint8Array(randomBytes(32)), m = new Uint8Array(randomBytes(n)), p = packe(weite(k), mk, "a/1/2/", m);
	const d = createDecipheriv("aes-256-cbc", k, p.slice(0, 16));
	gleich(Buffer.concat([d.update(p.slice(16, -32)), d.final()]), m, "AES " + n);
	gleich(p.slice(-32), createHmac("sha256", mk).update("a/1/2/").update(p.slice(0, -32)).digest(), "HMAC " + n);
}
if (text === "--dateien") {
	const l = dateien.map(p => ({f: new Blob([readFileSync(p)]), name: basename(p), da: 0, stand: "", el: {}, g: {}, i: {style: {}}}));
	const t = Date.now();
	try { await schwung(code, l); console.log(l.map(d => d.stand || "offen").join(" "), Date.now() - t); } catch (e) { console.log(e); }
} else {
	const a = await fetch("/senden", {method: "POST", body: dicht(code, text)});
	console.log(a.status);
}
