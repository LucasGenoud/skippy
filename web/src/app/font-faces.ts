import { BASE_PATH } from "@/lib/util/base-path";

/** The bundled typefaces: family, file under public/fonts, weight. */
const FACES: readonly (readonly [string, string, number])[] = [
  ["Inter", "Inter/Inter-Regular.ttf", 400],
  ["Inter", "Inter/Inter-Medium.ttf", 500],
  ["Inter", "Inter/Inter-SemiBold.ttf", 600],
  ["Inter", "Inter/Inter-Bold.ttf", 700],
  ["Lora", "Lora/Lora-Regular.ttf", 400],
  ["Lora", "Lora/Lora-Medium.ttf", 500],
  ["Lora", "Lora/Lora-SemiBold.ttf", 600],
  ["Lora", "Lora/Lora-Bold.ttf", 700],
  ["Nunito", "Nunito/Nunito-Regular.ttf", 400],
  ["Nunito", "Nunito/Nunito-Medium.ttf", 500],
  ["Nunito", "Nunito/Nunito-SemiBold.ttf", 600],
  ["Nunito", "Nunito/Nunito-Bold.ttf", 700],
  ["JetBrainsMono", "JetBrainsMono/JetBrainsMono-Regular.ttf", 400],
  ["JetBrainsMono", "JetBrainsMono/JetBrainsMono-Medium.ttf", 500],
  ["JetBrainsMono", "JetBrainsMono/JetBrainsMono-SemiBold.ttf", 600],
  ["JetBrainsMono", "JetBrainsMono/JetBrainsMono-Bold.ttf", 700],
];

/**
 * The @font-face rules, built here rather than in globals.css so their URLs
 * carry the deployment's base path (the client can be served under /web).
 */
export const MATERIAL_FONT_URL = `${BASE_PATH}/fonts/MaterialIcons/MaterialIcons.woff`;
const MATERIAL_FACE = `@font-face{font-family:"Skippy Material Icons";src:url("${MATERIAL_FONT_URL}") format("woff");font-weight:400;font-style:normal;font-display:block}`;

export const FONT_FACE_CSS =
  MATERIAL_FACE +
  FACES.map(
    ([family, file, weight]) =>
      `@font-face{font-family:"${family}";src:url("${BASE_PATH}/fonts/${file}") format("truetype");font-weight:${weight};font-style:normal;font-display:swap}`,
  ).join("");
