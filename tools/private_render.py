"""Run a Godot graphics check on a separate, non-displayed Windows desktop."""
import argparse
import ctypes as ct
from ctypes import wintypes as w
from pathlib import Path
import subprocess
import time
import uuid


class StartupInfo(ct.Structure):
    _fields_ = [
        ("cb", w.DWORD), ("lpReserved", w.LPWSTR), ("lpDesktop", w.LPWSTR),
        ("lpTitle", w.LPWSTR), ("dwX", w.DWORD), ("dwY", w.DWORD),
        ("dwXSize", w.DWORD), ("dwYSize", w.DWORD), ("dwXCountChars", w.DWORD),
        ("dwYCountChars", w.DWORD), ("dwFillAttribute", w.DWORD),
        ("dwFlags", w.DWORD), ("wShowWindow", w.WORD), ("cbReserved2", w.WORD),
        ("lpReserved2", ct.c_void_p), ("hStdInput", w.HANDLE),
        ("hStdOutput", w.HANDLE), ("hStdError", w.HANDLE),
    ]


class ProcessInfo(ct.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE),
                ("pid", w.DWORD), ("tid", w.DWORD)]


def run(executable, args, timeout):
    user = ct.WinDLL("user32", use_last_error=True)
    kernel = ct.WinDLL("kernel32", use_last_error=True)
    user.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ct.c_void_p, w.DWORD, w.DWORD, ct.c_void_p]
    user.CreateDesktopW.restype = w.HANDLE
    user.CloseDesktop.argtypes = [w.HANDLE]
    kernel.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, ct.c_void_p, ct.c_void_p, w.BOOL,
                                      w.DWORD, ct.c_void_p, w.LPCWSTR,
                                      ct.POINTER(StartupInfo), ct.POINTER(ProcessInfo)]
    kernel.GetExitCodeProcess.argtypes = [w.HANDLE, ct.POINTER(w.DWORD)]
    kernel.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
    kernel.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    kernel.CloseHandle.argtypes = [w.HANDLE]
    name = "AfterlightRender_" + uuid.uuid4().hex
    desktop = user.CreateDesktopW(name, None, None, 0, 0x01FF, None)
    if not desktop:
        raise ct.WinError(ct.get_last_error())
    info, child = StartupInfo(), ProcessInfo()
    info.cb, info.lpDesktop = ct.sizeof(info), name
    executable = str(Path(executable).resolve(strict=True))
    command = ct.create_unicode_buffer(subprocess.list2cmdline([executable, *args]))
    try:
        if not kernel.CreateProcessW(executable, command, None, None, False, 0x08000000,
                                     None, None, ct.byref(info), ct.byref(child)):
            raise ct.WinError(ct.get_last_error())
        print(f"Off-desktop rendering, pid {child.pid}", flush=True)
        deadline = time.monotonic() + timeout
        while kernel.WaitForSingleObject(child.process, 250) == 258:
            if time.monotonic() >= deadline:
                raise TimeoutError("Private render exceeded the specified time")
        code = w.DWORD()
        if not kernel.GetExitCodeProcess(child.process, ct.byref(code)):
            raise ct.WinError(ct.get_last_error())
        return code.value
    finally:
        if child.process:
            if kernel.WaitForSingleObject(child.process, 0) == 258:
                kernel.TerminateProcess(child.process, 2)
                kernel.WaitForSingleObject(child.process, 5000)
            kernel.CloseHandle(child.thread)
            kernel.CloseHandle(child.process)
        user.CloseDesktop(desktop)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("executable")
    parser.add_argument("arguments", nargs=argparse.REMAINDER)
    opt = parser.parse_args()
    raise SystemExit(run(opt.executable, opt.arguments, opt.timeout))
