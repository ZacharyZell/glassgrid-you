#!/usr/bin/env node
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const pluginRoot = path.resolve(__dirname, "..");
const sourceIconPath = path.resolve(pluginRoot, "../../docs/assets/app-icon.png");
const sdPluginDir = path.join(pluginRoot, "com.glassgridyou.streamdeck.sdPlugin");
const imgsDir = path.join(sdPluginDir, "imgs");
const actionsDir = path.join(imgsDir, "actions");

if (!fs.existsSync(sourceIconPath)) {
  throw new Error(`Missing source icon at ${sourceIconPath}`);
}

fs.mkdirSync(actionsDir, { recursive: true });

// Generate crisp 256x256 and 512x512 PNG plugin icons deterministically from docs/assets/app-icon.png.
const pluginIcon1x = path.join(imgsDir, "plugin-icon.png");
const pluginIcon2x = path.join(imgsDir, "plugin-icon@2x.png");
execFileSync("sips", ["-s", "format", "png", "-z", "256", "256", sourceIconPath, "--out", pluginIcon1x], {
  stdio: "ignore"
});
execFileSync("sips", ["-s", "format", "png", "-z", "512", "512", sourceIconPath, "--out", pluginIcon2x], {
  stdio: "ignore"
});

// Category icon: monochrome #FFFFFF on transparent (28x28).
const categorySvg = `<svg xmlns="http://www.w3.org/2000/svg" width="28" height="28" viewBox="0 0 28 28" fill="none">
  <rect x="3" y="3" width="9.5" height="9.5" rx="2.5" stroke="#FFFFFF" stroke-width="2"/>
  <path d="M6.4 5.9L9.8 7.75L6.4 9.6V5.9Z" fill="#FFFFFF"/>
  <rect x="15.5" y="3" width="9.5" height="9.5" rx="2.5" stroke="#FFFFFF" stroke-width="2"/>
  <rect x="3" y="15.5" width="9.5" height="9.5" rx="2.5" stroke="#FFFFFF" stroke-width="2"/>
  <rect x="15.5" y="15.5" width="9.5" height="9.5" rx="2.5" stroke="#FFFFFF" stroke-width="2"/>
</svg>
`;
fs.writeFileSync(path.join(imgsDir, "category-icon.svg"), categorySvg, "utf8");

// 24x24 inner vector paths rendered in monochrome #FFFFFF.
const actionGlyphs = {
  "play-pause": `
    <path d="M4.5 6.2L12.5 12L4.5 17.8V6.2Z" fill="#FFFFFF"/>
    <rect x="14.5" y="6.5" width="2.5" height="11" rx="1" fill="#FFFFFF"/>
    <rect x="18.5" y="6.5" width="2.5" height="11" rx="1" fill="#FFFFFF"/>
  `,
  "mute": `
    <path d="M4 9.5H7.8L12.8 5.5V18.5L7.8 14.5H4C3.45 14.5 3 14.05 3 13.5V10.5C3 9.95 3.45 9.5 4 9.5Z" fill="#FFFFFF"/>
    <path d="M16 9L21 15M21 9L16 15" stroke="#FFFFFF" stroke-width="2.2" stroke-linecap="round"/>
  `,
  "mini-player": `
    <rect x="2.8" y="4.5" width="18.4" height="14" rx="2.5" stroke="#FFFFFF" stroke-width="2"/>
    <rect x="11.2" y="10.8" width="7.6" height="5.4" rx="1.2" fill="#FFFFFF"/>
  `,
  "ghost-mode": `
    <rect x="3" y="4.8" width="18" height="14.4" rx="2.6" stroke="#FFFFFF" stroke-width="1.8" stroke-dasharray="3 2.2"/>
    <path d="M7.5 12C8.9 9.7 10.4 8.8 12 8.8C13.6 8.8 15.1 9.7 16.5 12C15.1 14.3 13.6 15.2 12 15.2C10.4 15.2 8.9 14.3 7.5 12Z" stroke="#FFFFFF" stroke-width="1.8"/>
    <circle cx="12" cy="12" r="1.5" fill="#FFFFFF"/>
  `,
  "multiview": `
    <rect x="3" y="3.5" width="7.8" height="7.4" rx="1.8" stroke="#FFFFFF" stroke-width="2"/>
    <rect x="13.2" y="3.5" width="7.8" height="7.4" rx="1.8" stroke="#FFFFFF" stroke-width="2"/>
    <rect x="3" y="13.1" width="7.8" height="7.4" rx="1.8" stroke="#FFFFFF" stroke-width="2"/>
    <rect x="13.2" y="13.1" width="7.8" height="7.4" rx="1.8" stroke="#FFFFFF" stroke-width="2"/>
  `,
  "sync-all": `
    <path d="M19.2 9.2A7.6 7.6 0 0 0 6.5 6.8L4.8 8.5" stroke="#FFFFFF" stroke-width="2.1" stroke-linecap="round"/>
    <path d="M4.8 4.8V8.8H8.8" stroke="#FFFFFF" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M4.8 14.8A7.6 7.6 0 0 0 17.5 17.2L19.2 15.5" stroke="#FFFFFF" stroke-width="2.1" stroke-linecap="round"/>
    <path d="M19.2 19.2V15.2H15.2" stroke="#FFFFFF" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>
    <circle cx="12" cy="12" r="1.8" fill="#FFFFFF"/>
  `,
  "solo-tile": `
    <rect x="3" y="3.5" width="8" height="7.5" rx="1.8" fill="#FFFFFF"/>
    <rect x="13.2" y="3.5" width="7.8" height="7.5" rx="1.8" stroke="#FFFFFF" stroke-width="1.8" stroke-opacity="0.55"/>
    <rect x="3" y="13.1" width="8" height="7.5" rx="1.8" stroke="#FFFFFF" stroke-width="1.8" stroke-opacity="0.55"/>
    <rect x="13.2" y="13.1" width="7.8" height="7.5" rx="1.8" stroke="#FFFFFF" stroke-width="1.8" stroke-opacity="0.55"/>
  `,
  "focus-audio": `
    <path d="M4 9.5H7.4L11.8 5.8V18.2L7.4 14.5H4C3.45 14.5 3 14.05 3 13.5V10.5C3 9.95 3.45 9.5 4 9.5Z" fill="#FFFFFF"/>
    <path d="M15 9.2C16.2 10.6 16.2 13.4 15 14.8" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>
    <path d="M17.9 6.8C20.2 9.6 20.2 14.4 17.9 17.2" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>
  `,
  "add-bookmark": `
    <path d="M6.5 4.2C6.5 3.65 6.95 3.2 7.5 3.2H16.5C17.05 3.2 17.5 3.65 17.5 4.2V20.2L12 16.5L6.5 20.2V4.2Z" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/>
    <path d="M12 7.5V12.5M9.5 10H14.5" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>
  `,
  "ab-loop": `
    <path d="M6.5 8.5H16.5C18.4 8.5 20 10.1 20 12C20 13.9 18.4 15.5 16.5 15.5H14" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>
    <path d="M15.8 6L18.3 8.5L15.8 11" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M17.5 15.5H7.5C5.6 15.5 4 13.9 4 12C4 10.1 5.6 8.5 7.5 8.5H10" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>
    <path d="M8.2 13L5.7 15.5L8.2 18" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
    <circle cx="12" cy="12" r="1.6" fill="#FFFFFF"/>
  `,
  "media-dial": `
    <circle cx="12" cy="12" r="7.5" stroke="#FFFFFF" stroke-width="2"/>
    <path d="M12 12L15.8 8.2" stroke="#FFFFFF" stroke-width="2.2" stroke-linecap="round"/>
    <circle cx="12" cy="12" r="1.6" fill="#FFFFFF"/>
    <path d="M12 2.2V3.6M12 20.4V21.8M2.2 12H3.6M20.4 12H21.8" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>
  `
};

