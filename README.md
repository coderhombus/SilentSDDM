> [!WARNING]
> This theme requires **SDDM v0.21.0 or newer**. Make sure your distro provides the correct version before installing.

https://github.com/user-attachments/assets/dd63c526-34d6-45ec-8a7d-5c29bf08c702

# Presets

<details>
  <summary>configs/default.conf</summary>

https://github.com/user-attachments/assets/3a03e859-c6b9-4c4b-bf7f-ab610b94eb28

</details>

<details>
  <summary>configs/rei.conf</summary>

https://github.com/user-attachments/assets/adc9491c-5078-4fb3-86ea-9b91be151412

</details>

<details>
  <summary>configs/ken.conf</summary>

https://github.com/user-attachments/assets/f0538425-c2e6-450e-9f40-d12b7bdbaa86

</details>

<details>
  <summary>configs/silvia.conf</summary>

https://github.com/user-attachments/assets/c90799f7-52bb-4c90-90db-4890281991c1

</details>

<details>
  <summary>configs/everforest.conf</summary>
<img src="https://github.com/uiriansan/SilentSDDM/blob/main/docs/previews/everforest.png" width="100%" />
</details>

<details>
  <summary>configs/catppuccin-latte.conf</summary>
<img src="https://github.com/uiriansan/SilentSDDM/blob/main/docs/previews/catppuccin-latte.png" width="100%" />
</details>

<details>
<summary>configs/catppuccin-frappe.conf</summary>
<img src="https://github.com/uiriansan/SilentSDDM/blob/main/docs/previews/catppuccin-frappe.png" width="100%" />
</details>

<details>
  <summary>configs/catppuccin-macchiato.conf</summary>
<img src="https://github.com/uiriansan/SilentSDDM/blob/main/docs/previews/catppuccin-macchiato.png" width="100%" />
</details>

<details>
  <summary>configs/catppuccin-mocha.conf</summary>
<img src="https://github.com/uiriansan/SilentSDDM/blob/main/docs/previews/catppuccin-mocha.png" width="100%" />
</details>

<details>
  <summary>configs/nord.conf</summary>
<img src="https://github.com/uiriansan/SilentSDDM/blob/main/docs/previews/nord.png" width="100%" />
</details>

