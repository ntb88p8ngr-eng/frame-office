// Selbsttest: benutzt den Code der Seite assets/web/senden.html so, wie es ein Handy täte.
//   node senden_probe.mjs ADRESSE CODE TEXT   lädt die Seite, verschlüsselt und schickt ab; schreibt die Antwortnummer
import {createHash} from "node:crypto";
const [adresse, code, text] = process.argv.slice(2);
const r = await fetch(`http://${adresse}/`);
const seite = await r.text();
const s = seite.slice(seite.indexOf("<script>") + 8, seite.indexOf("</script>"));
globalThis.document = {getElementById: () => ({addEventListener() {}}), documentElement: {}};
const {sha, dicht} = new Function(s + ";return {sha,dicht}")();
for (const n of [0, 1, 55, 56, 63, 64, 65, 200]) {
	const m = new Uint8Array(n).map((_, i) => i * 7);
	if (Buffer.from(sha(m)).toString("hex") !== createHash("sha256").update(m).digest("hex")) { console.log("SHA falsch", n); process.exit(1); }
}
const a = await fetch(`http://${adresse}/senden`, {method: "POST", body: dicht(code, text)});
console.log(a.status);
