# Godot Together
A plugin for real-time collaboration over the network for Godot Engine.

[Wiki & help](https://github.com/Wolfyxon/GodotTogether/wiki/) |
[Troubleshooting](https://github.com/Wolfyxon/GodotTogether/wiki/Troubleshooting) |
[Report bugs](https://github.com/wolfyxon/godotTogether/issues/) |

**[Download](https://github.com/Wolfyxon/GodotTogether/releases/latest)**

![3D editing](.github/media/3d.gif)
![Script editing](.github/media/script.gif)

> [!CAUTION]
> This plugin **may allow** for **remote code execution** or **someone could put malware in your game**.  
> Make sure to **never collaborate** with **people you don't FULLY trust** and do not disable tool script sanitization unless you know what you're doing!
> 
> There's also a risk of your projects becoming corrupted so
> **always make backups** or/and **use version control** like **git**.

## Features
- **Full node sync**: you can edit, add, remove, rename, reorder, reparent and change the type of any node you wish, and others will see it immediately!
- **2D and 3D support**: the type of a node doesn't matter, it will be synced
- **Script sync**: you can freely editing scripts together at the same time without any conflicts
- **Full file sync**: the files in your project are synced in real time
- **Security**: your session can be protected with a password or manual approval and users can be kicked.
- **Optional auto update**: if enabled, the plugin will check for updates and then ask for your permission to install them
- **Can make you a sandwich!**

## Installation
First create a folder called `addons` in your project's directory.

### Getting the plugin
1. Head into the [latest release](https://github.com/Wolfyxon/GodotTogether/releases/latest)
2. Download `GodotTogether.zip`
3. Extract the zip contents into your `addons` folder, under "GodotTogether".
4. Ensure the file structure looks like this
```
yourProject
|_ addons
  |_ GodotTogether
    |_ src
    |_ plugin.cfg
```

### Enabling 
1. Click on **Project** on the top-left toolbar.
2. Go to **Project settings**
3. Go to the **plugins** tab
4. Enable **Godot Together**

You're now good to go!