[`Customization guide`](#Customizing)

# Dependencies

- SDDM ≥ 0.21;
- QT ≥ 6.5;
- qt6-svg;
- qt6-virtualkeyboard
- qt6-multimedia
- qt6-imageformats

# Installation
[`Install script`](#Install-script) [`AUR packages`](#AUR-packages-for-arch) [`GURU package`](#GURU-package-for-gentoo) [`NixOS flake`](#NixOS-flake) [`Manual installation`](#Manual-installation) [`Pling/KDE Store`](#plingkde-store)

## Install script
Just clone the repo and run the script:

```bash
git clone -b main --depth=1 https://github.com/uiriansan/SilentSDDM && cd SilentSDDM && ./install.sh
```

The script installs the dependencies, copies the theme to `/usr/share/sddm/themes/silent/`, installs the fonts and writes its SDDM settings to `/etc/sddm.conf.d/silent.conf` (your `/etc/sddm.conf` is left alone, except that a conflicting `Current=` theme line is commented out, with a backup saved as `/etc/sddm.conf.silent-bak`). It's safe to run again.

| Option | What it does |
| --- | --- |
| `--skip-deps` | Don't install packages. |
| `--skip-fonts` | Don't install the bundled Red Hat fonts. |
| `--greeter=wayland` | Run the login screen on Wayland (weston, or kwin if it's installed). |
| `--greeter=x11` | Run the login screen on X11, SDDM's default (needs `xorg-server`). |
| `--enable-sddm` | Make SDDM the display manager from the next boot, disabling the current one. |
| `--uninstall` | Remove the theme, its config file and its backups, and re-enable your previous theme. |

When it finishes, it warns you about anything that would stop the theme from showing up: another display manager (such as plasma-login-manager) being active, Xorg missing for an X11 login screen, or settings in other config files that override the theme's.

> [!TIP]
> **Wayland-only setups (niri, Hyprland, sway…):** SDDM's login screen runs on X11 unless told otherwise. On Arch-based systems the installer adds `xorg-server` if it's missing; to avoid Xorg entirely, use `./install.sh --greeter=wayland` instead.

> [!IMPORTANT]
> Make sure to test the theme before rebooting by running `./test.sh`, otherwise you might end up with a broken login screen. Refer to the [snippets page](https://github.com/uiriansan/SilentSDDM/wiki/Snippets) if something goes wrong and [open an issue](https://github.com/uiriansan/SilentSDDM/issues/new/choose) if you don't find the solution there.

## AUR packages for Arch
If you run Arch Linux, consider installing one of the AUR packages:

##### [`Stable version`](https://aur.archlinux.org/packages/sddm-silent-theme):
```bash
yay -S sddm-silent-theme
```
##### [`Git version`](https://aur.archlinux.org/packages/sddm-silent-theme-git):
```bash
yay -S sddm-silent-theme-git
```
Then, select the theme and set the environment variables in an SDDM config file:
```bash
sudo mkdir -p /etc/sddm.conf.d
sudo tee /etc/sddm.conf.d/silent.conf >/dev/null <<'EOF'
[Theme]
Current=silent

[General]
InputMethod=qtvirtualkeyboard
GreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard
EOF
```
> [!NOTE]
> SDDM reads `/etc/sddm.conf` *after* `/etc/sddm.conf.d/`, so if `/etc/sddm.conf` sets its own `Current=` under `[Theme]`, comment that line out.

Finally, test the theme to make sure everything is working:
```bash
cd /usr/share/sddm/themes/silent/
./test.sh
```
> [!IMPORTANT]
> Refer to the [snippets page](https://github.com/uiriansan/SilentSDDM/wiki/Snippets) if something goes wrong and [open an issue](https://github.com/uiriansan/SilentSDDM/issues/new/choose) if you don't find the solution there.

## GURU package for Gentoo
If you run Gentoo linux, consider installing the GURU package

1. Enable the GURU repository
```bash
emerge -av eselect-repository
eselect repository enable guru
emaint sync -r guru
```

2. Unmask the required packages. Add this to your packages.accept_keywords:
```
# for the git version use
# x11-misc/silent-sddm-theme **
x11-misc/silent-sddm-theme ~amd64
media-fonts/redhat ~amd64
```

3. Install SilentSDDM
```bash
emerge -av x11-misc/silent-sddm-theme
```

4. Select the theme and set the environment variables, then reboot (or log out):
```bash
sudo mkdir -p /etc/sddm.conf.d
sudo tee /etc/sddm.conf.d/silent.conf >/dev/null <<'EOF'
[Theme]
Current=silent

[General]
InputMethod=qtvirtualkeyboard
GreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard
EOF
```
> [!NOTE]
> SDDM reads `/etc/sddm.conf` *after* `/etc/sddm.conf.d/`, so if `/etc/sddm.conf` sets its own `Current=` under `[Theme]`, comment that line out.

## NixOS flake
For NixOS with flakes enabled, first include this flake into your flake inputs:
```nix
inputs = {
   silentSDDM = {
      url = "github:uiriansan/SilentSDDM";
      inputs.nixpkgs.follows = "nixpkgs";
   };
};
```

Next, import the default nixosModule and set the enable option
```nix
{
  inputs,
  ...
}: {
    imports = [inputs.silentSDDM.nixosModules.default];
    programs.silentSDDM = {
        enable = true;
        theme = "rei";
        # settings = { ... }; see example in module
    };
}
```

That's it! SilentSDDM should now be installed and configured.
You may now run the `test-sddm-silent` executable for testing.
For further configuration read the [module](./nix/module.nix) option descriptions and examples.

> [!NOTE]
> Since the module adds extra dependencies to SDDM, 
> you may need to restart for the theme to work correctly.

### Local development and testing under nix
First git clone the repository and cd into the resulting directory
```bash
git clone https://github.com/uiriansan/SilentSDDM.git
cd SilentSDDM/
```

Now you may make changes to the contents and test them out using the
following

```bash
nix run .#test
```

> [!IMPORTANT]
> Refer to the [snippets page](https://github.com/uiriansan/SilentSDDM/wiki/Snippets) if something goes wrong and [open an issue](https://github.com/uiriansan/SilentSDDM/issues/new/choose) if you don't find the solution there.

## Manual installation

### 1. Install dependencies:

#### Arch Linux

```bash
sudo pacman -S --needed sddm qt6-svg qt6-virtualkeyboard qt6-multimedia-ffmpeg qt6-imageformats
```

#### Void Linux

```bash
sudo xbps-install sddm qt6-svg qt6-virtualkeyboard qt6-multimedia qt6-imageformats
```

#### Fedora

```bash
sudo dnf install sddm qt6-qtsvg qt6-qtvirtualkeyboard qt6-qtmultimedia qt6-qtimageformats
```

#### OpenSUSE

```bash
sudo zypper install sddm-qt6 libQt6Svg6 qt6-virtualkeyboard qt6-virtualkeyboard-imports qt6-multimedia qt6-multimedia-imports qt6-imageformats
```

### 2. Clone this repo:
```bash
git clone -b main --depth=1 https://github.com/uiriansan/SilentSDDM
cd SilentSDDM/
```
> [!NOTE]
> You can also get the compressed files from the [latest release](https://github.com/uiriansan/SilentSDDM/releases/latest).

### 3. Test the theme to make sure you have all dependencies:
```bash
./test.sh
```
> [!IMPORTANT]
> Refer to the [snippets page](https://github.com/uiriansan/SilentSDDM/wiki/Snippets) if something goes wrong and [open an issue](https://github.com/uiriansan/SilentSDDM/issues/new/choose) if you don't find the solution there.

### 4. Copy the theme to `/usr/share/sddm/themes/silent/`:
```bash
./update.sh
```
This copies only the files the login screen needs (no `.git` or Nix files). If you'd rather do it by hand: `sudo mkdir -p /usr/share/sddm/themes/silent && sudo cp -rf . /usr/share/sddm/themes/silent/`.

### 5. Install the fonts:
```bash
sudo cp -r fonts/redhat fonts/redhat-vf /usr/share/fonts/
sudo fc-cache -f
```

### 6. Select the theme and set the environment variables:
```bash
sudo mkdir -p /etc/sddm.conf.d
sudo tee /etc/sddm.conf.d/silent.conf >/dev/null <<'EOF'
[Theme]
Current=silent

[General]
InputMethod=qtvirtualkeyboard
GreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard
EOF
```
> [!NOTE]
> SDDM reads `/etc/sddm.conf` *after* `/etc/sddm.conf.d/`, so if `/etc/sddm.conf` sets its own `Current=` under `[Theme]`, comment that line out.

## Pling/KDE Store
The theme is also available in [Planet Linux'ing Groups](https://www.pling.com/p/2298627/) & [KDE Store](https://store.kde.org/p/2298627).

# Customizing

The preset configs are located in `./configs/`. To change the active config, edit `./metadata.desktop` and replace the value of `ConfigFile=`:

```bash
ConfigFile=configs/<your_preferred_config>.conf
```

## Working in your cloned repo

SDDM only reads the installed copy in `/usr/share/sddm/themes/silent/`, so the simplest workflow is to make all your changes in the cloned repo, test them there, and then copy them over with `update.sh`:

```bash
./test.sh                  # preview your working copy
./update.sh                # show what changed, confirm, copy to /usr/share/sddm/themes/silent/
```

| Command | What it does |
| --- | --- |
| `./update.sh -n` | Only show what would change. |
| `./update.sh -y` | Apply without asking. |
| `./update.sh --test` | Apply, then preview the installed copy. |
| `./update.sh --restore` | Swap the installed theme with the backup; run it again to undo. |
| `./update.sh --no-backup` | Don't make a backup this time. |
| `./update.sh --check` | Exit with 0 if the installed theme matches the repo, 1 if not. |

Your repo is the source of truth: files you delete there are deleted from the installed copy too (SDDM's own `theme.conf.user` is never touched). Before each change, the installed theme is backed up to `/var/backups/silent-sddm/silent`; only the newest backup is kept.

Changes show up the next time the login screen appears (log out or reboot). Don't restart `sddm.service` from inside your session, as that ends it.

### Testing

| Command | What it does |
| --- | --- |
| `./test.sh` | Preview the theme from the repo. Also tells you if the installed copy is out of date. |
| `./test.sh --installed` | Preview the installed copy, which is what SDDM actually uses. |
| `./test.sh --config nord` | Preview another config from `configs/` without editing `metadata.desktop`. |
| `./test.sh --debug` | Show the greeter's output live. |

Logging in is disabled in test mode, so the spinner never finishes. If the greeter reports QML errors, `test.sh` prints them when you close the window, with the path to the full log.

<br/>

You can also create your own config file. There's a guide with the list of available options (there are more than 200 of them xD) in the [wiki](https://github.com/uiriansan/SilentSDDM/wiki/Customizing).

> [!IMPORTANT]
> Don't forget to test the theme after every change by running `./test.sh`, otherwise you might end up with a broken login screen.

There are some extra tips on how to customize the theme on the [snippets page](https://github.com/uiriansan/SilentSDDM/wiki/Snippets).

## Avatars

```bash
./change_avatar.sh ~/Pictures/me.jpg            # your own avatar
./change_avatar.sh <username> <image>           # another user's
./change_avatar.sh --restore                    # put the previous one back
```
The image is rotated according to its EXIF data, centre-cropped to a square, resized to 256×256 (`--size N` to change that) and saved as `<username>.face.icon` in SDDM's faces folder (`FacesDir`, `/usr/share/sddm/faces` by default). Needs ImageMagick (`sudo pacman -S imagemagick`). The newest previous avatar is kept as `<username>.face.icon.bkp`.

## Placeholder for video backgrounds

Video backgrounds take a moment to load. To show a still image meanwhile, extract a frame and set it as `animated-background-placeholder`:
```bash
./backgrounds/extract_first_frame.sh backgrounds/my-video.mp4     # -> backgrounds/my-video.png
```
It takes frame 34 by default because many live wallpapers fade in from black; use `-f 0` for the very first frame, `-o file.png` to choose the output and `-y` to overwrite. Needs `ffmpeg`.

# Acknowledgements

- [Keyitdev/sddm-astronaut-theme](https://github.com/Keyitdev/sddm-astronaut-theme): inspiration and code reference;
- [Match-Yang/sddm-deepin](https://github.com/Match-Yang/sddm-deepin): inspiration and code reference;
- [qt/qtvirtualkeyboard](https://github.com/qt/qtvirtualkeyboard): code reference;
- [Joyston Judah](https://www.pexels.com/photo/white-and-black-mountain-wallpaper-933054/): background;
- [DesktopHut](https://www.desktophut.com/blue-light-anime-girl-6794): background;
- [MoeWalls](https://moewalls.com/anime/ken-kaneki-tokyo-ghoul-re-3-live-wallpaper/): background;
- [MoeWalls](https://moewalls.com/anime/anime-girl-nissan-silvia-live-wallpaper/): background;
- [iconify.design](https://iconify.design/): icons
