// k6 yük testi: yükü kademeli artırır, bir süre tutar, sonra düşürür.
// Çalıştırma:  k6 run -e BASE_URL=http://<DIS_IP> --out csv=results/k6.csv loadtest/k6-autoscale.js
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8080';
const N = __ENV.N || '1000000';

export const options = {
  stages: [
    { duration: '1m', target: 10 },   // ısınma
    { duration: '2m', target: 50 },   // yük artışı -> HPA pod ekler
    { duration: '3m', target: 120 },  // yoğun yük -> pending pod -> yeni düğüm
    { duration: '5m', target: 120 },  // tepe yükü tut
    { duration: '2m', target: 0 },    // yük biter -> önce pod sonra düğüm azalır
  ],
  thresholds: {
    http_req_failed: ['rate<0.05'],
    http_req_duration: ['p(95)<3000'],
  },
};

export default function () {
  const res = http.get(`${BASE_URL}/work?n=${N}`, { tags: { name: 'work' } });
  check(res, { 'status 200': (r) => r.status === 200 });
  sleep(0.5);
}
