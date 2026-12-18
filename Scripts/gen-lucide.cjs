// Run from the repository root with the package directory described in docs/ui.md.
const fs = require("node:fs");
const path = require("node:path");
const modules = path.resolve(process.argv[2]);
const svgpath = require(path.join(modules, "svgpath"));
const font = fs.readFileSync(path.join(modules, "lucide-static/font/lucide.svg"), "utf8");
const mapping = fs.readFileSync("Tinycast/Platform/Images/Lucide.swift", "utf8");
const names = new Set([...mapping.split("static func asset")[0].matchAll(/^ +"[^"]+": "([a-z0-9-]+)"/gm)].map(m => m[1]));
const glyph = /<glyph glyph-name="([^"]+)"\s+unicode="[^"]+"\s+horiz-adv-x="1000" d="([^"]+)"/g;
const outlines = new Map([...font.matchAll(glyph)].map(m => [m[1], m[2]]));
const root = "Tinycast/Assets.xcassets/Lucide";

for (const name of names) {
    if (!outlines.has(name)) throw new Error(`Missing Lucide outline: ${name}`);
    const dir = `${root}/lucide-${name}.symbolset`;
    fs.mkdirSync(dir, { recursive: true });
    const contents = {
        info: { author: "xcode", version: 1 },
        symbols: [{ filename: name + ".svg", idiom: "universal" }]
    };
    fs.writeFileSync(dir + "/Contents.json", JSON.stringify(contents) + "\n");
    // Flip the 1000-unit font outline into a 110-unit square centred on the 70-unit cap height.
    const d = svgpath(outlines.get(name)).scale(0.11, -0.11).translate(0, 90).round(3).toString();
    fs.writeFileSync(dir + "/" + name + ".svg", `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 3300 2200">
<g id="Guides">
<line id="Baseline-S" x1="263" x2="3036" y1="600" y2="600"/>
<line id="Capline-S" x1="263" x2="3036" y1="530" y2="530"/>
<line id="Baseline-L" x1="263" x2="3036" y1="2000" y2="2000"/>
<line id="Capline-L" x1="263" x2="3036" y1="1930" y2="1930"/>
<line id="Baseline-M" x1="263" x2="3036" y1="1556" y2="1556"/>
<line id="Capline-M" x1="263" x2="3036" y1="1486" y2="1486"/>
<line id="left-margin-Regular-M" x1="1500" x2="1500" y1="1400" y2="1600"/>
<line id="right-margin-Regular-M" x1="1610" x2="1610" y1="1400" y2="1600"/>
</g>
<g id="Symbols"><g id="Regular-M" transform="translate(1500 1486)"><path d="${d}"/></g></g>
</svg>\n`);
}

// The picker includes the whole library. Keep one searchable record per outline, including aliases.
const source = path.join(modules, "lucide-static");
const tags = require(path.join(source, "tags.json"));
const codes = require(path.join(source, "font/codepoints.json"));
const entries = new Map();
for (const name of [...names, ...Object.keys(tags), ...Object.keys(codes).filter(key => outlines.has(key))]) {
    const code = codes[name];
    if (!code) throw new Error(`Missing Lucide codepoint: ${name}`);
    if (!entries.has(code)) entries.set(code, { name, code, terms: new Set() });
    const entry = entries.get(code);
    entry.terms.add(name);
    for (const term of tags[name] ?? []) entry.terms.add(term);
}

function dataset(name, file, data) {
    const dir = `${root}/${name}.dataset`;
    fs.mkdirSync(dir, { recursive: true });
    const contents = {
        info: { author: "xcode", version: 1 },
        data: [{ filename: file, idiom: "universal" }]
    };
    fs.writeFileSync(dir + "/Contents.json", JSON.stringify(contents) + "\n");
    fs.writeFileSync(dir + "/" + file, data);
}
const catalog = [...entries.values()].map(({name, code, terms}) => ({
    name, code, terms: [...terms].join(" ").toLowerCase()
}));
dataset("LucideCatalog", "catalog.json", JSON.stringify(catalog, null, 2) + "\n");
dataset("LucideFont", "lucide.ttf", fs.readFileSync(path.join(source, "font/lucide.ttf")));
