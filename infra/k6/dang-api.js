// SV1: chỉ đọc API, để quan sát CPU/HPA/p95/503. Mỗi iteration = đúng 1 HTTP request.
// Không đổi cấu hình HPA, không chạy thi thử, tải video hoặc diễn tập sự cố.
import { get, ok, session } from './lib.js';

const max = Number(__ENV.MAX_RPS || 40);
if (!Number.isInteger(max) || max < 1 || max > 200) throw new Error('MAX_RPS phải là 1–200');

export const options = {
  scenarios: {
    dang_doc_api: {
      executor: 'ramping-arrival-rate',
      startRate: 1,
      timeUnit: '1s',
      stages: [
        ...[0.2, 0.4, 0.6, 0.8, 1].map((fraction) => ({
          target: Math.ceil(max * fraction), duration: '30s',
        })),
        { target: max, duration: __ENV.HOLD || '60s' },
      ],
      preAllocatedVUs: 20,
      maxVUs: 200,
      gracefulStop: '15s',
    },
  },
  thresholds: {
    'http_req_duration{kind:read}': ['p(95)<300'],
    http_req_failed: ['rate<0.005'],
    checks: ['rate==1'],
    dropped_iterations: ['count==0'],
  },
};

export default function () {
  const read = { ...session(), tags: { kind: 'read' } };
  if (__ITER % 2 === 0) {
    ok(get('/learn/path?level=1', read), 'lộ trình');
  } else {
    ok(get('/words?q=hoc&pageSize=10', read, '/words?q='), 'tra từ');
  }
}
