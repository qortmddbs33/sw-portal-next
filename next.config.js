/** @type {import('next').NextConfig} */
const { version } = require("./package.json");

const nextConfig = {
  env: {
    NEXT_PUBLIC_APP_VERSION: version,
  },
  // TypeScript 타입 에러가 있어도 빌드 차단 안 함
  typescript: {
    ignoreBuildErrors: true,
  },
  // ESLint 에러도 빌드 차단 안 함
  eslint: {
    ignoreDuringBuilds: true,
  },
  // 지금은 접수만 받는다 — 홈(/)으로 바로 들어온 사람을 접수 화면으로 보낸다.
  // 임시(307)라 브라우저가 기억하지 않는다. 홈을 다시 열 때 이 블록을 지운다.
  async redirects() {
    return [{ source: "/", destination: "/request", permanent: false }];
  },
};

module.exports = nextConfig;
