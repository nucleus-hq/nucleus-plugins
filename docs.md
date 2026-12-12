# Plugin Documentation

How to write a plugin for nucleus-shell (v1.1+).

## Where plugins live

Plugins are installed in `~/.config/nucleus-shell/plugins/<id>/`. **The folder name is the plugin id**
and must be used as the id everywhere (manifest, config keys, ...). Ids may only contain letters,
digits, `.`, `_` and `-`, and must start with a letter or digit.

## Files

| File | Required | Purpose |
| --- | --- | --- |
| `Main.qml` | **yes** | Root of the plugin. Loaded while the plugin is enabled. |
| `manifest.json` | recommended | Name, version, author, description. Without it the plugin still works, but is listed by its id and cannot be published to the store. |
| `Settings.qml` | no | Shown on *Settings > Plugins* under the plugin while it is enabled. |
| `PluginConfigData.qml` | no | Default values for the plugin's config. |

A plugin without a `Main.qml` is listed but cannot be enabled.

## Lifecycle

* Installing a plugin **never runs it**. The user turns it on with the switch on *Settings > Plugins*.
  The switch is stored at `plugins.<id>.enabled`; do not add your own "Enabled" option.
* While a plugin is enabled its `Main.qml` is loaded (lazily, through a `LazyLoader`); disabling it
  unloads it. Enabling/disabling one plugin does not affect the others.
* Anything a plugin changed through `Contracts` (see below) is only restored when the shell is
  reloaded (the Plugins page has a *Reload shell* button).

## `manifest.json`

```json
{
  "id": "example",
  "name": "Example Plugin",
  "version": "0.1.0",
  "author": "unknown",
  "description": "An example plugin",
  "requires_nucleus": ">=1.1.0"
}
```

JSON has no comments, so don't add any. `version` is compared as a plain string by the store
(a different version than the installed one shows "Update available"). `requires_nucleus` is
informational: it is shown in the store but not enforced.

## `Main.qml`

Any Quickshell object (`Scope`, `PanelWindow`, ...). Everything the plugin does starts here.

```qml
import QtQuick
import Quickshell
import qs.config

Scope {
    // read the plugin's settings like this (never from PluginConfigData):
    readonly property bool compact: Config.runtime.plugins.example?.compact ?? false
}
```

## `PluginConfigData.qml`

Declares default settings. Both styles work (a `pragma Singleton` is allowed but not needed):

```qml
import QtQuick

QtObject {
    readonly property var defaults: ({
        compact: false,
        size: 3
    })
}
```

* Only what is inside `defaults` is recognised.
* Defaults are merged into `plugins.<id>` **only for keys that are missing**, so user changes are
  never overwritten. Add new keys in a later version and they appear automatically.
* `enabled` is always forced to `false` for a new plugin, whatever `defaults` says.
* Read values with `Config.runtime.plugins.<id>.<key>`, not from `PluginConfigData.defaults`
  (that is only a template, not the stored config).

## `Settings.qml`

The options page for the plugin (shown while the plugin is enabled):

```qml
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.modules.components

ColumnLayout {
    spacing: 15

    StyledText {
        text: "Example Plugin"
        font.pixelSize: 20
        font.bold: true
    }

    StyledSwitchOption {
        title: "Compact mode"
        description: "Use a smaller layout."
        prefField: "plugins.example.compact"   // "example" = the plugin id
    }
}
```

To change a value from code use `Config.updateKey(["plugins", "example", "compact"], true)`.
The array form is safe for any key; the dotted string form (`"plugins.example.compact"`) is too,
as long as no part contains a dot.

> Don't keep a reference to `Config.runtime.plugins.<id>` in a variable. The object is replaced
> whenever a value changes. Read `Config.runtime.plugins.<id>.<key>` inside the binding instead.

## Using other files of your plugin

`Main.qml` is loaded from its real path, so sibling `.qml` files in the plugin folder can normally
be used as types directly (`MyWidget {}`). If a file is reported as "not a type", load it by URL
instead, which always works:

