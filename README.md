# Neural Noir

A dark Omarchy theme for developers, hackers, and AI-assisted workflows.

Neural Noir pairs a near-black interface with cyan signal lines, teal glass surfaces, and restrained magenta highlights. It ships four 1920×1080 wallpapers and a matching shell surface palette.

![Neural Noir preview](preview.png)

## Desktop showcase

![Neural Noir wallpaper](screenshots/wallpaper.webp)

| Omarchy menu | Neural Noir dock |
| --- | --- |
| ![Omarchy menu](screenshots/menu.webp) | ![Neural Noir dock](screenshots/dock.webp) |

## Wallpapers

| Neon Rain | Neural Core |
| --- | --- |
| ![Neon Rain](backgrounds/1-neon-rain.jpg) | ![Neural Core](backgrounds/2-neural-core.jpg) |

| Circuit Signal | Monorail Noir |
| --- | --- |
| ![Circuit Signal](backgrounds/3-circuit-signal.jpg) | ![Monorail Noir](backgrounds/4-monorail-noir.jpg) |

## Install

```bash
omarchy theme install https://github.com/Prof-bilal/omarchy-neural-noir.git
omarchy theme set Neural Noir
```

## Optional hover dock

The [Neural Noir dock](extras/abullah.dock) is a separate Omarchy Shell plugin. With auto-hide enabled, move the pointer to the bottom center of the screen to reveal it. Move away to hide it again.

From a checkout of this repository, install the plugin into a new directory and enable it in your running Omarchy session:

```bash
dock_dir="$HOME/.config/omarchy/plugins/abullah.dock"
mkdir -p "${dock_dir%/*}" &&
  mkdir "$dock_dir" &&
  cp extras/abullah.dock/* "$dock_dir/" &&
  omarchy plugin validate "$dock_dir" &&
  omarchy-shell shell rescanPlugins &&
  omarchy plugin enable abullah.dock &&
  omarchy plugin disable omarchy.dock &&
  omarchy dock position bottom &&
  omarchy dock autohide on
```

If that directory already exists, the commands stop before copying so you can back up and compare your current plugin. To restore the stock dock, run `omarchy plugin disable abullah.dock` followed by `omarchy plugin enable omarchy.dock`.

## Included

- `colors.toml` — dark cyan/magenta palette
- `shell.toml` — glassy bar, popup, and notification surfaces
- `backgrounds/` — four 1920×1080 Neural Noir wallpapers
- `preview.png` — theme preview

Released under the MIT License; see `LICENSE`.

The menu, cursor, Hyprland window styling, and login screen shown in the desktop setup are local customizations.
