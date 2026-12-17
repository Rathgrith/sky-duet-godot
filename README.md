# Sky Duet · 东方云隙战线

English · [简体中文](README.zh-CN.md)

A free, unofficial Touhou Project fan game. Fly four missions with Reimu or Marisa. Use your fighter to chase targets and break their guard, then deploy your partner to fight at close range. One hit sends her back to the aircraft.

**Working copy.** I made this to try out a combat system. I have no plans for further development. The menus and subtitles are in Chinese, with synthesized Japanese radio voices.

[![Sky Duet in flight](desktop/flight.png)](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Expert.mp4)

[Expert flight demo](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Expert.mp4) · 47 seconds, 1080p60 with game audio. Scripted keyboard inputs fly three drills at normal speed, from the fire ring to a cockpit dive over the ice.

## Play offline

[macOS Universal](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-macOS-universal.zip) · [Windows x64](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Windows-x64.zip) · [Linux x64](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Linux-x64.tar.gz) · [Linux ARM64](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Linux-arm64.tar.gz)

Extract the entire archive. Open `SkyDuet.app` on macOS or run `SkyDuet` on Linux and `SkyDuet.exe` on Windows. Keep the data files beside the executable. The macOS build is locally signed and not notarized. Only macOS on Apple silicon has been tested on hardware.

Start with **01 云上截击**. For manual flight, select **系统设置 → 专家**. In the enemy drills (**F** on the title screen), try **朱雀** and fly through the blue ring to turn the fire wings back on their owner.

| Action | Keyboard | Controller |
| --- | --- | --- |
| Pitch / roll | W S / A D | Left stick |
| Yaw | Q E | LB / RB |
| Accelerate / brake | Shift / Space | RT / LT |
| Gun / missile | J / F | A / B |
| Next target / objective | T / B | Y / D-pad left |
| Deploy or recall partner | V | X |
| Special weapon / jam | G / R | D-pad right / up |
| Pause | Esc | Start |

## Source

Open `godot/project.godot` in Godot 4.5.1. On macOS, `bash tools/package-godot.sh` builds all four archives. The public build uses illustrated partners in the 3D world. The original VRM models are excluded.

[Credits and asset terms](CREDITS.txt) · [Touhou Project fan content guidelines](https://touhou-project.news/guideline/)
