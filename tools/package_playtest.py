"""Create a portable Windows release archive from a verified native build."""
import argparse
import hashlib
from pathlib import Path
import re
import zipfile

LICENSES = (
    'Bedding.txt', 'Cushion.txt', 'Darkroom.txt', 'Desk.txt', 'Engine-third-party.txt',
    'Engine.txt', 'Forest.txt', 'Waterways.txt', 'Furnishings.txt', 'Hand.txt', 'Household.txt', 'MaShanZheng-OFL.txt',
    'Resident.txt', 'Surfaces.txt', 'Textures.txt', 'WorkLight.txt',
)
HELP = '''栖间 · Afterlight {version} | Windows x64 正式版

1. 解压整个压缩包。不要在压缩工具的预览窗口里直接运行游戏。
2. 双击 Afterlight.exe。首次启动会布置资源，请等主菜单出现。
3. WASD 行走，鼠标环顾，E 互动，Esc 暂停；F1 地图，T 开启「第一次到家」。
4. 场景较卡时，到设置切换「混合光追」或「光栅」。光追不是运行必需。
5. 恐怖支线需在卧室电脑自愿开启：走近按 E，Y 看提示，Enter 进入，Esc 随时退出。
{arcade}{courtyard}
支持 Windows x64（CPU 支持 AVX2）及 Vulkan 1.2 驱动。无需安装编辑器、Python 或 Blender。
现有住宅存档保留在 %APPDATA%/AfterlightRoom，不随压缩包发送。
源码、完整操作说明和问题反馈：https://github.com/ckdavid233/Room
'''

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--windows', type=Path, required=True, help='Folder containing the verified Afterlight.exe')
    parser.add_argument('--out', type=Path, required=True, help='Output directory for portable ZIP and checksum')
    parser.add_argument('--version', required=True)
    args = parser.parse_args()
    if not re.fullmatch(r'\d+\.\d+\.\d+', args.version):
        parser.error('version must look like 1.6.0')
    game = args.windows.resolve()
    args.out.mkdir(parents=True, exist_ok=True)
    name = f'Afterlight-{args.version}-Windows-x64.zip'
    final = args.out / name
    temp = args.out / (name + '.part')
    items = {'Afterlight.exe': game / 'Afterlight.exe'}
    items.update({f'Licenses/{n}': game / 'Licenses' / n for n in LICENSES})
    for path in items.values():
        if not path.is_file():
            raise SystemExit(f'Missing verified release file: {path}')
    try:
        with zipfile.ZipFile(temp, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=5) as z:
            for dest, src in items.items():
                z.write(src, dest)
            arcade = ('6. 卧室电脑按 E，桌面按 M 开启「脉冲方阵」。Enter 开始，Esc 回房间。\n'
                      if tuple(map(int, args.version.split('.'))) >= (1, 6, 1) else '')
            courtyard = ('7. 想去院子，从客厅靠厨房的东墙找出户门，按 E 后步行出门。F1 地图第 22 个点可标记。' + chr(10)
                         if tuple(map(int, args.version.split('.'))) >= (1, 7, 0) else '')
            z.writestr('开始游玩.txt', HELP.format(version=args.version, arcade=arcade, courtyard=courtyard).encode('utf-8-sig'))
        with zipfile.ZipFile(temp) as z:
            if set(z.namelist()) != set(items) | {'开始游玩.txt'} or z.testzip() is not None:
                raise RuntimeError('ZIP content or CRC verification failed')
        temp.replace(final)
    finally:
        temp.unlink(missing_ok=True)
    with final.open('rb') as f:
        digest = hashlib.file_digest(f, 'sha256').hexdigest()
    (args.out / 'SHA256SUMS.txt').write_text(f'{digest}  {name}\n', encoding='ascii')
    print(f'{final} ({final.stat().st_size} bytes) SHA256={digest}', flush=True)

if __name__ == '__main__':
    main()
