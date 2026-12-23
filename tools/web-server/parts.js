// Included inside Godot's Preloader. Keep Engine.startGame and onProgress intact.
// Only the two generated files use this path. Other requests still use Godot.
const bundles = __BUNDLES__;
async function loadBundle(file, size, raw) {
    const parts = bundles[file];
    const status = loadingFiles[file] = {
        loaded: 0, total: parts.reduce((sum, part) => sum + part.size, 0), done: false,
    };
    const dest = raw ? null : new Uint8Array(size);
    const abort = new AbortController();
    let nextPart = 0;

    async function download(part) {
        let best = 0;
        for (let attempt = 0; ; ++attempt) {
            if (abort.signal.aborted) throw abort.signal.reason;
            const request = new AbortController();
            const cancel = () => request.abort();
            const timeout = () => setTimeout(cancel, 45000);
            abort.signal.addEventListener('abort', cancel);
            let timer = timeout();
            try {
                const response = await fetch(part.name, {
                    signal: request.signal, cache: attempt ? 'reload' : 'default',
                });
                if (!response.ok) throw new Error('HTTP ' + response.status);
                const data = dest ? dest.subarray(part.offset, part.offset + part.size) : new Uint8Array(part.size);
                const reader = response.body.getReader();
                let pos = 0;
                while (true) {
                    const {done, value} = await reader.read();
                    if (done) break;
                    clearTimeout(timer);
                    timer = timeout();
                    data.set(value, pos);
                    pos += value.byteLength;
                    if (pos > best) {
                        status.loaded += pos - best;
                        best = pos;
                    }
                }
                if (pos !== data.byteLength) throw new Error('下载不完整');
                // Web Crypto is available on HTTPS and loopback. HTTP LAN
                // testing can still use the transfer size and gzip checks.
                if (globalThis.crypto && crypto.subtle) {
                    const hash = await crypto.subtle.digest('SHA-256', data);
                    const hex = Array.from(new Uint8Array(hash), b => b.toString(16).padStart(2, '0')).join('');
                    if (hex !== part.sha256) throw new Error('文件校验失败');
                }
                return data;
            } catch (error) {
                request.abort();
                if (attempt >= 2 || abort.signal.aborted) {
                    throw new Error('无法加载 ' + part.name + '，请检查网络并刷新重试。' + error.message);
                }
            } finally {
                clearTimeout(timer);
                abort.signal.removeEventListener('abort', cancel);
            }
            await new Promise(resolve => setTimeout(resolve, (attempt + 1) * 700));
        }
    }

    try {
        if (raw) {
            if (typeof DecompressionStream !== 'function') {
                throw new Error('浏览器不支持解压游戏文件，请升级浏览器后重试。');
            }
            const bytes = await download(parts[0]);
            const body = new Response(bytes).body.pipeThrough(new DecompressionStream('gzip'));
            return new Response(body, {headers: {'Content-Type': 'application/wasm'}});
        }
        // A single allocation even when requests finish out of order.
        async function worker() {
            while (nextPart < parts.length) await download(parts[nextPart++]);
        }
        await Promise.all([worker(), worker(), worker()]);
        return dest.buffer;
    } catch (err) {
        abort.abort();
        throw err;
    } finally {
        status.done = true;
    }
}
