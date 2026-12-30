import { describe, expect, it } from "vitest";
import { firstInvalidField, nextOnEnter, validateLogin, validateReset } from "./form-rules";
import { displayUrl, serverCandidates } from "./server-url";

const filled = { name: "Ada", email: "ada@example.test", password: "secret1", confirm: "secret1" };

describe("validateLogin", () => {
  it("flags every empty field at once, name only when creating", () => {
    expect(validateLogin("signIn", { name: "", email: " ", password: "", confirm: "" })).toEqual({
      email: "Enter your email",
      password: "Enter your password",
    });
    expect(validateLogin("create", { name: "  ", email: "", password: "", confirm: "" })).toEqual({
      name: "Enter your name",
      email: "Enter your email",
      password: "Enter your password",
    });
  });

  it("leaves password rules to the server when signing in", () => {
    expect(validateLogin("signIn", { ...filled, password: "x", confirm: "" })).toEqual({});
  });

  it("asks a new account for six characters typed twice", () => {
    expect(validateLogin("create", { ...filled, password: "12345", confirm: "12345" })).toEqual({ password: "Use at least 6 characters" });
    expect(validateLogin("create", { ...filled, confirm: "secret2" })).toEqual({ confirm: "Passwords don't match" });
    expect(validateLogin("create", filled)).toEqual({});
  });

  it("focuses the first field in form order", () => {
    expect(firstInvalidField({ password: "x", email: "y" })).toBe("email");
    expect(firstInvalidField({})).toBeNull();
  });
});

describe("nextOnEnter", () => {
  it("walks the fields and submits from the last one", () => {
    expect(nextOnEnter("create", "name")).toBe("email");
    expect(nextOnEnter("signIn", "email")).toBe("password");
    expect(nextOnEnter("signIn", "password")).toBe("submit");
    expect(nextOnEnter("create", "password")).toBe("confirm");
    expect(nextOnEnter("create", "confirm")).toBe("submit");
  });
});

describe("validateReset", () => {
  it("needs a password at the server's floor, typed twice", () => {
    expect(validateReset("", "")).toEqual({ password: "Choose a password" });
    expect(validateReset("abc", "abc")).toEqual({ password: "Use at least 6 characters" });
    expect(validateReset("abcdef", "abcdeg")).toEqual({ confirm: "Passwords don't match" });
    expect(validateReset("abcdef", "abcdef")).toEqual({});
  });
});

describe("server addresses", () => {
  it("displays without scheme or trailing slash", () => {
    expect(displayUrl("https://notes.example.com/")).toBe("notes.example.com");
    expect(displayUrl("http://10.0.0.2:8787")).toBe("10.0.0.2:8787");
  });

  it("reads a typed address, a bare host, or a pasted link", () => {
    expect(serverCandidates(" https://Notes.Example.com/ ")).toEqual(["https://notes.example.com"]);
    expect(serverCandidates("notes.example.com")).toEqual(["https://notes.example.com", "http://notes.example.com"]);
    expect(serverCandidates("http://localhost:8787")).toEqual(["http://localhost:8787"]);
    // A link to a page on the server tries the origin before the sub-path.
    expect(serverCandidates("notes.example.com/s/8f2a?x=1#top")).toEqual([
      "https://notes.example.com",
      "https://notes.example.com/s/8f2a",
      "http://notes.example.com",
      "http://notes.example.com/s/8f2a",
    ]);
  });

  it("refuses what cannot be a server address", () => {
    expect(serverCandidates("")).toEqual([]);
    expect(serverCandidates("ftp://example.com")).toEqual([]);
    expect(serverCandidates("https://")).toEqual([]);
    expect(serverCandidates("not a host")).toEqual([]);
    for (const typo of [
      "notes",
      "me@example.com",
      "notes..example.com",
      "notes.example.",
      "-notes.example.com",
      "1.2.3",
      "example.com:99999",
      "https://exa$mple.com",
    ]) {
      expect(serverCandidates(typo), typo).toEqual([]);
    }
  });

  it("takes a machine on the local network by name or address, with its port", () => {
    expect(serverCandidates("localhost")).toEqual(["https://localhost", "http://localhost"]);
    expect(serverCandidates("nas:8787")).toEqual(["https://nas:8787", "http://nas:8787"]);
    expect(serverCandidates("http://nas")).toEqual(["http://nas"]);
    expect(serverCandidates("192.168.1.10:8787")).toEqual(["https://192.168.1.10:8787", "http://192.168.1.10:8787"]);
    expect(serverCandidates("http://[::1]:8787")).toEqual(["http://[::1]:8787"]);
  });
});
