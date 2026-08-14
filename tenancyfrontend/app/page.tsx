'use client'
import Image from "next/image";

import { AppKitButton } from "@reown/appkit/react";
import ConnectButton from "./component/ConnectButton";
import Header from "./component/Header";
import { useAccount } from "wagmi"
import BalanceDisplay from "./component/BalanceDisplay";


export default function Home() {
  const { isConnected } = useAccount();
  return (
    <div>
      <Header />
      <BalanceDisplay>

      </BalanceDisplay>
    </div>
  );
}
