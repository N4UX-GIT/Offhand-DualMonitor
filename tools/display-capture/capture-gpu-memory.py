"""Record NVIDIA device usage and optional process memory on Windows or Linux."""

import argparse
import csv
import ctypes
import datetime as dt
import io
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time


MIB = 1024 * 1024
GPU_FIELDS = "index,memory.used,memory.total,utilization.gpu"


def linux_process(pid):
    proc = Path("/proc") / str(pid)
    # Field 22 is the start tick. A process name can contain ')' and spaces.
    def start_tick():
        return (proc / "stat").read_text(encoding="utf-8", errors="replace").rsplit(")", 1)[1].split()[19]

    born = start_tick()
    fields = (proc / "status").read_text(encoding="utf-8", errors="replace").splitlines()
    rss_kib = next(int(line.split()[1]) for line in fields if line.startswith("VmRSS:"))
    if start_tick() != born:
        raise ProcessLookupError(pid)
    return born, round(rss_kib / 1024, 2), ""


def windows_reader():
    from ctypes import wintypes as wt

    class MemoryCounters(ctypes.Structure):
        _fields_ = [("cb", wt.DWORD), ("faults", wt.DWORD)] + [
            (key, ctypes.c_size_t) for key in (
                "peak_ws", "ws", "peak_paged", "paged", "peak_nonpaged",
                "nonpaged", "pagefile", "peak_pagefile", "private",
            )
        ]

    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    psapi = ctypes.WinDLL("psapi", use_last_error=True)
    kernel.OpenProcess.argtypes = [wt.DWORD, wt.BOOL, wt.DWORD]
    kernel.OpenProcess.restype = wt.HANDLE
    kernel.CloseHandle.argtypes = [wt.HANDLE]
    kernel.GetProcessTimes.argtypes = [wt.HANDLE] + [ctypes.POINTER(wt.FILETIME)] * 4
    psapi.GetProcessMemoryInfo.argtypes = [wt.HANDLE, ctypes.POINTER(MemoryCounters), wt.DWORD]

    def read(pid):
        handle = kernel.OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
        if not handle:
            raise ctypes.WinError(ctypes.get_last_error())
        try:
            stamps = [wt.FILETIME() for _ in range(4)]
            if not kernel.GetProcessTimes(handle, *(ctypes.byref(stamp) for stamp in stamps)):
                raise ctypes.WinError(ctypes.get_last_error())
            info = MemoryCounters()
            info.cb = ctypes.sizeof(info)
            if not psapi.GetProcessMemoryInfo(handle, ctypes.byref(info), info.cb):
                raise ctypes.WinError(ctypes.get_last_error())
            born = (stamps[0].dwHighDateTime << 32) | stamps[0].dwLowDateTime
            return born, round(info.ws / MIB, 2), round(info.private / MIB, 2)
        finally:
            kernel.CloseHandle(handle)

    return read


def flush(handle):
    handle.flush()
    os.fsync(handle.fileno())


def flush_directory(path):
    if sys.platform.startswith("linux"):
        descriptor = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(descriptor)
        finally:
            os.close(descriptor)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seconds", type=int, default=900, help="capture duration (default 900 seconds)")
    parser.add_argument("--pid", type=int, action="append", default=[], help="one process to track; repeat as needed")
    parser.add_argument("--output-parent", type=Path, default=Path.cwd(), help="a new capture folder is created here")
    args = parser.parse_args()
    if args.seconds < 1 or args.seconds > 86400 or any(pid <= 0 for pid in args.pid):
        parser.error("use 1 to 86400 seconds and positive process IDs")
    if sys.platform != "win32" and not sys.platform.startswith("linux"):
        parser.error("Windows or Linux is required")
    smi = shutil.which("nvidia-smi")
    if not smi:
        parser.error("nvidia-smi was not found on PATH")
    read_process = windows_reader() if os.name == "nt" else linux_process
    process_ids = list(dict.fromkeys(args.pid))
    args.output_parent.mkdir(parents=True, exist_ok=True)
    prefix = "offhand-gpu-" + dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ-")
    folder = Path(tempfile.mkdtemp(prefix=prefix, dir=args.output_parent)).resolve()
    flush_directory(folder.parent)
    print(f"Capture directory: {folder}", flush=True)
    first_seen = {}
    child = None
    started = time.monotonic()
    due = started
    try:
        with (folder / "gpu.csv").open("x", newline="", encoding="utf-8") as gpu_file, (
            folder / "processes.csv"
        ).open("x", newline="", encoding="utf-8") as process_file:
            gpu_log, process_log = csv.writer(gpu_file), csv.writer(process_file)
            gpu_log.writerow(["utc", "elapsed_s", "query_started_utc", "status", "gpu_index", "device_used_MiB", "device_total_MiB", "gpu_busy_percent"])
            process_log.writerow(["utc", "elapsed_s", "pid", "status", "resident_MiB", "windows_private_commit_MiB"])
            flush(gpu_file)
            flush(process_file)
            flush_directory(folder)
            while due < started + args.seconds:
                time.sleep(max(0, due - time.monotonic()))
                tick = time.monotonic()
                stamp = dt.datetime.now(dt.timezone.utc).isoformat(timespec="milliseconds")
                at = [stamp, round(tick - started, 3)]
                for pid in process_ids:
                    try:
                        identity, rss, private = read_process(pid)
                        if first_seen.setdefault(pid, identity) == identity:
                            process_log.writerow(at + [pid, "ok", rss, private])
                        elif first_seen[pid] is None:
                            process_log.writerow(at + [pid, "initial_pid_unverified", "", ""])
                        else:
                            process_log.writerow(at + [pid, "pid_reused", "", ""])
                    except (OSError, StopIteration):
                        first_seen.setdefault(pid, None)
                        process_log.writerow(at + [pid, "exited_or_unreadable", "", ""])
                if process_ids:
                    flush(process_file)
                if child is None:
                    child = subprocess.Popen(
                        [smi, "--query-gpu=" + GPU_FIELDS, "--format=csv,noheader,nounits"],
                        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                    )
                    query_started = tick
                    query_stamp = stamp
                    timed_out = False
                query_at = at + [query_stamp]
                try:
                    output, _ = child.communicate(timeout=0.65)
                except subprocess.TimeoutExpired:
                    status = "query_pending"
                    if tick - query_started >= 2:
                        if not timed_out:
                            child.kill()
                            timed_out = True
                        status = "query_timed_out"
                    gpu_log.writerow(query_at + [status, "", "", "", ""])
                else:
                    rows = [r for r in csv.reader(io.StringIO(output), skipinitialspace=True) if len(r) == 4 and r[0].isdigit()]
                    if rows and child.returncode == 0 and not timed_out:
                        for row in rows:
                            gpu_log.writerow(query_at + ["ok"] + row)
                    else:
                        gpu_log.writerow(query_at + ["query_timed_out" if timed_out else f"query_failed_{child.returncode}", "", "", "", ""])
                    child = None
                flush(gpu_file)
                due += 1
                if due < time.monotonic() - 1:
                    due = time.monotonic()
    except KeyboardInterrupt:
        pass
    finally:
        if child is not None:
            if child.poll() is None:
                child.kill()
            try:
                child.communicate(timeout=1)
            except subprocess.TimeoutExpired:
                pass
    print(f"Saved {folder}")


if __name__ == "__main__":
    main()
