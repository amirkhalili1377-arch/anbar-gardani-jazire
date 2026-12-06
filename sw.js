/* Service Worker — اجرای آفلاین و نصب روی اندروید */
const CACHE_NAME = 'jazire-inventory-v3-3';
const CACHE_PREFIX = 'jazire-inventory-';

const APP_SHELL = [
    './',
    './index.html',
    './manifest.webmanifest',
    './brand-flower.svg',
    './assets/fonts/Yekan.woff2',
    './vendor/xlsx.full.min.js',
    './vendor/zxing.min.js',
    './icon-192.png',
    './icon-512.png',
    './icon-maskable-512.png',
    './apple-touch-icon.png',
    './branch1-demo/index.html'
];

self.addEventListener('install', event => {
    event.waitUntil(
        caches.open(CACHE_NAME)
            .then(cache => cache.addAll(APP_SHELL))
            .then(() => self.skipWaiting())
    );
});

self.addEventListener('activate', event => {
    event.waitUntil(
        caches.keys()
            .then(keys => Promise.all(
                keys.filter(key => key.startsWith(CACHE_PREFIX) && key !== CACHE_NAME).map(key => caches.delete(key))
            ))
            .then(() => self.clients.claim())
    );
});

self.addEventListener('fetch', event => {
    const request = event.request;

    if (request.method !== 'GET') return;

    const url = new URL(request.url);
    if (url.origin !== self.location.origin) return;

    // صفحه‌ها: اول شبکه، بعد کش (هر مسیر در صورت امکان برای آفلاین ذخیره شود)
    if (request.mode === 'navigate') {
        event.respondWith(
            fetch(request)
                .then(response => {
                    const copy = response.clone();
                    caches.open(CACHE_NAME).then(cache => cache.put(request, copy));
                    return response;
                })
                .catch(() => caches.match(request).then(cached => cached || caches.match('./index.html')))
        );
        return;
    }

    // فایل‌های ثابت نسخه‌دار: از کش بخوان تا آفلاین و کم‌مصرف باشد.
    event.respondWith(
        caches.match(request).then(cached => cached || fetch(request).then(response => {
            if (response && response.ok) {
                const copy = response.clone();
                caches.open(CACHE_NAME).then(cache => cache.put(request, copy));
            }
            return response;
        }))
    );
});
