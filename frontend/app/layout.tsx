import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "ArcNS — Arc Name Service",
  description: "Register .arc domains on Arc blockchain. Your identity onchain.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="antialiased">{children}</body>
    </html>
  );
}
