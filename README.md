![ProfileFlow — Every link, in the right profile.](docs/cover.png)

# ProfileFlow

Open work links in your work profile and keep personal tabs in your own browser. ProfileFlow handles web links from other apps, applies your rules and stays in the menu bar or system tray.

[Builds and tests](https://github.com/AlbertoLinde/profile-flow/actions) · [Guía en español](docs/Guia.md) · [Routing tests](Tests/RouterTests.swift)

## Pick once or remember the choice

| Choose a profile | Reopen the last link |
| --- | --- |
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/PickerDark.png"><img alt="Profile picker with the workspace rule selected" src="docs/Picker.png"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/MenuBarDark.png"><img alt="Tray menu with a shortcut to reopen the last link" src="docs/MenuBar.png"></picture> |

These screenshots use the Windows interface with demonstration profiles. Choose **Open once** to leave your rules unchanged. To remember a choice, select a domain, subdomain, path or exact URL. The most specific rule wins.

In **Settings → General → When no rule matches**, select **Only ask with Alt + click** on Windows or **Only ask with ⌥ + click** on Mac. Ordinary clicks follow your rules, then your fallback profile. If an app intercepts the modifier, copy the link and use the clipboard shortcut.

| Action | macOS | Windows |
| --- | --- | --- |
| Choose a profile for a link | ⌥ + click | Alt + click |
| Open a copied link | ⌥⌘L | Ctrl + Alt + L |
| Manage rules | ⌥⌘R | Ctrl + Alt + R |
| Pause or resume | ⌃⌥P | Ctrl + Alt + P |

<details>
<summary>View rules and browser profiles</summary>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/RulesDark.png"><img alt="Manage saved routing rules" src="docs/Rules.png"></picture>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/ProfilesDark.png"><img alt="Manage detected browser profiles" src="docs/Profiles.png"></picture>

</details>

## Build from source

**macOS 14+** · Open the project in Xcode 16 or newer, or run the following from the project root.

```sh
bash build-mac.sh --run
```

For a local Homebrew installation, run `bash Homebrew/install.sh` with Node.js 20+ and Homebrew installed. The local build uses an ad hoc signature. A public tap and a notarized release are pending.

**Windows x64** · Use PowerShell with .NET Framework and Microsoft Edge or Chrome installed.

```powershell
.\Windows\build.ps1
.\Windows\ProfileFlow.exe
```

Keep the app in a stable location before registering it as the default for HTTP and HTTPS. You can try it first by copying a link and using the shortcut. Before uninstalling, switch your default browser back.

## Implementation and tests

- [Mac](Mac) uses SwiftUI and AppKit. [Engine](Engine) contains the shared Swift routing and persistence code. Run `swift test` to exercise the Swift package.
- [Windows](Windows) uses a C# host and a local browser window. The optional [Swift bridge](SwiftBridge) uses the shared matcher.
- The [CI workflow](.github/workflows/build.yml) builds both clients, exercises the Homebrew installation and tests the Windows views with synthetic data. See the [build guide](docs/Guia.md) for individual commands.
- Rules and preferences are stored locally. Browser profiles and exported rules may contain private information. Keep personal backups out of version control.

The bundled [Public Suffix List](Engine/public_suffix.md) is covered by MPL 2.0.
