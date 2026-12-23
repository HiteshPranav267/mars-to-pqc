// Prints one table row per finished LibreLane run.
// Usage: node asic/summary.mjs FOLDER     docs/results/asic, or the WORK folder of run.sh
import fs from "fs";
import path from "path";

const work = process.argv[2];
const n = (v, digits) => (v === undefined || !Number.isFinite(Number(v)) ? "-" : Number(v).toFixed(digits));
console.log("| Run | Clock ns | Cells | Cell area um2 | Die area um2 | Slack slow ns | Slack typical ns | Worst hold ns | DRC | LVS | Antenna | Slew warnings | Capacitance warnings |");
console.log("|---|---|---|---|---|---|---|---|---|---|---|---|---|");
for (const run of fs.readdirSync(work).sort()) {
  const file = ["metrics.json", "asic/runs/run/final/metrics.json"].map((f) => path.join(work, run, f)).find(fs.existsSync);
  if (!file) continue;
  // LibreLane writes Infinity where there is no such path, which is not valid JSON.
  const m = JSON.parse(fs.readFileSync(file, "utf8").replace(/-?Infinity/g, "null"));
  // "ws" is the worst slack: time left over in the slowest path. Negative means too slow.
  const worst = (kind, corner) => Math.min(...Object.keys(m)
    .filter((k) => k.startsWith(`timing__${kind}__ws__corner:`) && k.includes(corner)).map((k) => Number(m[k])));
  const drc = m["magic__drc_error__count"] === undefined ? undefined
    : m["magic__drc_error__count"] + m["klayout__drc_error__count"] + m["route__drc_errors"];
  console.log(`| ${run} | ${run.split("-").pop()} | ${m["design__instance__count__stdcell"] ?? m["design__instance__count"]} | ` +
    `${n(m["design__instance__area__stdcell"] ?? m["design__instance__area"], 0)} | ${n(m["design__die__area"], 0)} | ` +
    `${n(worst("setup", "_ss_"), 2)} | ${n(worst("setup", "_tt_"), 2)} | ${n(worst("hold", ""), 2)} | ` +
    `${drc ?? "-"} | ${m["design__lvs_error__count"] ?? "-"} | ${m["route__antenna_violation__count"] ?? "-"} | ` +
    `${m["design__max_slew_violation__count"] ?? "-"} | ${m["design__max_cap_violation__count"] ?? "-"} |`);
}
