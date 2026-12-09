/* Installation and release updates; no account data is stored here. */
(() => {
  'use strict';
  const release = '__BIMO_RELEASE__'; // Stamped by tool/build_pwa.py.
  const banner = document.getElementById('pwa-banner');
  const message = document.getElementById('pwa-message');
  const action = document.getElementById('pwa-action');
  const dismiss = document.getElementById('pwa-dismiss');
  let installPrompt;
  let updateAvailable = false;
  let reloadRequested = false;
  let registration;
  let updateCheckAt = 0;
  const standalone = () => window.matchMedia('(display-mode: standalone)').matches || navigator.standalone;

  function show(text, label, callback) {
    message.textContent = text;
    action.textContent = label;
    action.disabled = false;
    action.onclick = callback;
    banner.hidden = false;
  }
  dismiss.onclick = () => { banner.hidden = true; };
  window.addEventListener('appinstalled', () => {
    installPrompt = null;
    if (!updateAvailable) banner.hidden = true;
  });
  window.addEventListener('beforeinstallprompt', (event) => {
    event.preventDefault();
    installPrompt = event;
    if (standalone() || updateAvailable) return;
    show('Keep Bimo nearby. Install BIM Sign on your home screen.', 'Install', async () => {
      const prompt = installPrompt;
      if (!prompt) return;
      installPrompt = null;
      banner.hidden = true;
      await prompt.prompt();
    });
  });

  if (window.top !== window.self) {
    show('Open BIM Sign in its own window to install it.', 'Open app', () => {
      window.open(new URL('./', document.baseURI).href, '_blank', 'noopener');
    });
  } else if (!standalone() && (/iPad|iPhone|iPod/.test(navigator.userAgent) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1))) {
    show('To install BIM Sign, open the browser Share menu and choose Add to Home Screen.', 'Got it', () => {
      banner.hidden = true;
    });
  }

  function offerUpdate(worker) {
    updateAvailable = true;
    show('A new BIM Sign version is ready. Finish your lesson before updating.', 'Update now', () => {
      reloadRequested = true;
      if (worker && worker.state === 'installed') {
        action.disabled = true;
        message.textContent = 'Applying update…';
        worker.postMessage({type: 'ACTIVATE_UPDATE'});
      } else {
        window.location.reload();
      }
    });
  }

  // Flutter development builds do not register a worker or cache source files.
  if (release.startsWith('__') || !('serviceWorker' in navigator) || !window.isSecureContext) return;
  let hadController = Boolean(navigator.serviceWorker.controller);
  navigator.serviceWorker.addEventListener('controllerchange', () => {
    if (reloadRequested) {
      window.location.reload();
    } else if (hadController) {
      // Another tab accepted the update. Don't interrupt this tab's lesson.
      offerUpdate(null);
    }
    hadController = true;
  });

  async function checkUpdate() {
    if (!registration || !navigator.onLine || document.visibilityState !== 'visible') return;
    const now = Date.now();
    if (now - updateCheckAt < 60000) return;
    updateCheckAt = now;
    try { await registration.update(); } catch (_) { /* Retry when online. */ }
  }

  navigator.serviceWorker.register(new URL('bimo-sw.js', document.baseURI), {updateViaCache: 'none'})
    .then((reg) => {
      registration = reg;
      if (reg.waiting) offerUpdate(reg.waiting);
      reg.addEventListener('updatefound', () => {
        const worker = reg.installing;
        if (!worker) return;
        worker.addEventListener('statechange', () => {
          if (worker.state === 'installed' && navigator.serviceWorker.controller) offerUpdate(worker);
        });
      });
      document.addEventListener('visibilitychange', checkUpdate);
      window.addEventListener('online', checkUpdate);
      window.setInterval(checkUpdate, 5 * 60 * 1000);
    })
    .catch(() => { /* The online app still works if caching is unavailable. */ });
})();
