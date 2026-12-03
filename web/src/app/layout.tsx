import type { Metadata, Viewport } from "next";
import "./globals.css";
import { BASE_PATH } from "@/lib/util/base-path";
import { FONT_FACE_CSS, MATERIAL_FONT_URL } from "./font-faces";

export const metadata: Metadata = {
  title: "Skippy",
  description: "Notes, checklists, and boards",
  manifest: `${BASE_PATH}/manifest.webmanifest`,
  appleWebApp: { capable: true, title: "Skippy", statusBarStyle: "black-translucent" },
  icons: {
    icon: { url: `${BASE_PATH}/logo.svg`, type: "image/svg+xml" },
    apple: `${BASE_PATH}/icons/Icon-192.png`,
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

// Paints the last used scheme before the app mounts, so a dark theme does not
// flash light. ThemeSync keeps the key current.
const SCHEME_SCRIPT = `try{var s=localStorage.getItem("skippy_scheme");if(!s){s=matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light"}if(s==="dark"){document.documentElement.classList.add("dark")}document.documentElement.style.colorScheme=s}catch(e){}`;

// The default UI font's weights in use (400 body, 500 controls, 600 titles).
// Fetched up front, so the first grid is not laid out in the fallback font
// and then reflowed when Inter arrives.
const PRELOADED_FONTS = ["Inter-Regular", "Inter-Medium", "Inter-SemiBold"] as const;

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: SCHEME_SCRIPT }} />
        <style dangerouslySetInnerHTML={{ __html: FONT_FACE_CSS }} />
        <link rel="preload" href={MATERIAL_FONT_URL} as="font" type="font/woff" crossOrigin="anonymous" />
        {PRELOADED_FONTS.map((name) => (
          <link key={name} rel="preload" href={`${BASE_PATH}/fonts/Inter/${name}.ttf`} as="font" type="font/ttf" crossOrigin="anonymous" />
        ))}
      </head>
      <body>{children}</body>
    </html>
  );
}
