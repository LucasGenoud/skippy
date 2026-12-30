import { expect, it } from "vitest";
import { fr } from "@/lib/i18n/generated/fr";
import { serviceFields, serviceTitle } from "./account-service";

// Components pass their own messages: the React compiler caches a call by its
// arguments, so one that read the language itself would keep the old one.
it("names a service and its fields in the messages it is given", () => {
  expect(serviceTitle("transcription", fr)).toBe("Service de transcription");
  expect(serviceFields("imageText", {}, fr).map((f) => f.label)).toEqual(["URL du serveur", "Langues"]);
});
