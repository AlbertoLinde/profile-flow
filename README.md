![ProfileFlow — Every link, in the right profile.](docs/cover.png)

<p align="center">
  <strong>macOS 14+ &nbsp; · &nbsp; Windows x64 &nbsp; · &nbsp; 1.1 preview</strong><br>
  <a href="#install">Install</a> &nbsp;·&nbsp;
  <a href="#homebrew">Homebrew</a> &nbsp;·&nbsp;
  <a href="#your-first-rule">First rule</a> &nbsp;·&nbsp;
  <a href="#shortcuts">Shortcuts</a> &nbsp;·&nbsp;
  <a href="docs/Guia.md">Español</a>
</p>

## ProfileFlow

A teammate sends a Slack link. You click it, land in your personal Chrome profile and get asked to sign in again.

**ProfileFlow opens each link in the browser profile you choose.** Tell it once that `studio.slack.com` belongs in **Work** and `friends.slack.com` belongs in **Personal**. Both can stay signed in. ProfileFlow waits in the macOS menu bar or Windows system tray.

On Windows, click the tray icon for a compact menu. To open Rules on left-click, enable **Settings → General → System → Open full window on tray click**. Right-click always opens the compact menu.

## Install

See [all releases](https://github.com/AlbertoLinde/profile-flow/releases) for the latest packages. The direct links below are for the 1.1 preview.

| Platform | Download | After extracting |
| --- | --- | --- |
| **macOS 14+** · Apple silicon and Intel | [ProfileFlow-macOS.zip](https://github.com/AlbertoLinde/profile-flow/releases/download/v1.1/ProfileFlow-macOS.zip) | Move `ProfileFlow.app` to **Applications** and open it. |
| **Windows x64** · Edge or Chrome required | [ProfileFlow-Windows-x64.zip](https://github.com/AlbertoLinde/profile-flow/releases/download/v1.1/ProfileFlow-Windows-x64.zip) | Keep `ProfileFlow.exe` in a permanent folder and run it. |

[Release notes](https://github.com/AlbertoLinde/profile-flow/releases/tag/v1.1) · [SHA-256 checksums](https://github.com/AlbertoLinde/profile-flow/releases/download/v1.1/SHA256SUMS.txt) · [Build and test results](https://github.com/AlbertoLinde/profile-flow/actions/runs/50099867446)

> [!IMPORTANT]
> ProfileFlow 1.1 is a preview. The Mac build has an ad hoc signature and has not been notarized. Windows builds are unsigned. If your system blocks a download, you can [build from source](#development).

### Homebrew

Install the prebuilt universal app from the [ProfileFlow tap](https://github.com/AlbertoLinde/homebrew-tap). No compiler is required.

```sh
brew install --cask albertolinde/tap/profileflow
open /Applications/ProfileFlow.app
```

To update, quit ProfileFlow and run `brew update && brew upgrade --cask albertolinde/tap/profileflow`. To remove it, switch your default browser back and run `brew uninstall --cask albertolinde/tap/profileflow`.

<details>
<summary>Build a local Cask instead</summary>

With Xcode 16+, Homebrew and Node.js 20+ installed, run `bash Homebrew/install.sh` from the repository root. This option builds locally and uses a separate tap. Keep the checkout and its generated ZIP for reinstalls. Remove the local Cask with `brew uninstall --cask local/profileflow/profileflow` before switching to the public tap.

</details>

## Your first rule

1. **Try the picker.** Choose **Skip for now** during setup. Copy a web link and press **⌥⌘L** on Mac or **Ctrl + Alt + L** on Windows.
2. **Choose what to remember.** For a Slack workspace, leave **Remember my choice for** checked, select **Subdomain**, then open the link in **Work**. Other workspaces keep their own rules.
3. **Enable automatic routing.** In **Settings → General**, select **Make Default**. Confirm HTTP and HTTPS in your system settings. Test the same link from a chat or email app.

| Choose where a link opens | Change your mind |
| --- | --- |
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/PickerDark.png"><img alt="Work and Personal profiles with Subdomain selected" src="docs/Picker.png"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/MenuBarDark.png"><img alt="ProfileFlow tray menu showing the last link and Reopen in action" src="docs/MenuBar.png"></picture> |
| Use **Open once** to leave your rules untouched. | Select **Reopen in…** from the tray or menu bar to send the last link to another profile. |

<sub>Windows screenshots with demo profiles. The gallery follows your light or dark theme.</sub>

### Prefer ordinary clicks to open immediately?

In **Settings → General**, choose a **Fallback profile**. Under **When no rule matches**, select **Only ask with ⌥ + click** on Mac or **Only ask with Alt + click** on Windows.

- **Click** to use a saved rule. If none applies, the fallback profile opens.
- **Hold Option or Alt while clicking** to choose a different profile, even for a saved rule.
- **Pause routing** to send incoming links to the fallback profile temporarily.

## How rules work

For `https://studio.slack.com/archives/demo/weekly`, ProfileFlow checks enabled rules in this order.

| Priority | Scope | Example | Applies to |
| --- | --- | --- | --- |
| 1 | Exact URL | `https://studio.slack.com/archives/demo/weekly` | This address, including any query string. Fragments are ignored. |
| 2 | Path | `studio.slack.com/archives/*` | Links under this path. The longest matching path wins. |
| 3 | Subdomain | `studio.slack.com` | This workspace. |
| 4 | Domain | `slack.com` | All Slack workspaces, unless a more specific rule wins. |

<details>
<summary><strong>Manage rules and profiles</strong> · View screenshots</summary>

Search **Rules** to edit a destination or disable a rule without deleting it.

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/RulesDark.png"><img alt="Rules list with a saved workspace and its destination profile" src="docs/Rules.png"></picture>

Use **Profiles** to rename profiles in ProfileFlow, hide them from the picker or rescan after adding a browser account.

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/ProfilesDark.png"><img alt="Profiles screen with Chrome and Edge profiles and visibility switches" src="docs/Profiles.png"></picture>

</details>

## Shortcuts

| Action | macOS | Windows |
| --- | --- | --- |
| Choose a profile for an incoming link | ⌥ Option + click | Alt + click |
| Pick a profile for a copied link | ⌥⌘L | Ctrl + Alt + L |
| Manage rules | ⌥⌘R | Ctrl + Alt + R |
| Pause or resume | ⌃⌥P | Ctrl + Alt + P |
| Open once in the picker | ⌘ Return | Ctrl + Enter |
| Choose by position in the picker | 1–9 | 1–9 |

Change global keyboard shortcuts under **Settings → Shortcuts**. If an app intercepts Option or Alt, copy the link and use the clipboard shortcut.

## Common questions

<details>
<summary><strong>Which browsers can I use?</strong></summary>

Both clients look for Chrome, Edge, Brave, Chromium, Vivaldi and Firefox. macOS also offers Safari as one destination. Firefox may reuse an existing session. The Windows interface uses Edge or Chrome even when another browser opens your links.

</details>

<details>
<summary><strong>Why did a link stay in the current browser?</strong></summary>

ProfileFlow receives links that apps hand to the operating system. Browsers usually keep clicks inside an open tab. Try a link from an external app, check both HTTP and HTTPS associations and confirm routing is on. For a missing profile, open **Profiles → Rescan**.

</details>

<details>
<summary><strong>What stays on my device?</strong></summary>

Rules are matched locally. Windows stores preferences and rules in `%LOCALAPPDATA%\ProfileFlow\settings.json` and serves the interface on loopback. macOS stores rules under `~/Library/Application Support/ProfileFlow` and preferences in UserDefaults. To display icons, the Mac client may contact a site's HTTPS root or favicon.

Exact URL rules can retain query parameters. Use **Open once** for private links and keep exported backups out of version control.

</details>

## Development

From the repository root, build the client for your platform.

**macOS** · [SwiftUI and AppKit](Mac) · [Swift routing engine](Engine)

```sh
bash build-mac.sh --run
```

**Windows** · [C# host and browser interface](Windows) · [Optional Swift bridge](SwiftBridge)

```powershell
.\Windows\build.ps1
.\Windows\ProfileFlow.exe
```

The [CI workflow](.github/workflows/build.yml) runs the [Swift tests](Tests) on both platforms. It checks the universal Mac binary, installs the Cask, verifies the welcome window and uninstalls the app. Windows tests cover rule matching, the host, six embedded screens and the Swift bridge.

[Release automation](docs/Releases.md) · [Build guide in Spanish](docs/Guia.md) · [Public Suffix List attribution · MPL 2.0](Engine/public_suffix.md)
