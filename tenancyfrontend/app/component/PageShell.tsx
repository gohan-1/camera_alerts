"use client";

import type { ReactNode } from "react";

export default function PageShell({
  title,
  description,
  children,
  actions,
}: {
  title: string;
  description?: string;
  children: ReactNode;
  actions?: ReactNode;
}) {
  return (
    <main className="min-h-[calc(100vh-4rem)] bg-gray-50">
      <div className="mx-auto max-w-6xl px-6 py-10">
        <div className="mb-8 flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <h1 className="text-3xl font-bold tracking-tight text-gray-900">
              {title}
            </h1>
            {description ? (
              <p className="mt-2 max-w-2xl text-sm text-gray-600">{description}</p>
            ) : null}
          </div>
          {actions ? <div className="flex shrink-0 gap-3">{actions}</div> : null}
        </div>
        {children}
      </div>
    </main>
  );
}
