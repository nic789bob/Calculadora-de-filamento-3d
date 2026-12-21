// Servicio de autodescubrimiento cifrado en la nube para conectar el celular desde cualquier red (4G/5G u otro Wi-Fi).
// Publica la URL HTTPS del túnel Cloudflare usando cifrado Encrypt-then-MAC (SHA-256 CTR + HMAC-SHA256).
const crypto = require('crypto');
const os = require('os');

const NTFY_BASE = 'https://ntfy.sh';
const TOKEN_PREFIX = 'D3DM1:';

function toBase64Url(buf) {
  return buf.toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function fromBase64Url(str) {
  let padded = str.replace(/-/g, '+').replace(/_/g, '/');
  while (padded.length % 4 !== 0) padded += '=';
  return Buffer.from(padded, 'base64');
}

/**
 * Deriva un nombre de canal opaco de 112 bits a partir de la clave remota compartida.
 */
function deriveTopic(remoteKey) {
  const clean = String(remoteKey || '').trim();
  const digest = crypto
    .createHash('sha256')
    .update(`distrito3d:movil:rendezvous:v1:${clean}`, 'utf8')
    .digest('hex');
  return `d3dm_${digest.slice(0, 28)}`;
}

function generateKeystream(encKey, nonce, length) {
  const out = Buffer.alloc(length);
  let offset = 0;
  let counter = 0;
  while (offset < length) {
    const ctrBuf = Buffer.alloc(4);
    ctrBuf.writeUInt32BE(counter, 0);
    const block = crypto
      .createHash('sha256')
      .update(Buffer.concat([encKey, nonce, ctrBuf]))
      .digest();
    const copyLen = Math.min(block.length, length - offset);
    block.copy(out, offset, 0, copyLen);
    offset += copyLen;
    counter += 1;
  }
  return out;
}

/**
 * Cifra y autentica (Encrypt-then-MAC) la URL pública antes de subirla al canal privado.
 */
function encryptPayload(payload, remoteKey) {
  const clean = String(remoteKey || '').trim();
  const encKey = crypto.createHash('sha256').update(`enc:movil:${clean}`, 'utf8').digest();
  const macKey = crypto.createHash('sha256').update(`mac:movil:${clean}`, 'utf8').digest();

  const plain = Buffer.from(JSON.stringify(payload), 'utf8');
  const nonce = crypto.randomBytes(16);
  const ks = generateKeystream(encKey, nonce, plain.length);
  const cipher = Buffer.alloc(plain.length);
  for (let i = 0; i < plain.length; i++) {
    cipher[i] = plain[i] ^ ks[i];
  }

  const tag = crypto.createHmac('sha256', macKey).update(Buffer.concat([nonce, cipher])).digest();
  return TOKEN_PREFIX + toBase64Url(Buffer.concat([nonce, tag, cipher]));
}

/**
 * Verifica la firma HMAC-SHA256 y descifra el token publicado en el canal privado.
 */
function decryptPayload(token, remoteKey) {
  const txt = String(token || '').trim();
  if (!txt.startsWith(TOKEN_PREFIX)) return null;
  try {
    const raw = fromBase64Url(txt.slice(TOKEN_PREFIX.length));
    if (raw.length < 16 + 32 + 2) return null;

    const nonce = raw.subarray(0, 16);
    const tag = raw.subarray(16, 48);
    const cipher = raw.subarray(48);

    const clean = String(remoteKey || '').trim();
    const encKey = crypto.createHash('sha256').update(`enc:movil:${clean}`, 'utf8').digest();
    const macKey = crypto.createHash('sha256').update(`mac:movil:${clean}`, 'utf8').digest();
    const expectedTag = crypto.createHmac('sha256', macKey).update(Buffer.concat([nonce, cipher])).digest();

    if (!crypto.timingSafeEqual(tag, expectedTag)) return null;

    const ks = generateKeystream(encKey, nonce, cipher.length);
    const plain = Buffer.alloc(cipher.length);
    for (let i = 0; i < cipher.length; i++) {
      plain[i] = cipher[i] ^ ks[i];
    }

    const data = JSON.parse(plain.toString('utf8'));
    if (!data || typeof data.url !== 'string' || !/^https?:\/\//.test(data.url)) {
      return null;
    }
    return data;
  } catch {
    return null;
  }
}

/**
 * Publica la URL HTTPS activa del PC Principal en el canal cifrado privado.
 */
async function publishPublicUrl(publicUrl, remoteKey) {
  const cleanUrl = String(publicUrl || '').trim().replace(/\/+$/, '');
  const cleanKey = String(remoteKey || '').trim();
  if (!cleanUrl || !cleanKey) return false;

  const topic = deriveTopic(cleanKey);
  const body = encryptPayload(
    {
      url: cleanUrl,
      host: os.hostname(),
      ts: Math.floor(Date.now() / 1000),
    },
    cleanKey
  );

  for (let attempt = 0; attempt < 2; attempt++) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 8000);
    try {
      const res = await fetch(`${NTFY_BASE}/${topic}`, {
        method: 'POST',
        headers: {
          Title: 'd3dm',
          'User-Agent': 'Distrito3D-Movil-Server/1.0',
          'Content-Type': 'text/plain; charset=utf-8',
        },
        body,
        signal: controller.signal,
      });
      if (res.ok) return true;
    } catch {
      // Reintentar una vez tras una pausa breve
    } finally {
      clearTimeout(timer);
    }
    if (attempt === 0) {
      await new Promise((r) => setTimeout(r, 1200));
    }
  }
  return false;
}

