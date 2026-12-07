// Kısa duman testi: dağıtımın çalıştığını doğrular.
import http from 'k6/http';
import { check } from 'k6';
const BASE_URL = __ENV.BASE_URL || 'http://localhost:8080';
export const options = { vus: 2, duration: '20s' };
export default function () {
  check(http.get(`${BASE_URL}/healthz`), { ok: (r) => r.status === 200 });
}
