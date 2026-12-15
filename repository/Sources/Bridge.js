(() => {
    const browserFetch = window.fetch.bind(window);
    const listeners = new Map();
    const options = new Map();
    const emit = event => listeners.get('mpv')?.forEach(callback => callback(event));
    const property = (name, value) => emit({event: 'property-change', name, value});
    let video;
    let startAt = 0;
    const position = () => {
        if (!video) return;
        for (const edge of ['left', 'right', 'top', 'bottom']) {
            video.style[edge] = (Number(options.get('video-margin-ratio-' + edge)) || 0) * 100 + '%';
        }
        video.style.width = 'calc(100% - ' + video.style.left + ' - ' + video.style.right + ')';
        video.style.height = 'calc(100% - ' + video.style.top + ' - ' + video.style.bottom + ')';
    };
    const load = address => {
        const url = new URL(address);
        if (url.protocol !== 'https:' || url.username || url.password) {
            throw new Error('Unsupported video address');
        }
        video?.remove();
        video = document.createElement('video');
        const current = video;
        video.playsInline = true;
        Object.assign(video.style, {
            position: 'fixed', zIndex: '0', pointerEvents: 'none',
            objectFit: options.get('panscan') === '1' ? 'cover' : 'contain'
        });
        document.documentElement.style.background = '#000';
        const root = document.getElementById('root');
        root.style.position = 'relative';
        root.style.zIndex = '1';
        // Parky's fullscreen layout hides preceding siblings of the root.
        // Keep the video after it in the DOM and behind it in the paint order.
        root.after(video);
        position();
        video.addEventListener('loadedmetadata', () => {
            if (startAt > 0 && Number.isFinite(current.duration)) {
                current.currentTime = Math.min(startAt, current.duration);
            }
            property('duration', Number.isFinite(current.duration) ? current.duration : 0);
            property('track-list', [{type: 'video', selected: true,
                'demux-w': current.videoWidth, 'demux-h': current.videoHeight}]);
            emit({event: 'playback-restart'});
        });
        video.addEventListener('timeupdate', () => {
            property('time-pos', current.currentTime);
            if (current.buffered.length) {
                property('demuxer-cache-time', current.buffered.end(current.buffered.length - 1));
            }
        });
        video.addEventListener('waiting', () => property('paused-for-cache', true));
        video.addEventListener('canplay', () => property('paused-for-cache', false));
        video.addEventListener('ended', () => property('eof-reached', true));
        video.addEventListener('error', () => {
            const error = 'WebKit could not play this source (code ' + (current.error?.code ?? 0) + ').';
            webkit.messageHandlers.desktop.postMessage({method: 'playback.diagnostic', args: [error]}).catch(() => {});
            emit({event: 'end-file', reason: 4, error});
        });
        video.src = url.href;
        if (options.get('pause') !== 'yes') video.play().catch(() => {});
    };
    const mpv = (method, [name, value]) => {
        if (method === 'mpv.command') {
            if (name === 'loadfile') load(value);
            if (name === 'stop' && video) {
                video.pause();
                video.removeAttribute('src');
                video.load();
                video.remove();
                video = null;
            }
            if (name === 'seek' && video) video.currentTime = Number(value);
        }
        if (method === 'mpv.set') {
            options.set(name, value);
            if (name === 'start') startAt = Number(value) || 0;
            if (name.startsWith('video-margin-ratio-')) position();
            if (video && name === 'pause') {
                if (value === 'yes') video.pause();
                else video.play().catch(() => {});
            }
            if (video && name === 'speed') video.playbackRate = Number(value) || 1;
            if (video && name === 'volume') video.volume = Math.max(0, Math.min(1, Number(value) / 100));
            if (video && name === 'panscan') video.style.objectFit = value === '1' ? 'cover' : 'contain';
        }
        if (method === 'mpv.get') {
            if (name === 'seekable') return !!video?.seekable.length;
            if (name === 'duration') return video?.duration || 0;
            if (name === 'time-pos') return video?.currentTime || 0;
            if (name === 'pause') return video?.paused ?? true;
            if (name === 'video-params/w') return video?.videoWidth || 0;
        }
        return null;
    };
    let playerFullscreen = false;
    const call = (method, args = []) => {
        if (method === 'window.fullscreen') playerFullscreen = !!args[0];
        if (method.startsWith('mpv.')) return Promise.resolve().then(() => mpv(method, args));
        if (method === 'oldapp.read') return Promise.resolve(null);
        if (method === 'files.remove' || method === 'bundle.ok') return Promise.resolve(null);
        if (method === 'http.request' && args[0]?.url) {
            const request = args[0];
            const url = new URL(request.url, location.href);
            if (url.protocol === 'file:') return Promise.resolve({status: 404, url: url.href, headers: {}, body: ''});
            if (!['api.parky.mov', 'api.parky.watch', 'parky.mov', 'parky.watch',
                  'api.themoviedb.org', 'api.trakt.tv'].includes(url.hostname)) {
                return browserFetch(url, {method: request.method, headers: request.headers, body: request.body})
                    .then(async response => ({
                        status: response.status, url: response.url,
                        headers: Object.fromEntries(response.headers), body: await response.text()
                    }));
            }
        }
        return webkit.messageHandlers.desktop.postMessage({method, args});
    };
    window.parkyShell = {
        call,
        exitFullscreen() {
            if (playerFullscreen) {
                window.dispatchEvent(new KeyboardEvent('keydown', {key: 'f', cancelable: true}));
                playerFullscreen = false;
            }
        },
        on(name, callback) {
            const callbacks = listeners.get(name) ?? new Set();
            callbacks.add(callback);
            listeners.set(name, callbacks);
            return () => callbacks.delete(callback);
        }
    };
})();
