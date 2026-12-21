// Administrador del túnel HTTPS gratuito de Cloudflare (cloudflared) para acceso desde cualquier red móvil/Wi-Fi.
// Levanta el túnel automáticamente, verifica la propagación DNS y publica el enlace cifrado para el celular.
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const { CloudDiscoveryPublisher } = require('./cloudDiscovery');

const TRYCLOUDFLARE_REGEX = /https:\/\/[a-z0-9-]+\.trycloudflare\.com/i;

function resolveCloudflaredBin(configuredPath) {
  const candidates = [];
  if (configuredPath) candidates.push(configuredPath);
  candidates.push(
    path.resolve(__dirname, '../../bin/cloudflared.exe'),
    'cloudflared'
  );

  for (const c of candidates) {
    if (c === 'cloudflared') return c;
    if (fs.existsSync(c)) return c;
  }
  return null;
}

async function waitForDnsPropagation(urlStr, maxWaitMs = 20000) {
  let host;
  try {
    host = new URL(urlStr).hostname;
  } catch {
    return;
  }

  const deadline = Date.now() + maxWaitMs;
  while (Date.now() < deadline) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 3000);
    try {
      const res = await fetch(`https://cloudflare-dns.com/dns-query?name=${encodeURIComponent(host)}&type=A`, {
        headers: { Accept: 'application/dns-json' },
        signal: controller.signal,
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.Answer) && json.Answer.length > 0) {
          return;
        }
      }
    } catch {
      // Continuar esperando propagación DNS
    } finally {
      clearTimeout(timer);
    }
    await new Promise((r) => setTimeout(r, 1200));
  }
}

class CloudflareTunnelService {
  constructor({ port, binPath, tunnelToken, fixedPublicUrl, remoteKey }) {
    this.port = Number(port || 3000);
    this.binPath = resolveCloudflaredBin(binPath);
    this.tunnelToken = String(tunnelToken || '').trim();
    this.fixedPublicUrl = String(fixedPublicUrl || '').trim().replace(/\/+$/, '');
    this.remoteKey = String(remoteKey || '').trim();

    this.publisher = new CloudDiscoveryPublisher({ remoteKey: this.remoteKey });
    this.publicUrl = this.fixedPublicUrl || '';
    this.status = 'idle'; // idle | starting | active | disabled | error
    this.lastError = null;
    this._proc = null;
    this._stopping = false;
    this._restartTimer = null;
  }

  getInfo() {
    return {
      status: this.status,
      publicUrl: this.publicUrl || null,
      discoveryActive: Boolean(this.remoteKey && this.publisher.lastPublishedAt),
      lastPublishedAt: this.publisher.lastPublishedAt,
      error: this.lastError,
    };
  }

  start() {
    if (!this.binPath) {
      this.status = 'disabled';
      this.lastError = 'No se encontró cloudflared.exe';
      console.log('  [TÚNEL] Desactivado (no se encontró cloudflared.exe).');
      return;
    }

    this._stopping = false;
    this._launchProcess();
  }

  _launchProcess() {
    if (this._stopping) return;
    this.status = 'starting';
    this.lastError = null;

    const args = this.tunnelToken
      ? ['tunnel', '--no-autoupdate', 'run', '--token', this.tunnelToken]
      : ['tunnel', '--no-autoupdate', '--protocol', 'http2', '--url', `http://127.0.0.1:${this.port}`];

    try {
      this._proc = spawn(this.binPath, args, {
        stdio: ['ignore', 'pipe', 'pipe'],
        windowsHide: true,
      });
    } catch (err) {
      this.status = 'error';
      this.lastError = err.message;
      console.error('  [TÚNEL] Error al iniciar cloudflared:', err.message);
      return;
    }

    const handleOutput = (chunk) => {
      const text = chunk.toString('utf8');
      if (this.tunnelToken && this.fixedPublicUrl && this.status !== 'active') {
        if (text.includes('Registered tunnel connection')) {
          this._onUrlReady(this.fixedPublicUrl);
        }
        return;
      }

      const match = text.match(TRYCLOUDFLARE_REGEX);
      if (match && match[0] !== this.publicUrl) {
        this._onUrlReady(match[0]);
      }
    };

    this._proc.stdout.on('data', handleOutput);
    this._proc.stderr.on('data', handleOutput);

    this._proc.on('exit', (code) => {
      this._proc = null;
      if (this._stopping) return;
      this.status = 'error';
      this.lastError = `cloudflared finalizó (código ${code})`;
      console.warn(`  [TÚNEL] Conexión cerrada (código ${code}). Reintentando en 8 segundos...`);
      this._restartTimer = setTimeout(() => this._launchProcess(), 8000);
      if (typeof this._restartTimer.unref === 'function') {
        this._restartTimer.unref();
      }
    });
  }

  async _onUrlReady(url) {
    this.publicUrl = url.replace(/\/+$/, '');
    this.status = 'active';
    this.lastError = null;
    console.log(`  [TÚNEL] Enlace HTTPS activo: ${this.publicUrl}`);

    await waitForDnsPropagation(this.publicUrl, 18000);

    if (this.remoteKey) {
      const published = await this.publisher.announce(this.publicUrl);
      if (published) {
        console.log('  [TÚNEL] URL publicada en canal cifrado — tu celular se conectará desde cualquier red.');
      } else {
        console.warn('  [TÚNEL] No se pudo publicar la URL en el canal cifrado (revisa salida a Internet).');
      }
    }
  }

  stop() {
    this._stopping = true;
    this.publisher.stop();
    if (this._restartTimer) {
      clearTimeout(this._restartTimer);
      this._restartTimer = null;
    }
    if (this._proc) {
      try {
        this._proc.kill();
      } catch {
        // Ignorar si ya cerró
      }
      this._proc = null;
    }
  }
}

let activeTunnelInstance = null;

function setActiveTunnel(instance) {
  activeTunnelInstance = instance;
}

function getActiveTunnelInfo() {
  if (!activeTunnelInstance) {
    return {
      status: 'disabled',
      publicUrl: null,
      discoveryActive: false,
      lastPublishedAt: null,
      error: null,
    };
  }
  return activeTunnelInstance.getInfo();
}

module.exports = {
  CloudflareTunnelService,
  setActiveTunnel,
  getActiveTunnelInfo,
};
