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

// src/search-api-keys.tsx
var search_api_keys_exports = {};
__export(search_api_keys_exports, {
  default: () => SearchAPIKeys
});
module.exports = __toCommonJS(search_api_keys_exports);
var import_api4 = require("@raycast/api");
var import_react2 = require("react");

// src/commands.ts
function shellQuote(value) {
  return "'" + value.replaceAll("'", "'\\''") + "'";
}
function lookupCommand(entry, executablePath) {
  return `${shellQuote(executablePath)} get ${shellQuote(entry.service)} ${shellQuote(entry.account)}`;
}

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

// src/search-api-keys.tsx
var import_jsx_runtime2 = require("react/jsx-runtime");
function SearchAPIKeys() {
  const [entries, setEntries] = (0, import_react2.useState)([]);
  const [loading, setLoading] = (0, import_react2.useState)(true);
  const [failed, setFailed] = (0, import_react2.useState)(false);
  const { push } = (0, import_api4.useNavigation)();
  async function refresh() {
    setLoading(true);
    try {
      setEntries(await keychain("list"));
      setFailed(false);
    } catch (error) {
      setEntries([]);
      setFailed(true);
      await reportError("API \uD0A4 \uBAA9\uB85D\uC744 \uBD88\uB7EC\uC624\uC9C0 \uBABB\uD588\uC5B4\uC694.", error);
    } finally {
      setLoading(false);
    }
  }
  (0, import_react2.useEffect)(() => {
    void refresh();
  }, []);
  async function copy(entry) {
    try {
      await keychain("copy", entry);
      await (0, import_api4.showHUD)("API \uD0A4\uB97C \uBCF5\uC0AC\uD588\uC5B4\uC694.");
      await (0, import_api4.closeMainWindow)();
    } catch (error) {
      await reportError("API \uD0A4\uB97C \uBCF5\uC0AC\uD558\uC9C0 \uBABB\uD588\uC5B4\uC694.", error);
    }
  }
  async function copyLookup(entry) {
    try {
      await import_api4.Clipboard.copy(lookupCommand(entry, helperPath));
      await (0, import_api4.showHUD)("\uD0A4\uCCB4\uC778 \uC870\uD68C \uBA85\uB839\uC744 \uBCF5\uC0AC\uD588\uC5B4\uC694.");
    } catch (error) {
      await reportError("\uC870\uD68C \uBA85\uB839\uC744 \uBCF5\uC0AC\uD558\uC9C0 \uBABB\uD588\uC5B4\uC694.", error);
    }
  }
  async function migrate() {
    try {
      const report = await keychain("migrate");
      await (0, import_api4.showToast)({
        style: import_api4.Toast.Style.Success,
        title: `API \uD0A4 ${report.migrated}\uAC1C\uB97C iCloud\uB85C \uC62E\uACBC\uC5B4\uC694.`,
        message: report.skipped ? `\uAC19\uC740 \uC774\uB984\uC5D0 \uB2E4\uB978 \uAC12\uC774 \uC788\uB294 ${report.skipped}\uAC1C\uB294 \uC774 Mac\uC5D0 \uB0A8\uACA8 \uB450\uC5C8\uC5B4\uC694.` : void 0
      });
    } catch (error) {
      await reportError("API \uD0A4\uB97C iCloud\uB85C \uC62E\uAE30\uC9C0 \uBABB\uD588\uC5B4\uC694.", error);
    }
    await refresh();
  }
  async function remove(entry) {
    if (!await (0, import_api4.confirmAlert)({
      title: `${entry.name} \uD0A4\uB97C \uC0AD\uC81C\uD560\uAE4C\uC694?`,
      message: entry.local ? "macOS \uD0A4\uCCB4\uC778\uC5D0\uC11C\uB3C4 \uC0AD\uC81C\uB429\uB2C8\uB2E4." : "iCloud \uD0A4\uCCB4\uC778\uC5D0\uC11C \uC0AD\uC81C\uB418\uC5B4 \uB2E4\uB978 Mac\uC5D0\uC11C\uB3C4 \uC0AC\uB77C\uC9D1\uB2C8\uB2E4.",
      primaryAction: { title: "\uC0AD\uC81C", style: import_api4.Alert.ActionStyle.Destructive }
    })) return;
    try {
      await keychain("remove", entry);
      await refresh();
    } catch (error) {
      await reportError("API \uD0A4\uB97C \uC0AD\uC81C\uD558\uC9C0 \uBABB\uD588\uC5B4\uC694.", error);
    }
  }
  const add = /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(
    import_api4.Action,
    {
      title: "API \uD0A4 \uCD94\uAC00",
      icon: import_api4.Icon.Plus,
      shortcut: { modifiers: ["cmd"], key: "n" },
      onAction: () => push(/* @__PURE__ */ (0, import_jsx_runtime2.jsx)(KeyForm, { onSaved: refresh }))
    }
  );
  const reload = /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(import_api4.Action, { title: "\uBAA9\uB85D \uC0C8\uB85C\uACE0\uCE68", icon: import_api4.Icon.ArrowClockwise, shortcut: { modifiers: ["cmd"], key: "r" }, onAction: refresh });
  const localCount = entries.filter((entry) => entry.local).length;
  return /* @__PURE__ */ (0, import_jsx_runtime2.jsxs)(import_api4.List, { isLoading: loading, searchBarPlaceholder: "\uC774\uB984, \uC11C\uBE44\uC2A4 \uB610\uB294 \uACC4\uC815\uC73C\uB85C \uAC80\uC0C9", navigationTitle: "API \uD0A4 \uAC80\uC0C9", children: [
    /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(
      import_api4.List.EmptyView,
      {
        icon: failed ? import_api4.Icon.ExclamationMark : import_api4.Icon.Key,
        title: failed ? "\uBAA9\uB85D\uC744 \uBD88\uB7EC\uC624\uC9C0 \uBABB\uD588\uC5B4\uC694." : "\uC800\uC7A5\uB41C API \uD0A4\uAC00 \uC5C6\uC5B4\uC694.",
        description: failed ? "\uD0A4\uCCB4\uC778 \uC811\uADFC \uAD8C\uD55C\uC744 \uD655\uC778\uD55C \uB4A4 \uC0C8\uB85C\uACE0\uCE68\uD574 \uC8FC\uC138\uC694." : "API \uD0A4\uB97C \uCD94\uAC00\uD558\uBA74 \uC774\uACF3\uC5D0\uC11C \uAC80\uC0C9\uD558\uACE0 \uBCF5\uC0AC\uD560 \uC218 \uC788\uC5B4\uC694. \uB2E4\uB978 Mac\uC5D0\uC11C \uC800\uC7A5\uD55C \uD0A4\uAC00 \uBCF4\uC774\uC9C0 \uC54A\uC73C\uBA74 \uC2DC\uC2A4\uD15C \uC124\uC815 \u2192 Apple \uACC4\uC815 \u2192 iCloud \u2192 \uC554\uD638 \uBC0F \uD0A4\uCCB4\uC778\uC5D0\uC11C \uB3D9\uAE30\uD654\uB97C \uCF1C \uC8FC\uC138\uC694.",
        actions: /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(import_api4.ActionPanel, { children: failed ? reload : add })
      }
    ),
    localCount > 0 && /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(import_api4.List.Section, { title: "iCloud \uB3D9\uAE30\uD654", children: /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(
      import_api4.List.Item,
      {
        title: `\uC774 Mac\uC5D0\uB9CC \uC788\uB294 \uD0A4 ${localCount}\uAC1C\uB97C iCloud\uB85C \uC62E\uAE30\uAE30`,
        icon: import_api4.Icon.Cloud,
        actions: /* @__PURE__ */ (0, import_jsx_runtime2.jsxs)(import_api4.ActionPanel, { children: [
          /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(import_api4.Action, { title: "iCloud\uB85C \uC62E\uAE30\uAE30", icon: import_api4.Icon.Cloud, onAction: migrate }),
          reload
        ] })
      }
    ) }),
    entries.map((entry) => /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(
      import_api4.List.Item,
      {
        title: entry.name,
        icon: import_api4.Icon.Key,
        subtitle: `${entry.service} \xB7 ${entry.account}`,
        keywords: [entry.service, entry.account],
        accessories: entry.local ? [{ text: "\uC774 Mac \uC804\uC6A9", tooltip: "\uC544\uC9C1 iCloud\uB85C \uC62E\uAE30\uC9C0 \uC54A\uC740 \uD0A4\uC608\uC694." }] : [],
        actions: /* @__PURE__ */ (0, import_jsx_runtime2.jsxs)(import_api4.ActionPanel, { children: [
          /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(import_api4.Action, { title: "API \uD0A4 \uBCF5\uC0AC", icon: import_api4.Icon.CopyClipboard, onAction: () => copy(entry) }),
          /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(
            import_api4.Action,
            {
              title: "\uC870\uD68C \uBA85\uB839 \uBCF5\uC0AC",
              icon: import_api4.Icon.Terminal,
              shortcut: { modifiers: ["cmd", "shift"], key: "c" },
              onAction: () => copyLookup(entry)
            }
          ),
          /* @__PURE__ */ (0, import_jsx_runtime2.jsxs)(import_api4.ActionPanel.Section, { children: [
            add,
            /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(import_api4.Action, { title: "API \uD0A4 \uC218\uC815", icon: import_api4.Icon.Pencil, shortcut: { modifiers: ["cmd"], key: "e" }, onAction: () => push(/* @__PURE__ */ (0, import_jsx_runtime2.jsx)(KeyForm, { entry, onSaved: refresh })) }),
            reload,
            /* @__PURE__ */ (0, import_jsx_runtime2.jsx)(import_api4.Action, { title: "API \uD0A4 \uC0AD\uC81C", icon: import_api4.Icon.Trash, style: import_api4.Action.Style.Destructive, onAction: () => remove(entry) })
          ] })
        ] })
      },
      JSON.stringify([entry.service, entry.account])
    ))
  ] });
}
