// Sert le jeu Godot (dossier build/).
// Cloudflare refuse les fichiers > 25 MiB. Si index.wasm est trop gros, il est
// découpé en morceaux (index.wasm.part00, part01…) par tools/split_wasm.sh,
// et ce Worker les recolle à la volée : le jeu ne voit aucune différence.
export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (url.pathname === "/index.wasm") {
      const manifestRes = await env.ASSETS.fetch(new URL("/wasm-parts.json", url));
      if (!manifestRes.ok) {
        // Pas de découpage : fichier normal.
        return env.ASSETS.fetch(request);
      }
      const { parts } = await manifestRes.json();
      const { readable, writable } = new TransformStream();
      (async () => {
        try {
          for (const name of parts) {
            const res = await env.ASSETS.fetch(new URL("/" + name, url));
            if (!res.ok || !res.body) throw new Error("Morceau introuvable : " + name);
            await res.body.pipeTo(writable, { preventClose: true });
          }
          await writable.close();
        } catch (e) {
          await writable.abort(e);
        }
      })();
      return new Response(readable, {
        headers: {
          "Content-Type": "application/wasm",
          "Cache-Control": "public, max-age=86400",
        },
      });
    }

    return env.ASSETS.fetch(request);
  },
};
