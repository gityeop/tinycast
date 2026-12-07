"use strict";
var __defProp = Object.defineProperty;
var __getOwnPropDesc = Object.getOwnPropertyDescriptor;
var __getOwnPropNames = Object.getOwnPropertyNames;
var __hasOwnProp = Object.prototype.hasOwnProperty;
var __export = (target, all) => {
  for (var name in all)
    __defProp(target, name, { get: all[name], enumerable: true });
};
var __copyProps = (to, from, except, desc) => {
  if (from && typeof from === "object" || typeof from === "function") {
    for (let key of __getOwnPropNames(from))
      if (!__hasOwnProp.call(to, key) && key !== except)
        __defProp(to, key, { get: () => from[key], enumerable: !(desc = __getOwnPropDesc(from, key)) || desc.enumerable });
  }
  return to;
};
var __toCommonJS = (mod) => __copyProps(__defProp({}, "__esModule", { value: true }), mod);

// src/add-api-key.tsx
var add_api_key_exports = {};
__export(add_api_key_exports, {
  default: () => AddAPIKey
});
module.exports = __toCommonJS(add_api_key_exports);

// src/key-form.tsx
var import_api3 = require("@raycast/api");
var import_react = require("react");

// src/keychain.ts
var import_api = require("@raycast/api");
var import_api2 = require("@oncast/api");
var import_node_child_process = require("node:child_process");
var import_node_path = require("node:path");
var helperPath = (0, import_node_path.join)(import_api.environment.assetsPath, "OncastKeychain.app", "Contents", "MacOS", "OncastKeychain");
function keychain(operation, entry) {
  return (0, import_api2.withSystemDialog)(() => new Promise((resolve, reject) => {
    const child = (0, import_node_child_process.spawn)(helperPath, [operation], {
      stdio: ["pipe", "pipe", "pipe"]
    });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (data) => {
      stdout += data.toString("utf8");
    });
    child.stderr.on("data", (data) => {
      stderr += data.toString("utf8");
    });
    child.on("error", reject);
    child.stdin.on("error", reject);
    child.on("close", (status) => {
      if (status !== 0) {
        reject(new Error(stderr.trim() || `Keychain helper exited with status ${status}.`));
        return;
      }
      try {
        resolve(JSON.parse(stdout));
      } catch (error) {
        reject(error);
      }
    });
    child.stdin.end(entry ? JSON.stringify(entry) : "");
  }));
}
async function reportError(title, error) {
  console.error(error instanceof Error ? error.message : String(error));
  await (0, import_api.showToast)({ style: import_api.Toast.Style.Failure, title, message: "\uD0A4\uCCB4\uC778 \uC811\uADFC \uAD8C\uD55C\uACFC \uC785\uB825 \uB0B4\uC6A9\uC744 \uD655\uC778\uD574 \uC8FC\uC138\uC694." });
}

// src/key-form.tsx
var import_jsx_runtime = require("react/jsx-runtime");
function KeyForm({ entry, onSaved }) {
  const { pop } = (0, import_api3.useNavigation)();
  const [busy, setBusy] = (0, import_react.useState)(false);
  const [secret, setSecret] = (0, import_react.useState)("");
  const [errors, setErrors] = (0, import_react.useState)({});
  async function save(values) {
    const normalized = {
      name: values.name.trim(),
      service: entry ? entry.service : values.service.trim(),
      account: entry ? entry.account : values.account.trim(),
      secret
    };
    const next = {};
    if (!normalized.name) next.name = "\uC774\uB984\uC744 \uC785\uB825\uD558\uC138\uC694.";
    if (!normalized.service.startsWith("api.") || normalized.service.length <= 4) next.service = "api.anthropic.personal\uCC98\uB7FC api.\uB85C \uC2DC\uC791\uD558\uB294 \uC774\uB984\uC744 \uC785\uB825\uD558\uC138\uC694.";
    if (!normalized.account) next.account = "\uACC4\uC815\uC744 \uC785\uB825\uD558\uC138\uC694. \uC608: personal";
    if (!secret) next.secret = "API \uD0A4\uB97C \uC785\uB825\uD558\uC138\uC694.";
    setErrors(next);
    if (Object.keys(next).length) return;
    setBusy(true);
    try {
      await keychain(entry ? "update" : "add", normalized);
      setSecret("");
      await (0, import_api3.showToast)({ style: import_api3.Toast.Style.Success, title: "API \uD0A4\uB97C iCloud \uD0A4\uCCB4\uC778\uC5D0 \uC800\uC7A5\uD588\uC5B4\uC694." });
      if (onSaved) await onSaved();
      pop();
    } catch (error) {
      await reportError("API \uD0A4\uB97C \uC800\uC7A5\uD558\uC9C0 \uBABB\uD588\uC5B4\uC694.", error);
    } finally {
      setBusy(false);
    }
  }
  return /* @__PURE__ */ (0, import_jsx_runtime.jsxs)(
    import_api3.Form,
    {
      enableDrafts: false,
      isLoading: busy,
      navigationTitle: entry ? "API \uD0A4 \uC218\uC815" : "API \uD0A4 \uCD94\uAC00",
      actions: /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.ActionPanel, { children: /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.Action.SubmitForm, { title: "\uD0A4\uCCB4\uC778\uC5D0 \uC800\uC7A5", onSubmit: save }) }),
      children: [
        /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.Form.Description, { text: "API \uD0A4\uB294 iCloud \uD0A4\uCCB4\uC778\uC5D0 \uC800\uC7A5\uB418\uC5B4 \uAC19\uC740 Apple \uACC4\uC815\uC758 Mac\uC5D0\uC11C\uB3C4 \uC4F8 \uC218 \uC788\uC5B4\uC694. \uBCF5\uC0AC\xB7\uC870\uD68C\xB7\uC218\uC815\xB7\uC0AD\uC81C \uC2DC macOS \uC778\uC99D\uC744 \uAC70\uCE69\uB2C8\uB2E4." }),
        /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.Form.TextField, { id: "name", title: "\uC774\uB984", defaultValue: entry?.name, placeholder: "Anthropic \uAC1C\uC778\uC6A9", error: errors.name }),
        entry ? /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.Form.Description, { title: "\uC800\uC7A5 \uC704\uCE58", text: `${entry.service} \xB7 ${entry.account}` }) : /* @__PURE__ */ (0, import_jsx_runtime.jsxs)(import_jsx_runtime.Fragment, { children: [
          /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.Form.TextField, { id: "service", title: "\uC11C\uBE44\uC2A4", placeholder: "api.anthropic.personal", error: errors.service }),
          /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.Form.TextField, { id: "account", title: "\uACC4\uC815", defaultValue: "personal", placeholder: "personal", error: errors.account })
        ] }),
        /* @__PURE__ */ (0, import_jsx_runtime.jsx)(import_api3.Form.PasswordField, { id: "secret", title: entry ? "\uC0C8 API \uD0A4" : "API \uD0A4", value: secret, onChange: setSecret, error: errors.secret })
      ]
    }
  );
}

// src/add-api-key.tsx
var import_jsx_runtime2 = require("react/jsx-runtime");
function AddAPIKey() {
  return /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(KeyForm, {});
}
