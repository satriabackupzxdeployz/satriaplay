/**
 * Zero-dependency FCM HTTP v1 episode release notifier for Omnime forks.
 * Works on Node.js 20+ or Bun (including free GitHub Actions cron).
 *
 * Required environment variables:
 *   OMNIFY_API_KEY                - Your static API key from @omnifylabs1_bot
 *   FIREBASE_SERVICE_ACCOUNT_JSON - Raw JSON or base64-encoded Firebase Service Account
 *
 * Optional environment variables:
 *   OMNIFY_BASE_URL               - Defaults to https://api.omnifylabs.sbs
 *   FCM_TOPIC                     - Defaults to satriaplay_news
 *   STATE_FILE                    - Defaults to .fcm-seen.json
 *   MAX_PUSHES_PER_RUN            - Defaults to 3
 */

import { readFile, writeFile } from 'node:fs/promises';
import { webcrypto } from 'node:crypto';

const subtle = globalThis.crypto?.subtle ?? webcrypto.subtle;

const API_BASE = (process.env.OMNIFY_BASE_URL || 'https://api.omnifylabs.sbs').replace(/\/+$/, '');
const API_KEY = (process.env.OMNIFY_API_KEY || '').trim();
const RAW_SA = (process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '').trim();
const TOPIC = (process.env.FCM_TOPIC || 'satriaplay_news').replace(/^\/topics\//, '').trim();
const STATE_FILE = process.env.STATE_FILE || '.fcm-seen.json';
const MAX_PUSHES = Math.max(1, Math.min(10, Number.parseInt(process.env.MAX_PUSHES_PER_RUN || '3', 10) || 3));
const MAX_SEEN = 160;
const ANDROID_CHANNEL_ID = 'satriaplay_releases';

if (!API_KEY || !RAW_SA) {
  console.error('Missing OMNIFY_API_KEY or FIREBASE_SERVICE_ACCOUNT_JSON.');
  process.exit(1);
}

function parseServiceAccount(raw) {
  const jsonText = raw.startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
  const parsed = JSON.parse(jsonText);
  if (!parsed.project_id || !parsed.client_email || !parsed.private_key) {
    throw new Error('Invalid Firebase service account JSON');
  }
  return parsed;
}

function b64url(input) {
  const buf = typeof input === 'string' ? Buffer.from(input, 'utf8') : Buffer.from(input);
  return buf.toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function pemToDer(pem) {
  const clean = pem
    .replace(/\\n/g, '\n')
    .replace(/-----BEGIN [A-Z0-9 ]+-----/g, '')
    .replace(/-----END [A-Z0-9 ]+-----/g, '')
    .replace(/\s+/g, '');
  return Buffer.from(clean, 'base64');
}

async function getAccessToken(sa) {
  const now = Math.floor(Date.now() / 1000);
  const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const payload = b64url(JSON.stringify({
    iss: sa.client_email,
    sub: sa.client_email,
    aud: 'https://oauth2.googleapis.com/token',
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    iat: now,
    exp: now + 3600,
  }));
  const signingInput = `${header}.${payload}`;
  const key = await subtle.importKey(
    'pkcs8',
    pemToDer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign']
  );
  const sig = await subtle.sign('RSASSA-PKCS1-v1_5', key, Buffer.from(signingInput, 'utf8'));
  const assertion = `${signingInput}.${b64url(new Uint8Array(sig))}`;

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!res.ok) throw new Error(`OAuth2 error ${res.status}: ${await res.text()}`);
  const data = await res.json();
  return data.access_token;
}

async function fetchLatestEpisodes() {
  const res = await fetch(`${API_BASE}/anime/latest?page=1&per_page=20`, {
    headers: { 'X-API-Key': API_KEY },
  });
  if (!res.ok) throw new Error(`Omnify API error ${res.status}: ${await res.text()}`);
  const json = await res.json();
  return Array.isArray(json?.data) ? json.data : [];
}

function episodeKey(item) {
  const ep = String(item.current_episode ?? '').match(/\d+/)?.[0] ?? '0';
  return `ep:${item.id}:${ep}`;
}

async function sendFcm(sa, accessToken, item) {
  const epNum = String(item.current_episode ?? '').match(/\d+/)?.[0] ?? '';
  const title = epNum ? `Episode ${epNum} sudah tayang` : 'Episode baru sudah tayang';
  const typeLabel = item.type ? `${item.type} · ` : '';
  const body = `${item.title} · ${typeLabel}Sub Indo`;
  const route = `/anime/${encodeURIComponent(item.id)}`;
  const image = typeof item.poster === 'string' && item.poster.startsWith('https://') ? item.poster : undefined;

  const message = {
    topic: TOPIC,
    notification: { title, body, ...(image ? { image } : {}) },
    data: {
      stable_key: episodeKey(item),
      anime_id: String(item.id),
      route,
      episode: epNum || '0',
      title: String(item.title),
      category: 'episode_release',
      ...(image ? { poster_url: image } : {}),
    },
    android: {
      priority: 'HIGH',
      notification: {
        channel_id: ANDROID_CHANNEL_ID,
        icon: 'ic_stat_omnime',
        color: '#0057FF',
        click_action: 'FLUTTER_NOTIFICATION_CLICK',
      },
    },
  };

  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ message }),
  });
  if (!res.ok) throw new Error(`FCM error ${res.status}: ${await res.text()}`);
  return res.json();
}

async function main() {
  const sa = parseServiceAccount(RAW_SA);
  const items = await fetchLatestEpisodes();
  if (items.length === 0) {
    console.log('No latest episodes returned.');
    return;
  }

  let seen = [];
  try {
    const raw = await readFile(STATE_FILE, 'utf8');
    const parsed = JSON.parse(raw);
    if (Array.isArray(parsed)) seen = parsed;
  } catch {}

  const currentKeys = items.map(episodeKey);
  if (seen.length === 0) {
    await writeFile(STATE_FILE, JSON.stringify(Array.from(new Set(currentKeys)).slice(0, MAX_SEEN), null, 2));
    console.log(`Seeded ${currentKeys.length} episodes (first run, no notifications sent).`);
    return;
  }

  const seenSet = new Set(seen);
  const fresh = items.filter((item) => !seenSet.has(episodeKey(item)));
  if (fresh.length === 0) {
    console.log(`Checked ${items.length} episodes: no new releases.`);
    return;
  }

  const accessToken = await getAccessToken(sa);
  let sent = 0;
  for (const item of fresh.slice(0, MAX_PUSHES)) {
    const resp = await sendFcm(sa, accessToken, item);
    sent += 1;
    console.log(`Sent FCM for ${episodeKey(item)} -> ${resp.name}`);
  }

  const merged = Array.from(new Set([...currentKeys, ...seen])).slice(0, MAX_SEEN);
  await writeFile(STATE_FILE, JSON.stringify(merged, null, 2));
  console.log(`Done: sent ${sent} notification(s).`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
