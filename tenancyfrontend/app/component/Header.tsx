"use client";

import Link from "next/link";
import { AppKitButton } from "@reown/appkit/react";
import EnvironmentSwitcher from "./EnvironmentSwitcher";

export default function Header() {
    return (
        <header className="sticky top-0 z-50 border-b border-gray-200 bg-white/90 backdrop-blur-md">
            <div className="mx-auto flex h-16 max-w-7xl items-center justify-between px-6">

                {/* Logo */}
                <Link
                    href="/"
                    className="flex items-center gap-3"
                >
                    <div className="flex h-9 w-9 items-center justify-center rounded-lg bg-black text-white font-bold">
                        T
                    </div>

                    <div>
                        <h1 className="text-lg font-bold tracking-tight text-gray-900">
                            Tenancy
                        </h1>
                        <p className="text-xs text-gray-500">
                            Decentralized Registry
                        </p>
                    </div>
                </Link>

                {/* Navigation */}
                <nav className="hidden items-center gap-8 md:flex">
                    <Link
                        href="/"
                        className="text-sm font-medium text-gray-600 transition hover:text-black"
                    >
                        Dashboard
                    </Link>

                    <Link
                        href="/register"
                        className="text-sm font-medium text-gray-600 transition hover:text-black"
                    >
                        Register
                    </Link>

                    <Link
                        href="/properties"
                        className="text-sm font-medium text-gray-600 transition hover:text-black"
                    >
                        Properties
                    </Link>

                    <Link
                        href="/delegations"
                        className="text-sm font-medium text-gray-600 transition hover:text-black"
                    >
                        Delegations
                    </Link>

                    <Link
                        href="/verify"
                        className="text-sm font-medium text-gray-600 transition hover:text-black"
                    >
                        Verify
                    </Link>

                    <Link
                        href="/agreements"
                        className="text-sm font-medium text-gray-600 transition hover:text-black"
                    >
                        Agreements
                    </Link>
                </nav>

                {/* Wallet */}
                <div className="flex items-center gap-3">
                    <EnvironmentSwitcher />
                    <AppKitButton />
                </div>
            </div>
        </header>
    );
}