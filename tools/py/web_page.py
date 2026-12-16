# Usage: python3 tools/py/web_page.py Exports/web <out dir>  (after a "Web" export)
# Make a Godot web export publishable as a Claude page: the wasm and pack are shipped
# gzipped as .bin files (the page host refuses .wasm over 32 MiB and .pck files) and a
# fetch shim inflates them in the browser with DecompressionStream.
import pathlib, sys, gzip, shutil
src, dst = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
dst.mkdir(parents=True, exist_ok=True)
for name in ["index.wasm", "index.pck"]:
    with open(src / name, "rb") as f, gzip.open(dst / (name + ".gz.bin"), "wb", 9) as g:
        shutil.copyfileobj(f, g)
for name in ["index.js", "index.audio.worklet.js", "index.audio.position.worklet.js", "index.png", "index.icon.png", "index.apple-touch-icon.png"]:
    if (src / name).exists():
        shutil.copy(src / name, dst / name)
html = (src / "index.html").read_text()
shim = """<script>
(() => {
	const packed = {'index.wasm': ['index.wasm.gz.bin', 'application/wasm'], 'index.pck': ['index.pck.gz.bin', 'application/octet-stream']};
	const plain = window.fetch.bind(window);
	window.fetch = async (input, init) => {
		const url = typeof input === 'string' ? input : input.url;
		const hit = packed[url.split('/').pop().split('?')[0]];
		if (!hit) return plain(input, init);
		const r = await plain(hit[0], init);
		if (!r.ok) return r;
		return new Response(r.body.pipeThrough(new DecompressionStream('gzip')), {headers: {'Content-Type': hit[1]}});
	};
})();
</script>
\t\t<script src="index.js"></script>"""
assert html.count('<script src="index.js"></script>') == 1
html = html.replace('\t\t<script src="index.js"></script>', shim, 1)
html = html.replace('"ensureCrossOriginIsolationHeaders":true', '"ensureCrossOriginIsolationHeaders":false')
html = html.replace("<title>Typing Game 2026</title>", "<title>Typing Game</title>\n\t\t<meta name=\"claude:search\" content=\"A playable browser build of a top-down sci-fi typing shooter. You walk an astronaut through a space station and type the words that chase you to shoot them, across twelve levels with mini bosses, a final boss and end credits that fight back. Made in Godot.\">", 1)
(dst / "index.html").write_text(html)
print("ok", sorted(p.name for p in dst.iterdir()))