/**
 * Publicador periódico con reintento rápido tras arranque de Windows:
 * si falla al encender el PC (ej. Wi-Fi aún conectando), reintenta cada 15 segundos
 * hasta lograr la primera publicación exitosa y luego refresca cada 60 minutos.
 */
class CloudDiscoveryPublisher {
  constructor({ remoteKey, intervalMs = 60 * 60 * 1000, retryMs = 15 * 1000 }) {
    this.remoteKey = String(remoteKey || '').trim();
    this.intervalMs = intervalMs;
    this.retryMs = retryMs;
    this.currentUrl = '';
    this.lastPublishedAt = null;
    this._timer = null;
    this._retryTimer = null;
  }

  async announce(url) {
    this.currentUrl = String(url || '').trim().replace(/\/+$/, '');
    if (!this.currentUrl || !this.remoteKey) return false;

    const ok = await publishPublicUrl(this.currentUrl, this.remoteKey);
    if (ok) {
      this.lastPublishedAt = new Date().toISOString();
      this._clearRetry();
      this._ensureHeartbeat();
    } else {
      this._scheduleFastRetry();
    }
    return ok;
  }

  _scheduleFastRetry() {
    if (this._retryTimer || !this.remoteKey) return;
    this._retryTimer = setInterval(async () => {
      if (!this.currentUrl) return;
      const ok = await publishPublicUrl(this.currentUrl, this.remoteKey);
      if (ok) {
        this.lastPublishedAt = new Date().toISOString();
        console.log('  [TÚNEL] URL publicada en canal cifrado tras reintento.');
        this._clearRetry();
        this._ensureHeartbeat();
      }
    }, this.retryMs);
    if (typeof this._retryTimer.unref === 'function') {
      this._retryTimer.unref();
    }
  }

  _clearRetry() {
    if (this._retryTimer) {
      clearInterval(this._retryTimer);
      this._retryTimer = null;
    }
  }

  _ensureHeartbeat() {
    if (this._timer || !this.remoteKey) return;
    this._timer = setInterval(async () => {
      if (!this.currentUrl) return;
      const ok = await publishPublicUrl(this.currentUrl, this.remoteKey);
      if (ok) {
        this.lastPublishedAt = new Date().toISOString();
      }
    }, this.intervalMs);
    if (typeof this._timer.unref === 'function') {
      this._timer.unref();
    }
  }

  stop() {
    this._clearRetry();
    if (this._timer) {
      clearInterval(this._timer);
      this._timer = null;
    }
  }
}

module.exports = {
  deriveTopic,
  encryptPayload,
  decryptPayload,
  publishPublicUrl,
  CloudDiscoveryPublisher,
};