```qml
Loader {
    source: Qt.resolvedUrl("MyWidget.qml")
}
```

## Replacing shell modules (`Contracts`)

Plugins such as a custom bar or power menu can replace a built-in module through `Contracts`
(`import qs.services`). Every module has a slot:

| Slot | Module |
| --- | --- |
| `Contracts.bar` | Bar |
| `Contracts.powerMenu` | Power menu |
| `Contracts.launcher` | Launcher |
| `Contracts.overlays` | Overlays |
| `Contracts.sidebarLeft` / `Contracts.sidebarRight` | Sidebars |
| `Contracts.lockScreen` | Lock screen |
| `Contracts.notifications` | Notifications |
| `Contracts.background` | Wallpaper / desktop clock |
| `Contracts.dock` | Dock |

Settings, IPC and Globals cannot be overridden.

```qml
import Quickshell
import qs.services

Scope {
    Component.onCompleted: {
        Contracts.bar.override(Qt.resolvedUrl("MyBar.qml"))   // use my bar instead
        // Contracts.dock.disable()                           // or: don't load a dock at all
    }
}
```

| Member | |
| --- | --- |
| `override(url)` | Load `url` instead of the built-in module |
| `disable()` / `enable()` | Stop / resume loading the module |
| `reset()` | Back to the built-in module and enabled |
| `overridden`, `disabled` | Current state (read-only) |
| `source`, `active` | What is loaded right now (read-only: use the functions above) |
| `Contracts.resetAll()` | `reset()` on every slot |

Because `Main.qml` is only loaded while the plugin is enabled, you don't need to check the plugin's
own `enabled` flag before overriding.

### Per-monitor settings in a custom bar or background

Don't read `Config.runtime.bar` / `Config.runtime.monitors` directly. Use the resolver, which
applies per-monitor overrides (when the user enabled them) and always returns every field:

```qml
ConfigResolver.bar(screen.name).position     // "top" | "bottom" | "left" | "right"
ConfigResolver.wallpaper(screen.name)        // file:// url of the wallpaper for that monitor
```

## Keeping a plugin cheap

The shell stays idle when nothing is on screen; plugins should too.

* Don't run timers or processes while your UI is hidden. If your plugin shows live system data,
  request it only while visible:

  ```qml
  import qs.services
  Demand { target: SystemDetails; active: myWindow.visible }
  ```
  `Demand` works with any service that has `acquire()` / `release()` (`SystemDetails`, `Time` for
  per-second ticks, `Zenith`).
* Put heavy UI in a `LazyLoader` / `Loader` with `active:` tied to when it is needed.
* Prefer events (`Process` + `SplitParser` on a `--monitor`/`subscribe` command, `FileView` with
  `watchChanges`) over polling.

## Distributing a plugin

The store lists every folder in the plugin repository that contains a `manifest.json`
(`<id>/manifest.json`, `<id>/Main.qml`, ...). To publish, fork the plugin repository, add your
folder and open a pull request. Plugin ids must be unique within a repository.

To try your own repository or a local clone before publishing:

```sh
NUCLEUS_PLUGIN_REPO=/path/or/url/to/your/repo.git quickshell -c nucleus-shell
```

(`NUCLEUS_PLUGIN_DIR` changes where plugins are installed, `NUCLEUS_PLUGIN_CACHE` where the store
repo is cloned.)

## Changes from v1.0.x

* `Contracts.<slot>.source` and `.active` are read-only; use `override()`, `disable()`, `enable()`, `reset()`.
* A plugin no longer enables itself through `enabled: true` in its defaults.
* `PluginLoader`, `PluginParser` and `PluginSettingsLoader` no longer exist
  (replaced by `PluginManager`, `PluginStore`, `PluginHost`).
* Config updates replace objects instead of mutating them; don't cache `Config.runtime.plugins.<id>`.
