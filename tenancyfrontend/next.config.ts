import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  turbopack: {
    resolveAlias: {
      "pino-pretty": "pino-pretty",
      lokijs: "lokijs",
      encoding: "encoding",
    },
  },
};

export default nextConfig;