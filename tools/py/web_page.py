# Usage: python3 tools/py/web_page.py Exports/web <out dir>  (after a "Web" export)
# Make a Godot web export publishable as a Claude page: the wasm and pack are shipped
# gzipped and base64-encoded in .txt files (the page host refuses .pck, .bin and .gz files
# and anything over 32 MiB, and the 4.6 wasm is 37 MB), and a fetch shim decodes and
# inflates them in the browser with DecompressionStream.
import pathlib, sys, gzip, shutil, base64, io
src, dst = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
dst.mkdir(parents=True, exist_ok=True)
for name in ["index.wasm", "index.pck"]:
    (dst / (name + ".gz.b64.txt")).write_bytes(base64.b64encode(gzip.compress((src / name).read_bytes(), 9)))
for name in ["index.js", "index.audio.worklet.js", "index.audio.position.worklet.js", "index.png", "index.icon.png", "index.apple-touch-icon.png"]:
    if (src / name).exists():
        shutil.copy(src / name, dst / name)
html = (src / "index.html").read_text()
shim = """<script>
(() => {
	const packed = {'index.wasm': ['index.wasm.gz.b64.txt', 'application/wasm'], 'index.pck': ['index.pck.gz.b64.txt', 'application/octet-stream']};
	const plain = window.fetch.bind(window);
	window.fetch = async (input, init) => {
		const url = typeof input === 'string' ? input : input.url;
		const hit = packed[url.split('/').pop().split('?')[0]];
		if (!hit) return plain(input, init);
		const r = await plain(hit[0], init);
		if (!r.ok) return r;
		// Shipped as gzip in base64 text, since the page host serves neither .pck nor a 37 MB .wasm.
		const b64 = await r.text();
		const bin = atob(b64.trim());
		const bytes = new Uint8Array(bin.length);
		for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
		const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
		return new Response(stream, {headers: {'Content-Type': hit[1]}});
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
