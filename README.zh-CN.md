# 东方云隙战线 · Sky Duet

[English](README.md) · 简体中文

一款免费的东方 Project 非官方同人空战游戏。四关都能选择灵梦或魔理沙。用战机高速追击、打破架势，再让搭档离机近战。搭档受击一次就会被强制召回。

**这是用来验证玩法的工作版本（working copy）。** 做到这里就先告一段落，暂无继续深入开发的计划。游戏使用中文界面和字幕，日语无线电为合成语音。

[![实机飞行画面](desktop/flight.png)](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Expert.mp4)

[专家操控实机演示](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Expert.mp4) · 47 秒，1080p60，含游戏原声。脚本发送键盘输入，按原速完成朱雀穿环、黑冠断翼与极夜俯冲。

## 离线试玩

[macOS Universal](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-macOS-universal.zip) · [Windows x64](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Windows-x64.zip) · [Linux x64](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Linux-x64.tar.gz) · [Linux ARM64](https://github.com/Rathgrith/sky-duet-godot/releases/download/v1.0.36/SkyDuet-Linux-arm64.tar.gz)

完整解压后，macOS 打开 `SkyDuet.app`，Windows 运行 `SkyDuet.exe`，Linux 运行 `SkyDuet`。请保留同目录的数据文件。macOS 版采用本地签名，未经 Apple 公证。目前只在 Apple 芯片的 Mac 上做过真机测试。

建议从 **01 云上截击** 开始。在「系统设置」里选「专家」可手动控制滚转。也可以在标题页按 **F** 进入敌机演练，选第二关的「朱雀」，试着穿过蓝环，让火翼反击敌机。

| 操作 | 键盘 | 手柄 |
| --- | --- | --- |
| 俯仰 / 滚转 | W S / A D | 左摇杆 |
| 偏航 | Q E | LB / RB |
| 加速 / 减速 | Shift / 空格 | RT / LT |
| 机炮 / 导弹 | J / F | A / B |
| 切换敌机 / 任务目标 | T / B | Y / 十字键左 |
| 放出或召回搭档 | V | X |
| 特武 / 干扰 | G / R | 十字键右 / 上 |
| 暂停 | Esc | Start |

## 工程

用 Godot 4.5.1 打开 `godot/project.godot`。在 macOS 上运行 `bash tools/package-godot.sh` 可生成四个安装包。公开版在 3D 场景里使用搭档立绘，不含原始 VRM 模型。

[制作人员与素材许可](CREDITS.txt) · [东方 Project 二次创作指南](https://touhou-project.news/guideline/)