for (const [slug, inner] of Object.entries(actionGlyphs)) {
  const listSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none">
${inner.trimEnd()}
</svg>
`;
  fs.writeFileSync(path.join(actionsDir, `${slug}-icon.svg`), listSvg, "utf8");

  const keySvg = `<svg xmlns="http://www.w3.org/2000/svg" width="144" height="144" viewBox="0 0 144 144" fill="none">
  <defs>
    <linearGradient id="glassSheen" x1="16" y1="8" x2="128" y2="136" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.14"/>
      <stop offset="48%" stop-color="#FFFFFF" stop-opacity="0.03"/>
      <stop offset="100%" stop-color="#FFFFFF" stop-opacity="0.00"/>
    </linearGradient>
  </defs>
  <rect x="6" y="6" width="132" height="132" rx="22" fill="#141418"/>
  <rect x="6" y="6" width="132" height="132" rx="22" fill="url(#glassSheen)"/>
  <rect x="6.75" y="6.75" width="130.5" height="130.5" rx="21.25" stroke="#FFFFFF" stroke-opacity="0.18" stroke-width="1.5"/>
  <g transform="translate(36 28) scale(3)">
${inner.trimEnd()}
  </g>
</svg>
`;
  fs.writeFileSync(path.join(actionsDir, `${slug}-key.svg`), keySvg, "utf8");
}

// Stream Deck+ Encoder 200x100 background strip.
const dialBgSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100" viewBox="0 0 200 100" fill="none">
  <defs>
    <linearGradient id="dialGlass" x1="0" y1="0" x2="200" y2="100" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#1E2028"/>
      <stop offset="55%" stop-color="#141418"/>
      <stop offset="100%" stop-color="#0F1014"/>
    </linearGradient>
    <linearGradient id="dialSheen" x1="0" y1="0" x2="0" y2="100" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.10"/>
      <stop offset="50%" stop-color="#FFFFFF" stop-opacity="0.02"/>
      <stop offset="100%" stop-color="#FFFFFF" stop-opacity="0.00"/>
    </linearGradient>
  </defs>
  <rect width="200" height="100" rx="12" fill="url(#dialGlass)"/>
  <rect width="200" height="100" rx="12" fill="url(#dialSheen)"/>
  <rect x="0.75" y="0.75" width="198.5" height="98.5" rx="11.25" stroke="#FFFFFF" stroke-opacity="0.14" stroke-width="1.5"/>
</svg>
`;
fs.writeFileSync(path.join(actionsDir, "media-dial-bg.svg"), dialBgSvg, "utf8");

console.log(`Generated Stream Deck assets in ${imgsDir} (2 PNGs, 24 SVGs).`);
