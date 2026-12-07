// Demo videosu için kısa yük testi (~6 dk): ölçeklemeyi videoda göstermek için.
// Çalıştırma: k6 run -e BASE_URL=http://<DIS_IP> loadtest/k6-demo.js
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8080';

export const options = {
  stages: [
    { duration: '30s', target: 10 },
    { duration: '1m30s', target: 60 },
    { duration: '3m', target: 120 },
    { duration: '1m', target: 0 },
  ],
};

export default function () {
  const res = http.get(`${BASE_URL}/work?n=1000000`);
  check(res, { 'status 200': (r) => r.status === 200 });
  sleep(0.5);
}
