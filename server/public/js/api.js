export class ApiError extends Error {
  constructor(status, data) {
    super(data.error ?? `${status}`);
    this.status = status;
    this.code = data.error ?? `${status}`;
    this.data = data;
  }
}

/** Set by main.js: what to do when the session ends. */
export const session = { onSignedOut: () => {} };

export async function api(path, { method = 'GET', json, body, headers = {} } = {}) {
  const init = { method, headers: { 'X-Adhkari': '1', ...headers }, credentials: 'same-origin' };
  if (json !== undefined) {
    init.headers['Content-Type'] = 'application/json';
    init.body = JSON.stringify(json);
  } else if (body !== undefined) init.body = body;
  let response;
  try {
    response = await fetch(`/admin/api/${path}`, init);
  } catch {
    throw new ApiError(0, { error: 'network' });
  }
  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    if (response.status === 401 && data.error === 'signed_out') session.onSignedOut();
    throw new ApiError(response.status, data);
  }
  return data;
}

export async function upload(blob) {
  const digest = await crypto.subtle.digest('SHA-256', await blob.arrayBuffer());
  const hash = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, '0')).join('');
  return api('media', { method: 'POST', body: blob, headers: { 'Content-Type': blob.type, 'X-Content-SHA256': hash } });
}
